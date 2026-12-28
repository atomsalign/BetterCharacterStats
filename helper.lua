if BetterCharacterStats_Classic then setfenv(1, BetterCharacterStats_Classic) end   -- 1.14.2, see Classic.lua

-- Reads gear, talents and auras from their texts and calculates the stats.
-- The texts themselves are in Patterns.lua.

local _G = _G or getfenv(0)

BCS = BCS or {}

local L = BCS.L
local P = BCS.Patterns
local Client = BCS.Client
local strfind, tonumber, type, pairs, getn, format = string.find, tonumber, type, pairs, table.getn, string.format
local floor = math.floor
local _, playerClass = UnitClass("player")

-- hidden tooltip ---------------------------------------------------------------------

local TOOLTIP = "BetterCharacterStatsTooltip"
local tooltip = _G[TOOLTIP] or CreateFrame("GameTooltip", TOOLTIP, nil, "GameTooltipTemplate")

-- Setting the owner again clears the old text. Without an owner the tooltip stays empty.
local function ResetTooltip()
	tooltip:SetOwner(WorldFrame, "ANCHOR_NONE")
end

-- a line can exist without text
local function GetLine(line)
	local fontString = _G[TOOLTIP .. "TextLeft" .. line]
	return fontString and fontString:GetText()
end

local function GetLines(method, a, b)
	ResetTooltip()
	tooltip[method](tooltip, a, b)
	local lines = {}
	for line = 1, tooltip:NumLines() do
		local text = GetLine(line)
		if text then table.insert(lines, text) end
	end
	return lines
end

-- rules ------------------------------------------------------------------------------

local zero = { __index = function() return 0 end }
BCS.SCHOOLS = { "arcane", "fire", "frost", "holy", "nature", "shadow" }

local function NewStats() return setmetatable({}, zero) end

local function Clear(t)
	for key in pairs(t) do t[key] = nil end
end

local function Add(stats, name, value)
	if type(name) == "table" then
		for i = 1, getn(name) do stats[name[i]] = (stats[name[i]] or 0) + value end
	else
		stats[name] = (stats[name] or 0) + value
	end
end

-- add everything the rules find in this text. Returns true if they found something
local function Match(rules, text, stats)
	local found = false
	for i = 1, getn(rules) do
		local rule = rules[i]
		local start, _, first, second = strfind(text, rule[1])
		if start and not (rule.unless and strfind(text, rule.unless)) then
			found = true
			if rule.fixed then
				for name, value in pairs(rule.fixed) do Add(stats, name, value) end
			else
				first = tonumber(first)
				if first then Add(stats, rule[2], first * (rule.mult or 1)) end
				second = rule[3] and tonumber(second)
				if second then Add(stats, rule[3], second) end
			end
		end
	end
	return found
end
BCS.Match = Match

local function Sum(stats, more, count)
	for name, value in pairs(more) do stats[name] = stats[name] + value * (count or 1) end
end

local gear, talents, auras, game = NewStats(), NewStats(), NewStats(), NewStats()
BCS.Gear, BCS.Talents, BCS.Auras = gear, talents, auras

-- Where every point comes from, for the tooltips and the report
local sources = { gear = {}, talents = {}, auras = {}, game = {} }
local useTexts = {}   -- name of the buff -> "Use:" text of the item, 1.14.2 only

-- What raises Strength, Agility, Stamina, Intellect, Spirit and Armor. This does
-- not know talents or items by name: it reads every "Strength increased by 10%".
-- 7 to 9 are percentages of attack power, health and mana.
local STAT_NAMES = { "strength", "agility", "stamina", "intellect", "spirit", "armor", "attack power", "health", "mana" }
local statSources = { gear = {}, talents = {}, racials = {}, auras = {}, form = {} }

-- kind "auras" also takes numbers, such as "Strength increased by 50"
local function ReadStats(kind, name, text)
	if not strfind(text, "by %d") then return end
	local always = kind ~= "auras"
	text = string.lower(text)
	local from = 1
	while true do
		local start, stop, value, percent = strfind(text, "by (%d+)(%%?)", from)
		if not start then return end
		-- the words before the number tell what it is for
		local words = " " .. string.sub(text, from, start - 1) .. " "
		from = stop + 1
		-- "by 150% of your level" is no percentage of the stat
		local skip = (always and percent == "") or string.sub(text, stop + 1, stop + 4) == " of "
		if always then
			-- a sentence about something that only works for a while: that is a buff
			local _, dot = strfind(string.sub(text, 1, start), "^.*%.%s")
			local sentence = string.sub(text, (dot or 0) + 1, (strfind(text, "%.", stop) or string.len(text)))
			skip = skip or strfind(sentence, "for %d+ [smh]") or strfind(sentence, "lasts ") or strfind(sentence, "a chance")
		end
		for _, word in ipairs(P.NO_STAT) do skip = skip or strfind(words, word, 1, true) end
		if not skip then
			local all = strfind(words, "all stats") or strfind(words, "attributes") or strfind(words, "[^%a]stats[^%a]")
			local lower = strfind(words, "reduce") or strfind(words, "decrease") or strfind(words, "lower")
			local cat, bear = strfind(words, "[^%a]cat[^%a]"), strfind(words, "[^%a]bear[^%a]")
			local form = strfind(words, "form") and (cat and bear and "both" or cat and "cat" or bear and "bear") or nil
			for stat, statName in ipairs(STAT_NAMES) do
				local found = strfind(words, "[^%a]" .. statName .. "[^%a]") or (all and stat <= 5)
				if stat == 7 then
					found = found and percent ~= "" and not strfind(words, "ranged")
				elseif stat > 7 then
					found = percent ~= "" and (strfind(words, "maximum " .. statName) or strfind(words, "total " .. statName))
				end
				if found then
					table.insert(statSources[kind], {
						name = name, stat = stat, value = tonumber(value) * (lower and -1 or 1), percent = percent ~= "",
						form = form, items = stat == 6 and strfind(words, "from items") ~= nil,
					})
				end
			end
		end
	end
end

-- points of the base stats on the gear: "+20 Strength" and "Strength +9"
local gearPoints = {}
local function ReadGearPoints(text)
	text = string.lower(text)
	if string.len(text) > 60 or not strfind(text, "[%+%-]%d") or strfind(text, "equip:") then return end
	for stat = 1, 5 do
		local name = STAT_NAMES[stat]
		local _, _, sign, value = strfind(text, "([%+%-])(%d+) " .. name)
		if not value then _, _, sign, value = strfind(text, name .. " ([%+%-])(%d+)") end
		if not value then _, _, sign, value = strfind(text, "([%+%-])(%d+) all stats") end
		if not value then _, _, sign, value = strfind(text, "all stats ([%+%-])(%d+)") end
		if value then gearPoints[stat] = (gearPoints[stat] or 0) + tonumber(sign .. value) end
	end
end
function BCS:GetGearPoints(stat) return gearPoints[stat] or 0 end

local function AddSource(kind, name, stats)
	if next(stats) then table.insert(sources[kind], { name = name, stats = stats }) end
end

-- fn(name, value, kind), kind is "gear", "talents", "auras" or "game"
function BCS:ForEachSource(names, fn)
	for _, kind in ipairs({ "gear", "talents", "auras", "game" }) do
		for _, source in ipairs(sources[kind]) do
			local value = 0
			for i = 1, getn(names) do value = value + (source.stats[names[i]] or 0) end
			if value ~= 0 then fn(source.name, value, kind) end
		end
	end
end

-- gear ---------------------------------------------------------------------------------

-- Read every item again at each scan. Do not remember items: a client can show
-- an item before it has all of its texts, and then the missing part stays missing.
local function ScanGear()
	Clear(gear)
	sources.gear = {}
	statSources.gear = {}
	for stat = 1, 5 do gearPoints[stat] = nil end
	for buff in pairs(useTexts) do useTexts[buff] = nil end
	local counted = {}
	for slot = 1, 19 do
		local link = GetInventoryItemLink("player", slot)
		if link then
			ResetTooltip()
			Client.ReadItem(tooltip, slot, link)
			local name = GetLine(1) or "?"
			local stats, set = {}, nil
			for line = 1, tooltip:NumLines() do
				local text = GetLine(line)
				if text then
					local _, _, setName = strfind(text, P.SET_NAME)
					if setName then
						set = setName
					elseif strfind(text, P.SET_ACTIVE) then
						-- every item of the set shows the bonus, count it once
						local key = (set or "") .. text
						if not counted[key] then
							counted[key] = true
							local bonus = {}
							Match(P.SETS, text, bonus)
							ReadGearPoints(text)
							Sum(gear, bonus)
							AddSource("gear", set or "Set", bonus)
						end
					elseif strfind(text, P.USE) then
						local buff = Client.ItemBuff(link)
						if buff then useTexts[buff] = text end
					elseif not (strfind(text, P.SET_INACTIVE) or strfind(text, P.PROC)) then
						Match(P.GEAR, text, stats)
						ReadStats("gear", name, text)
						ReadGearPoints(text)
					end
				end
			end
			Sum(gear, stats)
			AddSource("gear", name, stats)
		end
	end

	-- oils are not part of the item link
	ResetTooltip()
	if Client.ReadTemporaryEnchant(tooltip) then
		for line = 1, tooltip:NumLines() do
			local text = GetLine(line)
			local stats = {}
			if text and Match(P.OILS, text, stats) then
				Sum(gear, stats)
				AddSource("gear", text, stats)
				break
			end
		end
	end
end

-- talents ------------------------------------------------------------------------------

local function ForEachTalentLine(fn)
	for tab = 1, GetNumTalentTabs() do
		for talent = 1, GetNumTalents(tab) do
			local name, _, _, _, rank = GetTalentInfo(tab, talent)
			if rank and rank > 0 then
				ResetTooltip()
				Client.ReadTalent(tooltip, tab, talent)
				for line = 1, tooltip:NumLines() do
					local text = GetLine(line)
					if text == TOOLTIP_TALENT_NEXT_RANK then break end
					if text then fn(text, name, rank) end
				end
			end
		end
	end
end

local shadowform = false
local function ScanTalents()
	Clear(talents)
	sources.talents = {}
	statSources.talents, statSources.racials = {}, {}
	-- racials are in the first tab of the spellbook
	local _, _, _, spells = GetSpellTabInfo(1)
	for index = 1, spells or 0 do
		ResetTooltip()
		Client.ReadSpell(tooltip, index)
		for line = 2, tooltip:NumLines() do
			local text = GetLine(line)
			if text then ReadStats("racials", GetLine(1) or "?", text) end
		end
	end
	ForEachTalentLine(function(text, name)
		local stats = {}
		ReadStats("talents", name, text)
		if Match(P.TALENTS, text, stats) then
			Sum(talents, stats)
			AddSource("talents", name, stats)
		end
	end)
	shadowform = playerClass == "PRIEST" and Client.KnowsSpell(P.IMPROVED_SHADOWFORM)
end

-- buffs and debuffs ----------------------------------------------------------------------

local buffTexts = {}          -- text -> how many buffs have it
local parsed = {}             -- text -> stats, or false when it holds none
local parsedDebuffs = {}
local ZEAL = "Interface\\Icons\\Spell_Holy_CrusaderStrike"
local WATER_SHIELD = "Interface\\Icons\\Ability_Shaman_WaterShield"

local function MatchAnyHaste(text, stats)
	text = string.lower(text)
	if not (strfind(text, "speed") or strfind(text, "haste")) then return end
	for _, word in ipairs(P.NO_HASTE) do
		if strfind(text, word) then return end
	end
	for _, rule in ipairs(P.ANY_HASTE) do
		if not stats.haste and not stats[rule[2]] then
			local _, _, value = strfind(text, rule[1])
			if value then stats[rule[2]] = tonumber(value) end
		end
	end
end

local POWER = { "damage_and_healing", "only_damage", "healing", "arcane", "fire", "frost", "holy", "nature", "shadow", "inner_fire" }

local function HasWord(text, words)
	for i = 1, getn(words) do
		if strfind(text, words[i], 1, true) then return true end
	end
	return false
end

-- the first rule that fits. A percentage is no spell power
local function MatchFirst(rules, text, stats, percentages)
	for i = 1, getn(rules) do
		local rule = rules[i]
		local start, stop, first, second = strfind(text, rule[1])
		if start and (percentages or string.sub(text, stop + 1, stop + 1) ~= "%") then
			stats[rule[2]] = tonumber(first)
			if rule[3] then stats[rule[3]] = tonumber(second) end
			return
		end
	end
end

local function MatchAnyPower(text, stats)
	text = string.lower(text)
	local known = false
	for i = 1, getn(POWER) do known = known or stats[POWER[i]] end
	if not known and not HasWord(text, P.NO_POWER) then
		-- "Fire damage increased by up to 40": one school
		for i = 1, getn(BCS.SCHOOLS) do
			local school = BCS.SCHOOLS[i]
			local start, stop, value = strfind(text, school .. " [%a ]-damage[^%d]-by u?p? ?t?o? ?(%d+)")
			if not start then start, stop, value = strfind(text, "damage[^%d]-" .. school .. "[^%d]-by u?p? ?t?o? ?(%d+)") end
			if start then
				if string.sub(text, stop + 1, stop + 1) ~= "%" then stats[school] = tonumber(value) end
				known = true
			end
		end
		if not known then MatchFirst(P.ANY_POWER, text, stats) end
	end
	if not HasWord(text, P.NO_POWER) then
		for i = 1, getn(P.ANY_ATTACK_POWER) do
			local rule = P.ANY_ATTACK_POWER[i]
			local start, stop, value = strfind(text, rule[1])
			if start and string.sub(text, stop + 1, stop + 1) ~= "%" then
				stats[rule[2]] = tonumber(value)
				if rule.both then stats.ranged_attack_power = tonumber(value) end
				break
			end
		end
	end
	if not stats.spell_crit and not HasWord(text, P.NO_SPELL_CRIT) then
		MatchFirst(P.ANY_SPELL_CRIT, text, stats, true)
	end
end

-- returns true when the text gives something
local function AddAuraText(name, text, rules, cache, charges)
	local stats = cache[text]
	if stats == nil then
		stats = {}
		Match(rules, text, stats)
		if rules == P.BUFFS and not (stats.haste or stats.zeal_haste) then MatchAnyHaste(text, stats) end
		if rules == P.BUFFS then MatchAnyPower(text, stats) end
		if not next(stats) then stats = false end
		cache[text] = stats
	end
	if stats then
		-- some clients show one charge, others the total. Only multiply one charge
		local one = P.PER_CHARGE[name]
		if one and charges and charges > 1 and strfind(text, " " .. one .. "%D") then
			local total = {}
			for stat, value in pairs(stats) do total[stat] = value * charges end
			stats = total
		end
		Sum(auras, stats)
		AddSource("auras", name, stats)
	end
	return stats and true or false
end

local function ScanAuras()
	Clear(auras)
	Clear(buffTexts)
	sources.auras = {}
	statSources.auras = {}
	local zealStacks, waterShieldStacks = 0, 0

	for index = 1, Client.MAX_BUFFS do
		ResetTooltip()
		local exists, icon, stacks, name = Client.ReadBuff(tooltip, index)
		if not exists then break end
		if icon == ZEAL or name == "Zeal" then
			zealStacks = stacks or 0
		elseif icon == WATER_SHIELD or name == "Water Shield" then
			waterShieldStacks = stacks or 0
		end
		local title, useful = GetLine(1) or name or "?", false
		for line = 1, tooltip:NumLines() do
			local text = GetLine(line)
			if text then
				buffTexts[text] = (buffTexts[text] or 0) + 1
				if AddAuraText(title, text, P.BUFFS, parsed, stacks) then useful = true end
				if line > 1 then ReadStats("auras", title, text) end
			end
		end
		-- a trinket: its "Use:" text says what the buff gives
		if not useful and useTexts[title] then
			useful = AddAuraText(title, useTexts[title], P.BUFFS, parsed)
		end
		local named = P.NAMED_BUFFS[title]
		if named and not useful then
			Sum(auras, named)
			AddSource("auras", title, named)
		end
	end

	for index = 1, Client.MAX_DEBUFFS do
		ResetTooltip()
		if not Client.ReadDebuff(tooltip, index) then break end
		for line = 1, tooltip:NumLines() do
			local text = GetLine(line)
			if text then
				AddAuraText(GetLine(1) or "?", text, P.DEBUFFS, parsedDebuffs)
				if line > 1 then ReadStats("auras", GetLine(1) or "?", text) end
			end
		end
	end

	-- talents that improve a buff
	if auras.inner_fire > 0 then
		local damage = floor(auras.inner_fire * (1 + talents.improved_inner_fire / 100))
		auras.only_damage = auras.only_damage + damage
		AddSource("auras", "Inner Fire", { only_damage = damage })
	end
	if auras.zeal_haste > 0 then
		local haste = auras.zeal_haste + talents.vengeful_strikes * zealStacks
		auras.haste = auras.haste + haste
		AddSource("auras", "Zeal", { haste = haste })
	end
	if shadowform and BCS:FindBuff(P.SHADOWFORM) then
		auras.casting = auras.casting + 15
	end
	-- Improved Water Shield: a part of the mana regeneration talent per globe
	if playerClass == "SHAMAN" and waterShieldStacks > 0 and talents.casting > 0 then
		auras.casting = auras.casting + waterShieldStacks * BCS:WaterShieldRank()
	end
end

local waterShieldRank
function BCS:WaterShieldRank()
	if not waterShieldRank then
		waterShieldRank = 0
		ForEachTalentLine(function(text, _, rank)
			local stats = {}
			if Match(P.TALENTS, text, stats) and stats.casting then waterShieldRank = rank end
		end)
	end
	return waterShieldRank
end

-- the first match of a pattern in the texts of your buffs
function BCS:FindBuff(pattern)
	for text in pairs(buffTexts) do
		local start, stop, first, second = strfind(text, pattern)
		if start then return start, stop, first, second end
	end
end

-- 1.14.2 can tell the spell damage itself. Do not trust that blindly: only after
-- it was exactly the same as what the texts say, once. From then on a difference
-- is a buff or item the addon can not read.
local INDEX = { holy = 2, fire = 3, nature = 4, frost = 5, shadow = 6, arcane = 7 }
local function CompareWithGame()
	Clear(game)
	sources.game = {}
	if not Client.SpellDamage then return end
	local both, _, _, damage = BCS:GetSpellPower()
	local difference, all = {}, nil
	local same, any = true, false
	for i = 1, getn(BCS.SCHOOLS) do
		local school = BCS.SCHOOLS[i]
		local real = Client.SpellDamage(INDEX[school])
		if not real then return end
		local read = both + damage + BCS:GetSpellPower(school)
		if read > 0 then any = true end
		local missing = real - read
		if missing ~= 0 then same = false end
		-- only add what is missing: the game can be a moment later than the buff
		if missing < 0 then missing = 0 end
		difference[school] = missing
		if not all or missing < all then all = missing end
	end
	if same and any then BCS.gameTrusted = true end
	if same or not BCS.gameTrusted then return end
	game.only_damage = all
	for school, missing in pairs(difference) do game[school] = missing - all end
	local stats = {}
	for stat, value in pairs(game) do if value ~= 0 then stats[stat] = value end end
	AddSource("game", L.FROM_GAME, stats)
end

-- Read again whatever changed since the last time. Talents go first: other
-- parts use them.
function BCS:RunScans()
	if BCS.needScanTalents then
		waterShieldRank = nil
		ScanTalents()
		BCS.needScanAuras = true
	end
	if BCS.needScanGear then
		ScanGear()
	end
	if BCS.needScanAuras then
		ScanAuras()
	end
	BCS.needScanTalents, BCS.needScanGear, BCS.needScanAuras = false, false, false
	CompareWithGame()
	BCS.meleeCrit = nil
end

-- For other addons and WeakAuras: haste right now, also while the character
-- window is closed. Safe to call every frame.
--   BCS:CurrentHaste()          spells
--   BCS:CurrentHaste("attack")  attacks
--   BCS:CurrentHaste("arcane")  spells of a school, or "best"
local answers, answeredAt, readAt = {}, -1, -1
function BCS:CurrentHaste(kind)
	kind = kind or "spell"
	local now = GetTime()
	-- texts can load late: read again each second for a while after a change
	if now - readAt >= 1 then
		if now - (BCS.gearChanged or 0) < 12 then BCS.needScanGear, BCS.needScanTalents = true, true end
		if now - (BCS.auraChanged or 0) < 4 then BCS.needScanAuras = true end
	end
	local changed = BCS.needScanGear or BCS.needScanTalents or BCS.needScanAuras
	if now - answeredAt >= 0.1 then
		if changed then
			BCS:RunScans()
			readAt = now
		end
		for key in pairs(answers) do answers[key] = nil end
		answeredAt = now
	end
	if not answers[kind] then
		local attack, spell = BCS:GetHaste()
		if kind == "attack" then
			answers[kind] = attack
		elseif kind == "best" then
			answers[kind] = BCS:GetBestSchool("haste")
		elseif kind == "spell" then
			answers[kind] = spell
		else
			answers[kind] = BCS:GetSchoolTotal("haste", kind)
		end
	end
	return answers[kind]
end

-- for /bcs report: every text on the character, and whether a rule used it
function BCS:ForEachText(fn)
	for slot = 1, 19 do
		local link = GetInventoryItemLink("player", slot)
		if link then
			ResetTooltip()
			Client.ReadItem(tooltip, slot, link)
			for line = 1, tooltip:NumLines() do
				local text = GetLine(line)
				if text then
					local known = Match(P.GEAR, text, {}) or (strfind(text, P.SET_ACTIVE) and Match(P.SETS, text, {}))
					fn("Gear", GetLine(1), line, text, known and true or false)
				end
			end
		end
	end
	local lastName, line
	ForEachTalentLine(function(text, name, rank)
		line = name == lastName and line + 1 or 1
		lastName = name
		fn("Talents", name .. " (" .. rank .. ")", line, text, Match(P.TALENTS, text, {}))
	end)
	for kind, read in pairs({ Buffs = Client.ReadBuff, Debuffs = Client.ReadDebuff }) do
		for index = 1, 40 do
			ResetTooltip()
			if not read(tooltip, index) then break end
			for i = 1, tooltip:NumLines() do
				local text = GetLine(i)
				if text then fn(kind, GetLine(1), i, text, Match(kind == "Buffs" and P.BUFFS or P.DEBUFFS, text, {})) end
			end
		end
	end
end

-- calculations -----------------------------------------------------------------------------

function BCS:GetHitRating(hitOnly)
	local hit = talents.hit + gear.hit + auras.hit
	-- Surefooted gives more hit with two weapons
	if talents.dual_hit > 0 and Client.HasOffhandWeapon() then
		hit = hit + talents.dual_hit
	end
	if hitOnly then return hit end
	return math.max(0, hit - auras.hit_debuff)
end

-- only for the weapon in the left hand (Dual Wield Specialization)
function BCS:GetOffhandHitBonus()
	return talents.offhand_hit
end

function BCS:GetRangedHitRating()
	local hit = BCS:GetHitRating(true) - talents.melee_only_hit + gear.ranged_hit + talents.ranged_hit - auras.hit_debuff
	return math.max(0, hit)
end

function BCS:GetSpellHitRating()
	return gear.spell_hit + talents.spell_hit + auras.spell_hit,
		talents.spell_hit_fire, talents.spell_hit_frost, talents.spell_hit_arcane, talents.spell_hit_shadow, talents.spell_hit_holy
end

function BCS:GetCritChance()
	if not BCS.meleeCrit then BCS.meleeCrit = Client.MeleeCrit(GetLines) end
	return BCS.meleeCrit
end

-- values from vmangos core: agility for 1% crit at level 1 and 60, and the base
local RANGED_CRIT = {
	MAGE = { 12.9, 20, 3.2 }, ROGUE = { 2.2, 29, 0 }, HUNTER = { 3.5, 53, 0 },
	PRIEST = { 11, 20, 3 }, WARLOCK = { 8.4, 20, 2 }, WARRIOR = { 3.9, 20, 0 },
}
function BCS:GetRangedCritChance()
	local known = Client.RangedCrit()
	if known then return known end
	local class = RANGED_CRIT[playerClass]
	if not class then return 0 end
	local level = UnitLevel("player")
	local _, agility = UnitStat("player", 2)
	local rate = class[1] * (60 - level) / 59 + class[2] * (level - 1) / 59
	local crit = agility / rate + class[3] + gear.ranged_crit + talents.ranged_crit + auras.ranged_crit
	-- weapon skill
	local difference = BCS:GetRangedWeaponSkill() - level * 5
	crit = crit + difference * (difference >= 0 and 0.04 or 0.2)
	return math.max(0, crit)
end

-- values from vmangos core
local SPELL_CRIT = {
	MAGE = { 3.7, 14.77, .65 }, WARLOCK = { 3.18, 11.30, .82 }, PRIEST = { 2.97, 10.03, .82 },
	DRUID = { 3.33, 12.41, .79 }, SHAMAN = { 3.54, 11.51, .8 }, PALADIN = { 3.7, 14.77, .65 },
}
function BCS:GetSpellCritChance()
	local crit = talents.spell_crit + gear.spell_crit + auras.spell_crit
	local class = SPELL_CRIT[playerClass]
	if class then
		local _, intellect = UnitStat("player", 4)
		crit = crit + class[1] + intellect / (class[2] + class[3] * UnitLevel("player"))
	end
	return crit
end

-- up to six groups of spells per class, SetSpellCritChance shows them
local SPELL_CRIT_GROUPS = {
	PALADIN = { "paladin_holy_light", "paladin_flash", "paladin_shock" },
	DRUID = { "druid_moonfire", "druid_regrowth" },
	WARLOCK = { "warlock_destruction_spells", "warlock_searing_pain", "warlock_fire_spells" },
	MAGE = { "mage_arcane_spells", "mage_fire_spells", "mage_fireblast", "mage_scorch", "mage_flamestrike", "mage_shatter" },
	PRIEST = { "priest_holy_spells", "priest_discipline_spells", "priest_offensive_spells", "priest_prayer" },
	SHAMAN = { "shaman_lightning_bolt", "shaman_chain_lightning", "shaman_lightning_shield", "shaman_firefrost_spells",
		"shaman_healing_spells", "shaman_instant_spells" },
}
function BCS:GetSpellCritFromClass(class)
	local groups = SPELL_CRIT_GROUPS[class or ""] or {}
	local function Get(i)
		local name = groups[i]
		return name and talents[name] + gear[name] + auras[name] or 0
	end
	return Get(1), Get(2), Get(3), Get(4), Get(5), Get(6)
end

local SCHOOLS = BCS.SCHOOLS
function BCS:GetSpellPower(school)
	if school then
		school = string.lower(school)
		return gear[school] + auras[school] + game[school]
	end
	local _, spirit = UnitStat("player", 5)
	local fromSpirit = floor(talents.spiritual_guidance / 100 * spirit)
	local both = gear.damage_and_healing + auras.damage_and_healing + fromSpirit
	-- the best school
	local best, bestName = 0, ""
	for i = 1, getn(SCHOOLS) do
		local power = gear[SCHOOLS[i]] + auras[SCHOOLS[i]] + game[SCHOOLS[i]]
		if power > best then
			best, bestName = power, L["SPELL_SCHOOL_" .. string.upper(SCHOOLS[i])]
		end
	end
	return both, best, bestName, auras.only_damage + gear.only_damage + game.only_damage, fromSpirit
end

-- only healing, GetSpellPower has what gives both
function BCS:GetHealingPower()
	local tree
	if BCS:FindBuff(P.TREE_FORM) and BCS:FindBuff(P.TREE_AURA) then
		local _, spirit = UnitStat("player", 5)
		tree = spirit * 0.2
	end
	local fromArmor = 0
	if talents.ironclad > 0 then
		local base = UnitArmor("player")
		local _, agility = UnitStat("player", 2)
		fromArmor = floor(talents.ironclad / 100 * (base - agility * 2) / (1 + talents.toughness / 100))
	end
	return gear.healing + auras.healing + fromArmor, tree, fromArmor
end

-- spirit regeneration per 2 seconds: spirit / a + b
local SPIRIT = {
	DRUID = { 5, 15 }, HUNTER = { 5, 15 }, PALADIN = { 5, 15 }, WARLOCK = { 5, 15 },
	SHAMAN = { 5, 17 }, MAGE = { 4, 12.5 }, PRIEST = { 4, 12.5 },
}
function BCS:GetManaRegen()
	local base = 0
	local class = SPIRIT[playerClass]
	if class then
		local _, spirit = UnitStat("player", 5)
		base = (spirit / class[1] + class[2]) * (1 + auras.spirit_regen / 100)
	end
	local casting = auras.casting + talents.casting + gear.casting
	local _, race = UnitRace("player")
	if race == "Human" then casting = casting + 5 end
	return base, math.min(casting, 100), auras.mp5 + gear.mp5
end

-- weapon skill, from the game. Feral forms count as well
function BCS:GetMHWeaponSkill()
	local base, bonus = UnitAttackBothHands("player")
	return base + bonus
end

function BCS:GetOHWeaponSkill()
	local _, _, base, bonus = UnitAttackBothHands("player")
	return base + bonus
end

function BCS:GetRangedWeaponSkill()
	local base, bonus = UnitRangedAttack("player")
	return base + bonus
end

--https://us.forums.blizzard.com/en/wow/t/block-value-formula/283718/18
function BCS:GetBlockValue()
	local _, strength = UnitStat("player", 1)
	local bonus = talents.block_mod
	if talents.enhancing_totems > 0 and BCS:FindBuff(P.STONESKIN) then
		bonus = bonus + talents.enhancing_totems
	end
	local value = gear.block + auras.block + strength / 20 - 1
	return math.max(0, floor(value * (1 + bonus / 100)))
end

-- Haste multiplies: 33% and 8% together give 1.33 * 1.08 = 43.6%.
-- Returns haste for attacks and haste for spells.
function BCS:GetHaste()
	local attack, spell = 1, 1
	local _, race = UnitRace("player")
	if race == "NightElf" then attack, spell = 1.01, 1.01 end
	BCS:ForEachSource({ "haste", "attack_haste" }, function(_, value) attack = attack * (1 + value / 100) end)
	BCS:ForEachSource({ "haste", "spell_haste" }, function(_, value) spell = spell * (1 + value / 100) end)
	return (attack - 1) * 100, (spell - 1) * 100
end

-- What only works for the spells of one school: the names of the stats.
-- Used the same way for hit, crit and haste.
local SCHOOL_CRIT = {
	MAGE = { arcane = { "mage_arcane_spells" }, fire = { "mage_fire_spells" } },
	PRIEST = { holy = { "priest_holy_spells" }, shadow = { "priest_offensive_spells" } },
	WARLOCK = { fire = { "warlock_destruction_spells", "warlock_fire_spells" }, shadow = { "warlock_destruction_spells" } },
	SHAMAN = { nature = { "shaman_lightning_bolt" }, fire = { "shaman_firefrost_spells" }, frost = { "shaman_firefrost_spells" } },
	PALADIN = { holy = { "paladin_holy_light" } },
}
local NONE = {}
function BCS:GetSchoolStats(kind, school)
	if kind == "crit" then return (SCHOOL_CRIT[playerClass] or NONE)[school] or NONE end
	return { (kind == "hit" and "spell_hit_" or "spell_haste_") .. school }
end

-- hit, crit or haste for the spells of a school
function BCS:GetSchoolTotal(kind, school)
	local names = BCS:GetSchoolStats(kind, school)
	local bonus = 0
	for i = 1, getn(names) do bonus = bonus + gear[names[i]] + talents[names[i]] + auras[names[i]] end
	if kind == "hit" then return (BCS:GetSpellHitRating()) + bonus end
	if kind == "crit" then return math.min(100, BCS:GetSpellCritChance() + bonus) end
	local _, spell = BCS:GetHaste()
	return ((1 + spell / 100) * (1 + bonus / 100) - 1) * 100
end

function BCS:GetBestSchool(kind)
	local best = 0
	for i = 1, getn(SCHOOLS) do best = math.max(best, BCS:GetSchoolTotal(kind, SCHOOLS[i])) end
	return best
end

-- returns the total, and the part that only works for melee
function BCS:GetArmorPen()
	local fromTalent = 0
	if talents.master_of_arms > 0 then
		local subType = Client.ItemSubType(16)
		if subType == "One-Handed Maces" or subType == "Two-Handed Maces" then
			fromTalent = floor(talents.master_of_arms * UnitLevel("player"))
		end
	end
	return gear.armor_pen + auras.armor_pen + talents.armor_pen + fromTalent, fromTalent
end

function BCS:GetSpellPen()
	return gear.spell_pen + talents.spell_pen
end

-- gear score -------------------------------------------------------------------------------

-- The weighted score that BetterCharacterPanel shows: item level, times a part
-- for the quality, times a part for the slot. It says nothing about the stats.
local QUALITY = { [0] = 1, [1] = 0.25, [2] = 0.6, [3] = 0.85, [4] = 1, [5] = 1.3 }
local SMALL, MEDIUM = 0.5625, 0.75
local SLOTS = {
	[1] = 1, [2] = SMALL, [3] = MEDIUM, [5] = 1, [6] = SMALL, [7] = MEDIUM, [8] = MEDIUM, [9] = MEDIUM, [10] = MEDIUM,
	[11] = SMALL, [12] = SMALL, [13] = SMALL, [14] = SMALL, [15] = SMALL, [16] = 1.6836, [17] = 1, [18] = 0.3164,
}
local TWO_HANDS = 2.6836
if playerClass == "HUNTER" then
	SLOTS[16], SLOTS[17], SLOTS[18], TWO_HANDS = 0.5, 0.5, 2, 1
end

-- score, and how many items the client does not know yet.
-- Nothing when this client can not tell item levels
function BCS:GetGearScore()
	if not Client.ITEM_LEVELS() then return end
	local score, items, unknown = 0, 0, 0
	for slot, part in pairs(SLOTS) do
		local link = GetInventoryItemLink("player", slot)
		if link then
			local level, quality, equipSlot = Client.ItemLevel(link)
			if level and level > 0 and quality then
				if slot == 16 and equipSlot == "INVTYPE_2HWEAPON" then part = TWO_HANDS end
				score = score + level * (QUALITY[quality] or 1) * part
				items = items + 1
			else
				unknown = unknown + 1
			end
		end
	end
	if items == 0 then return end
	return score / 17 * 1.355, unknown
end

-- base stats -------------------------------------------------------------------------------

-- fn(name, value, percent, kind, items) for everything that raises this stat
-- right now: 1 to 5, or 6 for armor. A bonus for a form only counts in that form
function BCS:ForEachStatSource(stat, fn)
	local form
	if playerClass == "DRUID" then
		local power = UnitPowerType("player")
		form = power == 3 and "cat" or power == 1 and "bear" or nil
		-- the form itself: more armor from items
		local active = stat == 6 and Client.ActiveForm()
		if active then
			statSources.form = {}
			local lines = GetLines("SetShapeshift", active)
			for i = 2, getn(lines) do ReadStats("form", lines[1], lines[i]) end
			for _, source in ipairs(statSources.form) do
				if source.stat == 6 and source.items then fn(source.name, source.value, true, "form", true) end
			end
		end
	end
	for _, kind in ipairs({ "auras", "talents", "racials", "gear" }) do
		for _, source in ipairs(statSources[kind]) do
			if source.stat == stat and (not source.form or source.form == form or (source.form == "both" and form)) then
				fn(source.name, source.value, source.percent, kind, source.items)
			end
		end
	end
end

-- What a base stat gives, with the formulas of the server. The numbers are for 1 point, or how many points give 1%.
-- Crit and dodge from Agility are only known for level 60.
local STRENGTH_POWER = { WARRIOR = 2, PALADIN = 2, SHAMAN = 2, DRUID = 2 }
local AGILITY_POWER = { ROGUE = 1, HUNTER = 1 }
local AGILITY_RANGED = { WARRIOR = 1, ROGUE = 1, HUNTER = 2 }
local AGILITY_CRIT = { ROGUE = 29, HUNTER = 53 }
local AGILITY_DODGE = { ROGUE = 14.5, HUNTER = 26.5 }

local function WithPercentages(stat, value)
	BCS:ForEachStatSource(stat, function(_, more) value = value * (1 + more / 100) end)
	return floor(value + 0.5)
end

-- the first 20 points give 1 each
local function Pool(points, each)
	return math.min(points, 20) + math.max(points - 20, 0) * each
end

-- fn(name of the text, value) for everything this stat gives, in your current form
function BCS:ForEachStatEffect(stat, fn)
	local _, points = UnitStat("player", stat)
	if stat == 1 then
		fn("ATTACK_POWER", format("%d", WithPercentages(7, points * (STRENGTH_POWER[playerClass] or 1))))
		if STRENGTH_POWER[playerClass] and playerClass ~= "DRUID" and GetBlockChance() > 0 then
			fn("BLOCK_VALUE", format("%d", floor(points / 20)))
		end
	elseif stat == 2 then
		local power = AGILITY_POWER[playerClass]
		if playerClass == "DRUID" and UnitPowerType("player") == 3 then power = 1 end
		if power then fn("ATTACK_POWER", format("%d", WithPercentages(7, points * power))) end
		if AGILITY_RANGED[playerClass] then fn("RANGED_POWER", format("%d", points * AGILITY_RANGED[playerClass])) end
		if UnitLevel("player") == 60 then
			fn("CRIT", format("%.1f%%", points / (AGILITY_CRIT[playerClass] or 20)))
			fn("DODGE", format("%.1f%%", points / (AGILITY_DODGE[playerClass] or 20)))
		end
		fn("ARMOR", format("%d", points * 2))
	elseif stat == 3 then
		fn("HEALTH", format("%d", WithPercentages(8, Pool(points, 10))))
	elseif stat == 4 and SPIRIT[playerClass] then
		fn("MANA", format("%d", WithPercentages(9, Pool(points, 15))))
		local class = SPELL_CRIT[playerClass]
		if class then
			fn("SPELL_CRIT", format("%.1f%%", points / (class[2] + class[3] * UnitLevel("player"))))
		end
	elseif stat == 5 and SPIRIT[playerClass] then
		-- every 2 seconds, so 2.5 times in 5 seconds
		fn("MANA_5", format("%d", points / SPIRIT[playerClass][1] * (1 + auras.spirit_regen / 100) * 2.5))
	end
end
