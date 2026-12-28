if BetterCharacterStats_Classic then setfenv(1, BetterCharacterStats_Classic) end   -- 1.14.2, see Classic.lua

local _G = _G or getfenv(0)

BCS = BCS or {}

local L = BCS.L
local Client = BCS.Client
local getn, tinsert = table.getn, table.insert
local strfind, strupper, strlower, format = string.find, string.upper, string.lower, string.format
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min
local playerName = UnitName("player")
local _, playerClass = UnitClass("player")
local SPELL_HIT_CAP = 16   -- 83% to hit a level 63 boss, and never more than 99%
local FONT = "Interface\\AddOns\\BetterCharacterStats\\Fonts\\Myriad-Pro.ttf"

BCS.FONT = FONT

-- all groups, for the panel and for other addons
BCS.PLAYERSTAT_DROPDOWN_OPTIONS = {
	"PLAYERSTAT_BASE_STATS",
	"PLAYERSTAT_MELEE_COMBAT",
	"PLAYERSTAT_MELEE_BOSS",
	"PLAYERSTAT_RANGED_COMBAT",
	"PLAYERSTAT_SPELL_COMBAT",
	"PLAYERSTAT_SPELL_SCHOOLS",
	"PLAYERSTAT_DEFENSES",
	"PLAYERSTAT_DEFENSES_BOSS",
	"PLAYERSTAT_BOSS_CAPS",
}

function BCS:Print(message)
	DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99BCS|r: " .. message)
end

-- updating ---------------------------------------------------------------------------------

local eventFrame = CreateFrame("Frame", "BCSEventFrame", UIParent)
local wait          -- seconds until the next update, nil when nothing changed

local function IsVisible()
	return BCSFrame and BCSFrame:IsVisible()
end

local function OnUpdate()
	wait = wait - arg1
	if wait > 0 then return end
	wait = nil
	eventFrame:SetScript("OnUpdate", nil)
	if IsVisible() then BCS:UpdateStats() end
end

-- Several events often arrive together. Wait a moment, then update once.
-- While the window is closed there is nothing to do: it updates when it opens.
local function Changed(delay)
	BCS.needUpdate = true
	if not IsVisible() then return end
	if not wait then eventFrame:SetScript("OnUpdate", OnUpdate) end
	wait = delay
end

-- The client can load the texts of items, talents and buffs in the background,
-- and does not reliably say when they are there. After the window opens or the gear
-- changes, read everything a few more times.
local RETRY = { 0.5, 1, 2, 3, 5 }
local retry, retryTime
local retryAll
local retryFrame

local function ReadAgain(all)
	retryAll = all or (retryTime and retryAll)
	retry, retryTime = 1, RETRY[1]
	if not retryFrame then retryFrame = CreateFrame("Frame", "BCSRetryFrame", BCSFrame) end
	retryFrame:SetScript("OnUpdate", function()
		retryTime = retryTime - arg1
		if retryTime > 0 then return end
		retry = retry + 1
		retryTime = RETRY[retry]
		if not retryTime then retryFrame:SetScript("OnUpdate", nil) end
		if retryAll then BCS.needScanGear, BCS.needScanTalents = true, true end
		BCS.needScanAuras = true
		BCS:UpdateStats()
	end)
end

-- Tree of Life: druids tell their party how much healing it gives ----------------------------
-- "TREE,name" asks, "TREE,name,amount" answers. Older versions use the same messages.

local trees = {}
local lastRequest = -60

local function BestTree()
	local best = 0
	for _, amount in pairs(trees) do best = max(best, amount) end
	return best
end

-- ask only while the window is open, and not at every buff that changes
local function RequestTree()
	if not BCS:FindBuff(BCS.Patterns.TREE_AURA) then
		for name in pairs(trees) do trees[name] = nil end
		return
	end
	if GetNumPartyMembers() + GetNumRaidMembers() == 0 or GetTime() - lastRequest < 10 then return end
	lastRequest = GetTime()
	SendAddonMessage("bcs", "TREE," .. playerName, "PARTY")
end

local function OnMessage(text)
	if GetNumPartyMembers() + GetNumRaidMembers() == 0 then return end
	local _, _, kind, name, amount = strfind(text or "", "(%u+),([^,]+),?(%d*)")
	if kind ~= "TREE" or name == playerName then return end
	amount = tonumber(amount)
	if amount then
		if trees[name] ~= amount then
			trees[name] = amount
			Changed(0.1)
		end
	elseif playerClass == "DRUID" then
		BCS:RunScans()
		local _, tree = BCS:GetHealingPower()
		if tree then
			SendAddonMessage("bcs", "TREE," .. playerName .. "," .. floor(tree), "PARTY")
		end
	end
end

eventFrame:RegisterEvent("VARIABLES_LOADED")
eventFrame:RegisterEvent("UNIT_INVENTORY_CHANGED")
eventFrame:RegisterEvent("CHARACTER_POINTS_CHANGED")
eventFrame:RegisterEvent("PLAYER_AURAS_CHANGED")
eventFrame:RegisterEvent("CHAT_MSG_SKILL")
eventFrame:RegisterEvent("CHAT_MSG_ADDON")

eventFrame:SetScript("OnEvent", function()
	if event == "PLAYER_AURAS_CHANGED" then
		BCS.needScanAuras = true
		BCS.auraChanged = GetTime()
		Changed(0.1)
		if IsVisible() then ReadAgain() end
	elseif event == "CHAT_MSG_ADDON" then
		if arg1 == "bcs" then OnMessage(arg2) end
	elseif event == "UNIT_INVENTORY_CHANGED" then
		if arg1 == "player" then
			BCS.needScanGear = true
			BCS.gearChanged = GetTime()
			Changed(0.2)
			if IsVisible() then ReadAgain(true) end
		end
	elseif event == "CHARACTER_POINTS_CHANGED" then
		BCS.needScanTalents = true
		Changed(0.1)
	elseif event == "CHAT_MSG_SKILL" then
		Changed(0.1)
	elseif event == "VARIABLES_LOADED" then
		BCS:Load()
	end
end)

-- Some values are long, such as "24.8% (30.8%)". Then the whole side gets a narrower font
local fonts = {}
local function FitRows(prefix)
	local wide = false
	for i = 1, 6 do
		local label, text = _G[prefix .. i .. "Label"], _G[prefix .. i .. "StatText"]
		if not fonts[label] then fonts[label], fonts[text] = { label:GetFont() }, { text:GetFont() } end
		label:SetFont(fonts[label][1], fonts[label][2], fonts[label][3])
		text:SetFont(fonts[text][1], fonts[text][2], fonts[text][3])
		if label:GetStringWidth() + text:GetStringWidth() > 102 then wide = true end
	end
	if not wide then return end
	for i = 1, 6 do
		_G[prefix .. i .. "Label"]:SetFont(BCS.FONT, 11)
		_G[prefix .. i .. "StatText"]:SetFont(BCS.FONT, 11)
	end
end

function BCS:UpdateStats()
	BCS.needUpdate = false
	if BCS.needScanTalents then BCS:FindRole() end
	BCS:RunScans()
	RequestTree()
	BCS:UpdatePaperdollStats("PlayerStatFrameLeft", "PLAYERSTAT_BASE_STATS")
	BCS:UpdateRole("PlayerStatFrameRight")
	FitRows("PlayerStatFrameRight")
	BCS:UpdateWindow()
end

-- tooltips of the rows -----------------------------------------------------------------------

-- Keep an open tooltip up to date. The function is also stored on the frame,
-- so OnUpdate can call it the same way on both clients.
local function StatFrame_OnUpdate()
	this.time = (this.time or 0.2) - arg1
	if this.time > 0 then return end
	this.time = 0.2
	if this.showTooltip and GameTooltip:IsOwned(this) then this.showTooltip() end
end

local function SetTooltip(statFrame, fn)
	statFrame.showTooltip = fn
	statFrame:SetScript("OnEnter", fn)
	statFrame:SetScript("OnUpdate", fn and StatFrame_OnUpdate or nil)
end

-- a name on the left and a value on the right
local function Line(name, value, r, g, b)
	r, g, b = r or 1, g or 1, b or 1
	GameTooltip:AddDoubleLine(name, value, r, g, b, r, g, b)
end

-- "Fire spells: 23%" as such a line
local function AddValueLine(text)
	local _, _, name, value = strfind(text, "^(.-): (.+)$")
	if name then Line(name, value) else GameTooltip:AddLine(text, 1, 1, 1) end
end

local function StatFrame_OnEnter()
	GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
	-- the title has the value of the row, when it does not have one yet
	local title = this.tooltip
	local value = _G[this:GetName() .. "StatText"]:GetText()
	if value and not strfind(string.gsub(title, "|c%x%x%x%x%x%x%x%x", ""), "%d") then
		value = string.gsub(string.gsub(value, "|c%x%x%x%x%x%x%x%x", ""), "|r", "")
		title = title .. " " .. HIGHLIGHT_FONT_COLOR_CODE .. value .. FONT_COLOR_CODE_CLOSE
	end
	GameTooltip:SetText(title, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
	if this.tooltipSubtext then
		GameTooltip:AddLine(this.tooltipSubtext, NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, 1)
	end
	if this.tooltipExtra then AddValueLine(this.tooltipExtra) end
	if this.details then this.details() end
	GameTooltip:Show()
end

local function AddTooltip(statFrame)
	SetTooltip(statFrame, statFrame.tooltip and StatFrame_OnEnter or nil)
end

-- Everything that gives these stats. Buffs first and in green, then the rest
-- from high to low. A long list ends with what the last ones give together.
local MAX_LINES = 8
local function AddSourceLines(names, unit, only)
	local buffs, rest = {}, {}
	local multiplies = strfind(names[1], "haste")   -- haste can not be added up
	BCS:ForEachSource(names, function(name, value, kind)
		name = string.gsub(name, " %(%d+ [^%)]*%)", "")   -- "Wizard Oil (30 min)"
		local list = (kind == "auras" or kind == "game") and buffs or rest
		for _, source in ipairs(list) do
			if source.name == name and not multiplies then
				source.value = source.value + value
				return
			end
		end
		tinsert(list, { name = name, value = value, order = getn(list) })
	end)
	local function Higher(a, b)
		if a.value ~= b.value then return a.value > b.value end
		return a.order < b.order
	end
	table.sort(buffs, Higher)
	table.sort(rest, Higher)
	local suffix = only and " (" .. only .. ")" or ""
	for _, source in ipairs(buffs) do
		Line(source.name .. suffix, format("%+g%s", source.value, unit), 0.1, 1, 0.1)
	end
	local last = getn(rest)
	if not multiplies and last > MAX_LINES then last = MAX_LINES - 1 end
	local sum = 0
	for i, source in ipairs(rest) do
		if i <= last then
			Line(source.name .. suffix, format("%+g%s", source.value, unit), 0.7, 0.7, 0.7)
		else
			sum = sum + source.value
		end
	end
	if getn(rest) > last then Line(format(L.OTHER_SOURCES, getn(rest) - last), format("%+g%s", sum, unit), 0.7, 0.7, 0.7) end
end

local function HasBuff(names)
	local found = false
	BCS:ForEachSource(names, function(_, value, kind)
		if value > 0 and (kind == "auras" or kind == "game") then found = true end
	end)
	return found
end

-- green while a buff gives some of it, like the base stats
local function MarkBuffed(statFrame, names)
	local text = _G[statFrame:GetName() .. "StatText"]
	local value = text:GetText()
	if value and HasBuff(names) and not strfind(value, "|c") then
		text:SetText(GREEN_FONT_COLOR_CODE .. value .. FONT_COLOR_CODE_CLOSE)
	end
end

local function SchoolName(school)
	-- the hit and haste talents of warlocks are for Affliction spells
	return L["SPELL_SCHOOL_" .. strupper(school)]
end

local function Percent(value)
	return format("%.4g%%", floor(value * 10 + 0.5) / 10)
end

-- Hit, crit and haste for spells look the same: the value for all spells, and
-- between brackets the value for your best school when that is higher.
local function SchoolText(kind, value)
	local best = BCS:GetBestSchool(kind)
	if best > value + 0.05 then return Percent(value) .. " (" .. Percent(best) .. ")" end
	return Percent(value)
end

-- the totals per school that differ, then what gives each point
local function AddSchoolLines(kind, value, names)
	for _, school in ipairs(BCS.SCHOOLS) do
		local total = BCS:GetSchoolTotal(kind, school)
		if total > value + 0.05 then
			local name = SchoolName(school)
			if playerClass == "WARLOCK" and school == "shadow" and kind ~= "crit" then name = L.AFFLICTION end
			AddValueLine(format(L.SCHOOL_TOTAL, name, Percent(total)))
		end
	end
	AddSourceLines(names, "%")
	local shown = {}
	for _, school in ipairs(BCS.SCHOOLS) do
		for _, stat in ipairs(BCS:GetSchoolStats(kind, school)) do
			if not shown[stat] then
				shown[stat] = true
				local name = SchoolName(school)
				if playerClass == "WARLOCK" and kind == "crit" then name = L.DESTRUCTION end
				if playerClass == "WARLOCK" and kind ~= "crit" and school == "shadow" then name = L.AFFLICTION end
				AddSourceLines({ stat }, "%", name)
			end
		end
	end
end

-- label and value of a row
local function SetRow(statFrame, label, value, tooltip, subtext)
	local name = statFrame:GetName()
	_G[name .. "Label"]:SetText(label)
	_G[name .. "StatText"]:SetText(value)
	if tooltip then
		statFrame.tooltip = tooltip
		statFrame.tooltipSubtext = subtext
		AddTooltip(statFrame)
	end
end

local function AddWeaponLines(low, high, speed)
	if not low or not speed or speed <= 0 then return end
	Line(L.DAMAGE, max(floor(low), 1) .. " - " .. max(ceil(high), 1))
	Line(L.ATTACK_SPEED, format("%.2f", speed))
	Line(L.DPS, format("%.1f", (low + high) / 2 / speed))
end

-- how a boss sees you: all of it in one place, for every defensive stat
local function AddSurvival()
	Line(L.AVOIDANCE_BOSS, Percent(BCS:GetAvoidance(3)))
	local _, armor = UnitArmor("player")
	local reduction = armor / (85 * 63 + 400)
	Line(L.ARMOR_BOSS, Percent(100 * reduction / (reduction + 1)))
	Line(L.CRIT_BOSS, Percent(BCS:GetCritTaken()))
end

-- Special attacks miss as if you hold one weapon. Two weapons only make the
-- normal attacks miss more, so always say which of the two a number is for.
local function AddMissChances()
	local main, off = BCS:GetMHWeaponSkill(), BCS:GetOHWeaponSkill()
	local special = BCS:GetMissChance(main)
	if Client.HasOffhandWeapon() then
		Line(L.SPECIAL_MISS, Percent(special))
		local white, whiteOff = BCS:GetDualWieldMissChance(main), BCS:GetDualWieldMissChance(off, true)
		Line(L.WHITE_MISS, Percent(white) .. (whiteOff ~= white and " | " .. Percent(whiteOff) or ""))
	else
		Line(L.ALL_MISS, Percent(special))
	end
end

local function Header(text) GameTooltip:AddLine(text, NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b) end

local function AddSourceList(own, buffs)
	for _, line in ipairs(own) do Line(line.name, format("%+d", line.points), 0.7, 0.7, 0.7) end
	for _, line in ipairs(buffs) do
		if line.value < 0 then
			Line(line.name, format("%+d", line.points), 1, 0.1, 0.1)
		else
			Line(line.name, format("%+d", line.points), 0.1, 1, 0.1)
		end
	end
end

-- What percentages give together, divided between them. Together they turn before
-- into total. Returns the sum of the rounded parts
local function Divide(percentages, before, total)
	local factor, sum = 1, 0
	for _, line in ipairs(percentages) do factor = factor * (1 + line.value / 100) end
	for _, line in ipairs(percentages) do
		local part = math.log(1 + line.value / 100)
		if math.abs(factor - 1) > 0.0001 then
			part = (total - before) * part / math.log(factor)
		else
			part = before * part
		end
		line.points = floor(part + 0.5)
		sum = sum + line.points
	end
	return sum
end

-- Your own points, without gear, talents and buffs. The game tells them while no
-- percentage is active, so remember them. Otherwise count the points on the gear
local function OwnPoints(stat, rest, percentages)
	local current, _, more, less = UnitStat("player", stat)
	local level = UnitLevel("player")
	if type(BCSConfig.own) ~= "table" or BCSConfig.own.level ~= level then BCSConfig.own = { level = level } end
	if not percentages[1] then BCSConfig.own[stat] = current - more - less end
	local own = tonumber(BCSConfig.own[stat]) or rest - BCS:GetGearPoints(stat)
	if own < 0 or own > rest then own = rest end
	return own
end

-- Where a base stat (1 to 5) or armor (6) comes from. The lines add up to the total
local function AddStatSources(stat, total)
	local own, buffs, percentages, ofItems = {}, {}, {}, {}
	local factor, itemFactor, flat = 1, 1, 0
	BCS:ForEachStatSource(stat, function(name, value, percent, kind, items)
		if percent and value <= -100 then return end
		local line = { name = name, value = value, points = value }
		if percent then
			line.name = format("%s (%d%%)", name, value)
			if items then
				itemFactor = itemFactor * (1 + value / 100)
				tinsert(ofItems, line)
			else
				factor = factor * (1 + value / 100)
				tinsert(percentages, line)
			end
		else
			flat = flat + value
		end
		tinsert(kind == "auras" and buffs or own, line)
	end)
	local rest = total - flat - Divide(percentages, total / factor, total)
	GameTooltip:AddLine(" ")
	Header(L.COMES_FROM)
	if stat == 6 then
		local _, agility = UnitStat("player", 2)
		local fromAgility = math.min(agility * 2, math.max(rest, 0))
		rest = rest - fromAgility
		rest = rest - Divide(ofItems, rest / itemFactor, rest)
		Line(L.GEAR, format("%+d", rest), 0.7, 0.7, 0.7)
		Line(Client.StatName(2), format("%+d", fromAgility), 0.7, 0.7, 0.7)
	else
		local natural = OwnPoints(stat, rest, percentages)
		Line(L.CHARACTER, format("%+d", natural), 0.7, 0.7, 0.7)
		if rest ~= natural then Line(L.GEAR, format("%+d", rest - natural), 0.7, 0.7, 0.7) end
	end
	AddSourceList(own, buffs)
end

local function AddGearScore()
	local score, unknown = BCS:GetGearScore()
	if not score then return end
	GameTooltip:AddLine(" ")
	Line(L.GEAR_SCORE, format("%.1f", score))
	if unknown > 0 then GameTooltip:AddLine(format(L.UNKNOWN_ITEMS, unknown), 0.7, 0.7, 0.7) end
end

-- a number with its bonus, green when higher and red when lower
local function FormatStat(name, base, posBuff, negBuff, statFrame, text)
	local effective = max(0, base + posBuff + negBuff)
	local tooltip = HIGHLIGHT_FONT_COLOR_CODE .. name .. " " .. effective
	if posBuff == 0 and negBuff == 0 then
		text:SetText(effective)
	else
		tooltip = tooltip .. " (" .. base .. FONT_COLOR_CODE_CLOSE
		if posBuff > 0 then
			tooltip = tooltip .. GREEN_FONT_COLOR_CODE .. "+" .. posBuff .. FONT_COLOR_CODE_CLOSE
		end
		if negBuff < 0 then
			tooltip = tooltip .. RED_FONT_COLOR_CODE .. " " .. negBuff .. FONT_COLOR_CODE_CLOSE
		end
		tooltip = tooltip .. HIGHLIGHT_FONT_COLOR_CODE .. ")"
		text:SetText((negBuff < 0 and RED_FONT_COLOR_CODE or GREEN_FONT_COLOR_CODE) .. effective .. FONT_COLOR_CODE_CLOSE)
	end
	statFrame.tooltip = tooltip .. FONT_COLOR_CODE_CLOSE
end

local function AddRacialHaste()
	local name, race = UnitRace("player")
	if race == "NightElf" then Line(name, "+1%", 0.7, 0.7, 0.7) end
end

local function AddAttackHaste()
	AddRacialHaste()
	AddSourceLines({ "haste", "attack_haste" }, "%")
end

local function StatFrameMeleeDamage_OnEnter()
	-- Main hand weapon
	GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
	GameTooltip:SetText(INVTYPE_WEAPONMAINHAND, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
	GameTooltip:AddDoubleLine(ATTACK_SPEED_COLON, format("%.2f", this.attackSpeed), NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
	GameTooltip:AddDoubleLine(DAMAGE_COLON, this.damage, NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
	GameTooltip:AddDoubleLine(DAMAGE_PER_SECOND, format("%.1f", this.dps), NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
	-- Check for offhand weapon
	if this.offhandAttackSpeed then
		GameTooltip:AddLine("\n")
		GameTooltip:AddLine(INVTYPE_WEAPONOFFHAND, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
		GameTooltip:AddDoubleLine(ATTACK_SPEED_COLON, format("%.2f", this.offhandAttackSpeed), NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
		GameTooltip:AddDoubleLine(DAMAGE_COLON, this.offhandDamage, NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
		GameTooltip:AddDoubleLine(DAMAGE_PER_SECOND, format("%.1f", this.offhandDps), NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
	end
	if this.haste and this.haste > 0 then
		GameTooltip:AddLine("\n")
		GameTooltip:AddDoubleLine(L.HASTE_COLON, Percent(this.haste), NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
		AddAttackHaste()
		if this.armorPen and this.armorPen > 0 then
			GameTooltip:AddDoubleLine(L.ARMOR_PEN_COLON, format("%d", this.armorPen), NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
		end
	elseif this.armorPen and this.armorPen > 0 then
		GameTooltip:AddLine("\n")
		GameTooltip:AddDoubleLine(L.ARMOR_PEN_COLON, format("%d", this.armorPen), NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
	end
	GameTooltip:Show()
end

local function StatFrameRangedDamage_OnEnter()
	if not this.damage then
		return
	end
	GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
	GameTooltip:SetText(INVTYPE_RANGED, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
	GameTooltip:AddDoubleLine(ATTACK_SPEED_COLON, format("%.2f", this.attackSpeed), NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
	GameTooltip:AddDoubleLine(DAMAGE_COLON, this.damage, NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
	GameTooltip:AddDoubleLine(DAMAGE_PER_SECOND, format("%.1f", this.dps), NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
	if this.haste and this.haste > 0 then
		GameTooltip:AddLine("\n")
		GameTooltip:AddDoubleLine(L.HASTE_COLON, Percent(this.haste), NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
		AddAttackHaste()
		if this.armorPen and this.armorPen > 0 then
			GameTooltip:AddDoubleLine(L.ARMOR_PEN_COLON, format("%d", this.armorPen), NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
		end
	elseif this.armorPen and this.armorPen > 0 then
		GameTooltip:AddLine("\n")
		GameTooltip:AddDoubleLine(L.ARMOR_PEN_COLON, format("%d", this.armorPen), NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
	end
	GameTooltip:Show()
end

local function AddDamageTooltip(damageText, statFrame, speed, offhandSpeed, ranged)
	local rangedAttackSpeed, minDamage, maxDamage, physicalBonusPos, physicalBonusNeg, percent
	local minOffHandDamage, maxOffHandDamage

	if ranged then
		rangedAttackSpeed, minDamage, maxDamage, physicalBonusPos, physicalBonusNeg, percent = UnitRangedDamage("player")
		speed = rangedAttackSpeed
	else
		minDamage, maxDamage, minOffHandDamage, maxOffHandDamage, physicalBonusPos, physicalBonusNeg, percent = UnitDamage("player")
	end

	local displayMin = max(floor(minDamage), 1)
	local displayMax = max(ceil(maxDamage), 1)

	minDamage = (minDamage / percent) - physicalBonusPos - physicalBonusNeg
	maxDamage = (maxDamage / percent) - physicalBonusPos - physicalBonusNeg

	local baseDamage = (minDamage + maxDamage) * 0.5
	local fullDamage = (baseDamage + physicalBonusPos + physicalBonusNeg) * percent
	local totalBonus = (fullDamage - baseDamage)
	local damagePerSecond = (max(fullDamage, 1) / speed)
	local damageTooltip = max(floor(minDamage), 1) .. " - " .. max(ceil(maxDamage), 1)

	if totalBonus < 0.1 and totalBonus > -0.1 then
		totalBonus = 0
	end

	if (totalBonus == 0) then
		if ((displayMin < 100) and (displayMax < 100)) then
			damageText:SetText(displayMin .. " - " .. displayMax)
		else
			damageText:SetText(displayMin .. "-" .. displayMax)
		end
	else
		local color
		if (totalBonus > 0) then
			color = GREEN_FONT_COLOR_CODE
		else
			color = RED_FONT_COLOR_CODE
		end
		if ((displayMin < 100) and (displayMax < 100)) then
			damageText:SetText(color .. displayMin .. " - " .. displayMax .. FONT_COLOR_CODE_CLOSE)
		else
			damageText:SetText(color .. displayMin .. "-" .. displayMax .. FONT_COLOR_CODE_CLOSE)
		end
		if (physicalBonusPos > 0) then
			damageTooltip = damageTooltip .. GREEN_FONT_COLOR_CODE .. " +" .. physicalBonusPos .. FONT_COLOR_CODE_CLOSE
		end
		if (physicalBonusNeg < 0) then
			damageTooltip = damageTooltip .. RED_FONT_COLOR_CODE .. " " .. physicalBonusNeg .. FONT_COLOR_CODE_CLOSE
		end
		if (percent > 1) then
			damageTooltip = damageTooltip .. GREEN_FONT_COLOR_CODE .. " x" .. floor(percent * 100 + 0.5) .. "%|r"
		elseif (percent < 1) then
			damageTooltip = damageTooltip .. RED_FONT_COLOR_CODE .. " x" .. floor(percent * 100 + 0.5) .. "%|r"
		end
	end
	statFrame.damage = damageTooltip
	statFrame.attackSpeed = speed
	statFrame.dps = damagePerSecond

	-- If there's an offhand speed then add the offhand info to the tooltip
	if (offhandSpeed) then
		minOffHandDamage = (minOffHandDamage / percent) - physicalBonusPos - physicalBonusNeg
		maxOffHandDamage = (maxOffHandDamage / percent) - physicalBonusPos - physicalBonusNeg

		local offhandBaseDamage = (minOffHandDamage + maxOffHandDamage) * 0.5
		local offhandFullDamage = (offhandBaseDamage + physicalBonusPos + physicalBonusNeg) * percent
		local offhandDamagePerSecond = (max(offhandFullDamage, 1) / offhandSpeed)
		local offhandDamageTooltip = max(floor(minOffHandDamage), 1) .. " - " .. max(ceil(maxOffHandDamage), 1)
		if (physicalBonusPos > 0) then
			offhandDamageTooltip = offhandDamageTooltip .. GREEN_FONT_COLOR_CODE .. " +" .. physicalBonusPos .. FONT_COLOR_CODE_CLOSE
		end
		if (physicalBonusNeg < 0) then
			offhandDamageTooltip = offhandDamageTooltip .. RED_FONT_COLOR_CODE .. " " .. physicalBonusNeg .. FONT_COLOR_CODE_CLOSE
		end
		if (percent > 1) then
			offhandDamageTooltip = offhandDamageTooltip .. GREEN_FONT_COLOR_CODE .. " x" .. floor(percent * 100 + 0.5) .. "%|r"
		elseif (percent < 1) then
			offhandDamageTooltip = offhandDamageTooltip .. RED_FONT_COLOR_CODE .. " x" .. floor(percent * 100 + 0.5) .. "%|r"
		end
		statFrame.offhandDamage = offhandDamageTooltip
		statFrame.offhandAttackSpeed = offhandSpeed
		statFrame.offhandDps = offhandDamagePerSecond
	else
		statFrame.offhandAttackSpeed = nil
	end

	statFrame.haste = BCS:GetHaste()
	statFrame.armorPen, statFrame.armorPenFromTalent = BCS:GetArmorPen()

	if ranged then
		statFrame.armorPen = statFrame.armorPen - statFrame.armorPenFromTalent
		SetTooltip(statFrame, StatFrameRangedDamage_OnEnter)
	else
		SetTooltip(statFrame, StatFrameMeleeDamage_OnEnter)
	end
end

function BCS:SetStat(statFrame, statIndex)
	local label = _G[statFrame:GetName() .. "Label"]
	local text = _G[statFrame:GetName() .. "StatText"]

	label:SetText(Client.StatName(statIndex) .. ":")
	local _, effectiveStat, posBuff, negBuff = UnitStat("player", statIndex)

	-- the list in the tooltip explains the number, so its title stays short
	statFrame.tooltip = Client.StatName(statIndex) .. " " .. effectiveStat

	-- red when something lowers the stat, even if there are buffs as well
	if negBuff < 0 then
		text:SetText(RED_FONT_COLOR_CODE .. effectiveStat .. FONT_COLOR_CODE_CLOSE)
	elseif posBuff > 0 then
		text:SetText(GREEN_FONT_COLOR_CODE .. effectiveStat .. FONT_COLOR_CODE_CLOSE)
	else
		text:SetText(effectiveStat)
	end

	SetTooltip(statFrame, function()
		-- the numbers replace the sentence of the game. A stat that gives your class
		-- nothing keeps the sentence
		local gives = false
		BCS:ForEachStatEffect(statIndex, function(name, value)
			if not gives then
				gives = true
				GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
				GameTooltip:SetText(this.tooltip, 1, 1, 1)
				Header(L.GIVES_YOU)
			end
			Line(L["GIVES_" .. name], value)
		end)
		if not gives then Client.ShowStatTooltip(statIndex) end
		local _, total = UnitStat("player", statIndex)
		AddStatSources(statIndex, total)
		GameTooltip:Show()
	end)
end

function BCS:SetArmor(statFrame, levelDifference)
	local label = _G[statFrame:GetName() .. "Label"]
	local text = _G[statFrame:GetName() .. "StatText"]
	local base, effectiveArmor, armor, posBuff, negBuff = UnitArmor("player")

	label:SetText(ARMOR_COLON)

	FormatStat(ARMOR, base, posBuff, negBuff, statFrame, text)

	local level = UnitLevel("player") + (levelDifference or 0)
	local armorReduction = effectiveArmor / ((85 * level) + 400)
	armorReduction = 100 * (armorReduction / (armorReduction + 1))

	statFrame.tooltipSubtext = format(ARMOR_TOOLTIP, level, armorReduction)

	AddTooltip(statFrame)
end

-- Fighting a level 63 boss. Turtle and the original game use different rules
-- for weapon skill. "/bcs rules" switches between them.
local BOSS_SKILL = 315

function BCS:UseTurtleRules()
	if BCSConfig.rules then return BCSConfig.rules == "turtle" end
	return TURTLE_WOW_VERSION ~= nil or CLASSIC_CLIENT == true
end

-- miss chance before any hit bonus
function BCS:GetBaseMissChance(wepSkill)
	local missing = BOSS_SKILL - wepSkill
	if BCS:UseTurtleRules() or missing > 10 then return 5 + missing * 0.2 end
	return 5 + missing * 0.1
end

function BCS:GetMissChanceRaw(wepSkill, offhand)
	local hit = BCS:GetHitRating()
	if offhand then hit = hit + BCS:GetOffhandHitBonus() end
	-- the original game ignores 1% hit at more than 10 points missing
	if not BCS:UseTurtleRules() and BOSS_SKILL - wepSkill > 10 and hit > 0 then hit = hit - 1 end
	return BCS:GetBaseMissChance(wepSkill) - hit
end

local function Clamp(value, low, high)
	return max(low, min(value, high))
end

function BCS:GetMissChance(wepSkill)
	return Clamp(BCS:GetMissChanceRaw(wepSkill), 0, 60)
end

function BCS:GetDualWieldMissChance(wepSkill, offhand)
	return Clamp(BCS:GetMissChanceRaw(wepSkill, offhand) + 19, 0, 60)
end

function BCS:GetGlanceChance()
	return 40
end

-- how much damage a glancing blow keeps
function BCS:GetGlanceReduction(wepSkill)
	if BCS:UseTurtleRules() then
		return Clamp(65 + (wepSkill - 300) * 2, 1, 95)
	end
	local missing = BOSS_SKILL - wepSkill
	local low = Clamp(1.3 - 0.05 * missing, 0.01, 0.91)
	local high = Clamp(1.2 - 0.03 * missing, 0.2, 0.99)
	return 100 * (low + high) / 2
end

function BCS:GetDodgeChance(wepSkill)
	return max(5 + (BOSS_SKILL - wepSkill) * 0.1, 0)
end

function BCS:GetDualWieldCritCap(wepSkill, offhand)
	return Clamp(100 - BCS:GetDualWieldMissChance(wepSkill, offhand) - BCS:GetGlanceChance() - BCS:GetDodgeChance(wepSkill), 0, 100)
end

function BCS:GetCritCap(wepSkill)
	return Clamp(100 - BCS:GetMissChance(wepSkill) - BCS:GetGlanceChance() - BCS:GetDodgeChance(wepSkill), 0, 100)
end

function BCS:GetEffectiveBlockChance(leveldiff)
	local block = GetBlockChance() - ((5 * leveldiff) * 0.04)
	if block < 0 then
		block = 0
	end
	return block
end

function BCS:GetEffectiveParryChance(leveldiff)
	local parry = GetParryChance() - ((5 * leveldiff) * 0.04)
	if parry < 0 then
		parry = 0
	end
	return parry
end

function BCS:GetEffectiveDodgeChance(leveldiff)
	local dodge = GetDodgeChance() - ((5 * leveldiff) * 0.04)
	if dodge < 0 then
		dodge = 0
	end
	return dodge
end

function BCS:SetDamage(statFrame)
	local damageText = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]
	local speed, offhandSpeed = UnitAttackSpeed("player")

	label:SetText(DAMAGE_COLON)

	AddDamageTooltip(damageText, statFrame, speed, offhandSpeed)
end

function BCS:SetAttackSpeed(statFrame)
	local damageText = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]
	local speed, offhandSpeed = UnitAttackSpeed("player")

	speed = format("%.2f", speed)
	if (offhandSpeed) then
		offhandSpeed = format("%.2f", offhandSpeed)
	end
	local text
	if (offhandSpeed) then
		text = speed .. " | " .. offhandSpeed
	else
		text = speed
	end

	AddDamageTooltip(damageText, statFrame, speed, offhandSpeed)

	label:SetText(SPEED .. ":")
	damageText:SetText(text)
end

function BCS:SetAttackPower(statFrame)
	local text = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]
	local base, posBuff, negBuff = UnitAttackPower("player")

	label:SetText(ATTACK_POWER_COLON)

	FormatStat(MELEE_ATTACK_POWER, base, posBuff, negBuff, statFrame, text)
	statFrame.tooltipSubtext = format(MELEE_ATTACK_POWER_TOOLTIP, max((base + posBuff + negBuff), 0) / ATTACK_POWER_MAGIC_NUMBER)
	statFrame.details = function()
		local speed, offhandSpeed = UnitAttackSpeed("player")
		local low, high, offLow, offHigh = UnitDamage("player")
		AddWeaponLines(low, high, speed)
		if offhandSpeed then
			Line(INVTYPE_WEAPONOFFHAND, " ")
			AddWeaponLines(offLow, offHigh, offhandSpeed)
		end
		Line(L.WEAPON_SKILL, BCS:GetMHWeaponSkill())
		AddSourceLines({ "attack_power" }, "")
	end

	AddTooltip(statFrame)
end

function BCS:SetSpellPower(statFrame, school)
	local text = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]

	if school then
		local base, _, _, dmgOnly = BCS:GetSpellPower()
		local fromSchool = BCS:GetSpellPower(school)
		local total = base + dmgOnly + fromSchool

		if fromSchool > 0 then
			text:SetText(GREEN_FONT_COLOR_CODE .. total .. FONT_COLOR_CODE_CLOSE)
		else
			text:SetText(total)
		end

		label:SetText(L["SPELL_SCHOOL_" .. strupper(school)])

		if fromSchool > 0 then
			statFrame.tooltip = format(L.SPELL_SCHOOL_SECONDARY_TOOLTIP, school, total, base + dmgOnly, fromSchool)
		else
			statFrame.tooltip = format(L.SPELL_SCHOOL_TOOLTIP, school, total)
		end
		statFrame.tooltipSubtext = format(L.SPELL_SCHOOL_TOOLTIP_SUB, strlower(school))
		statFrame.tooltipExtra = format(L.SCHOOL_STATS, Percent(BCS:GetSchoolTotal("hit", strlower(school))),
			Percent(BCS:GetSchoolTotal("crit", strlower(school))), Percent(BCS:GetSchoolTotal("haste", strlower(school))))
	else
		local damageAndHealing, secondaryPower, secondaryName, damageOnly = BCS:GetSpellPower()
		local total = damageAndHealing + damageOnly

		label:SetText(L.SPELL_POWER_COLON)
		if secondaryPower > 0 then
			text:SetText(GREEN_FONT_COLOR_CODE..total + secondaryPower)
		else
			text:SetText(total + secondaryPower)
		end

		if secondaryPower ~= 0 then
			statFrame.tooltip = format(L.SPELL_POWER_SECONDARY_TOOLTIP, total + secondaryPower, total, secondaryPower, secondaryName)
			statFrame.tooltipSubtext = L.SPELL_POWER_SECONDARY_TOOLTIP_SUB
		else
			statFrame.tooltip = format(L.SPELL_POWER_TOOLTIP, total)
			statFrame.tooltipSubtext = L.SPELL_POWER_TOOLTIP_SUB
		end
	end

	SetTooltip(statFrame, function()
		StatFrame_OnEnter()
		local names = { "damage_and_healing", "only_damage" }
		if school then
			-- only what this school has extra
			local both, _, _, damageOnly = BCS:GetSpellPower()
			Line(L.ALL_SPELLS, both + damageOnly)
			names = { strlower(school) }
		else
			local _, best, bestName, _, fromSpirit = BCS:GetSpellPower()
			if best > 0 then tinsert(names, strlower(bestName)) end
			if fromSpirit > 0 then Line(L.FROM_SPIRIT, "+" .. fromSpirit, 0.7, 0.7, 0.7) end
		end
		AddSourceLines(names, "")
		GameTooltip:Show()
	end)
end

function BCS:SetHitRating(statFrame, ratingType)
	local text = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]
	label:SetText(L.MELEE_HIT_RATING_COLON)

	if ratingType == "MELEE" then
		text:SetText(BCS:GetHitRating().."%")

		statFrame.tooltip = L.MELEE_HIT_TOOLTIP
		statFrame.tooltipSubtext = L.MELEE_HIT_TOOLTIP_SUB
		SetTooltip(statFrame, function()
			StatFrame_OnEnter()
			local _, special = BCS:GetHitCap("SPECIAL")
			local _, white = BCS:GetHitCap("WHITE")
			if white ~= special then
				Line(L.NEEDED_SPECIAL, Percent(special))
				Line(L.NEEDED_WHITE, Percent(white))
			else
				Line(L.NEEDED_BOSS, Percent(special))
			end
			AddMissChances()
			AddSourceLines({ "hit" }, "%")
			GameTooltip:Show()
		end)

	elseif ratingType == "RANGED" then
		-- If no ranged attack then set to n/a
		if UnitHasRelicSlot("player") or not GetInventoryItemLink("player", 18) then
			text:SetText(NOT_APPLICABLE)
			return
		end

		text:SetText(BCS:GetRangedHitRating().."%")

		statFrame.tooltip = L.RANGED_HIT_TOOLTIP
		statFrame.tooltipSubtext = L.RANGED_HIT_TOOLTIP_SUB
		statFrame.details = function()
			local _, need = BCS:GetHitCap("RANGED")
			Line(L.NEEDED_BOSS, Percent(need))
			AddSourceLines({ "hit", "ranged_hit" }, "%")
		end
		AddTooltip(statFrame)

	elseif ratingType == "SPELL" then
		local spell_hit = BCS:GetSpellHitRating()
		local spellPen = BCS:GetSpellPen()

		text:SetText(SchoolText("hit", spell_hit))

		statFrame.tooltip = L.SPELL_HIT_TOOLTIP
		statFrame.tooltipSubtext = L.SPELL_HIT_TOOLTIP_SUB

		SetTooltip(statFrame, function()
			StatFrame_OnEnter()
			Line(L.NEEDED_BOSS, SPELL_HIT_CAP .. "%")
			AddSchoolLines("hit", spell_hit, { "spell_hit" })
			if spellPen > 0 then
				AddValueLine(format(L.SPELL_PEN, spellPen))
			end
			GameTooltip:Show()
		end)
	end
end

function BCS:SetMeleeCritChance(statFrame)
	local text = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]

	label:SetText(L.MELEE_CRIT_COLON)
	text:SetText(Percent(BCS:GetCritChance()))

	statFrame.tooltip = L.MELEE_CRIT_TOOLTIP
	statFrame.tooltipSubtext = L.MELEE_CRIT_TOOLTIP_SUB
	statFrame.details = function()
		Line(L.AGAINST_BOSS, Percent(max(0, BCS:GetCritChance() - 3)))
		local skill = BCS:GetMHWeaponSkill()
		Line(L.MOST_THAT_HELPS, Percent(3 + (Client.HasOffhandWeapon() and BCS:GetDualWieldCritCap(skill) or BCS:GetCritCap(skill))))
	end

	AddTooltip(statFrame)
end

function BCS:SetWeaponSkill(statFrame)
	local text = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]

	label:SetText(L.WEAPON_SKILL_COLON)

	local mainHandSkillBase, mainHandSkillMod, offHandSkillBase, offHandSkillMod = UnitAttackBothHands("player")
	local mainHandTotal = mainHandSkillBase + mainHandSkillMod
	local offHandTotal = offHandSkillBase + offHandSkillMod

	if Client.HasOffhandWeapon() then
		text:SetText(format("%d | %d", mainHandTotal, offHandTotal))
	else
		text:SetText(format("%d", mainHandTotal))
	end

	statFrame.tooltip = L.MELEE_WEAPON_SKILL_TOOLTIP
	statFrame.tooltipSubtext = L.MELEE_WEAPON_SKILL_TOOLTIP_SUB
	statFrame.details = function()
		Line(L.BOSS_DODGES, Percent(BCS:GetDodgeChance(BCS:GetMHWeaponSkill())))
		Line(L.GLANCING_DAMAGE, Percent(BCS:GetGlanceReduction(BCS:GetMHWeaponSkill())))
	end

	AddTooltip(statFrame)
end

function BCS:SetRangedWeaponSkill(statFrame)
	local text = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]

	label:SetText(L.WEAPON_SKILL_COLON)

	-- If no ranged attack then set to n/a
	if UnitHasRelicSlot("player") or not GetInventoryItemLink("player", 18) then
		text:SetText(NOT_APPLICABLE)
		return
	end

	local rangedSkillBase, rangedSkillMod = UnitRangedAttack("player")
 	text:SetText(format("%d", rangedSkillBase + rangedSkillMod))

	statFrame.tooltip = L.RANGED_WEAPON_SKILL_TOOLTIP
	statFrame.tooltipSubtext = L.RANGED_WEAPON_SKILL_TOOLTIP_SUB

	AddTooltip(statFrame)
end

function BCS:SetBossMissChance(statFrame)
	local frame = statFrame
	local text = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]
	label:SetText(Client.HasOffhandWeapon() and L.WHITE_MISS_COLON or L.MISS_CHANCE_COLON)

	local mh_miss = BCS:GetMissChance(BCS:GetMHWeaponSkill())

	if Client.HasOffhandWeapon() then
		text:SetText(format("%.1f%% | %.1f%%",
				BCS:GetDualWieldMissChance(BCS:GetMHWeaponSkill()),
				BCS:GetDualWieldMissChance(BCS:GetOHWeaponSkill(), true)))
	else
		text:SetText(format("%.1f%%", mh_miss))
	end

	statFrame.tooltip = format(L.MELEE_MISS_VS_BOSS_TOOLTIP)
	statFrame.tooltipSubtext = format(L.MELEE_MISS_VS_BOSS_TOOLTIP_SUB)
	statFrame.details = AddMissChances
	AddTooltip(statFrame)
end

function BCS:SetBossGlanceReduction(statFrame)
	local text = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]
	label:SetText(L.GLANCE_REDUCTION_COLON)

	if Client.HasOffhandWeapon() then
		text:SetText(format("%d%% | %d%%",
				BCS:GetGlanceReduction(BCS:GetMHWeaponSkill()),
				BCS:GetGlanceReduction(BCS:GetOHWeaponSkill())))
	else
		text:SetText(format("%d%%", BCS:GetGlanceReduction(BCS:GetMHWeaponSkill())))
	end

	statFrame.tooltip = format(L.MELEE_GLANCE_VS_BOSS_TOOLTIP)
	statFrame.tooltipSubtext = format(L.MELEE_GLANCE_VS_BOSS_TOOLTIP_SUB)
	AddTooltip(statFrame)
end

function BCS:SetBossDodgeChance(statFrame)
	local text = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]
	label:SetText(L.DODGE_CHANCE_COLON)
	if Client.HasOffhandWeapon() then
		text:SetText(format("%.1f%% | %.1f%%",
				BCS:GetDodgeChance(BCS:GetMHWeaponSkill()),
				BCS:GetDodgeChance(BCS:GetOHWeaponSkill())))
	else
		text:SetText(format("%.1f%%", BCS:GetDodgeChance(BCS:GetMHWeaponSkill())))
	end

	statFrame.tooltip = format(L.MELEE_DODGE_VS_BOSS_TOOLTIP)
	statFrame.tooltipSubtext = format(L.MELEE_DODGE_VS_BOSS_TOOLTIP_SUB)
	AddTooltip(statFrame)
end

function BCS:SetBossCritCap(statFrame)
	local text = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]
	label:SetText(L.CRIT_CAP_COLON)

	if Client.HasOffhandWeapon() then
		text:SetText(format("%.1f%% | %.1f%%",
				BCS:GetDualWieldCritCap(BCS:GetMHWeaponSkill()),
				BCS:GetDualWieldCritCap(BCS:GetOHWeaponSkill(), true)))
	else
		text:SetText(format("%.1f%%", BCS:GetCritCap(BCS:GetMHWeaponSkill())))
	end

	statFrame.tooltip = L.MELEE_CRIT_CAP_VS_BOSS_TOOLTIP
	statFrame.tooltipSubtext = format(L.MELEE_CRIT_CAP_VS_BOSS_TOOLTIP_SUB)
	AddTooltip(statFrame)
end

function BCS:SetEffectiveBossCrit(statFrame)
	local text = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]
	label:SetText(L.BOSS_CRIT_COLON)

	local critChance = BCS:GetCritChance() - 3 -- 3 % crit reduction vs lvl 63
	if Client.HasOffhandWeapon() then
		text:SetText(format("%.1f%% | %.1f%%",
				math.min(critChance, BCS:GetDualWieldCritCap(BCS:GetMHWeaponSkill())),
				math.min(critChance, BCS:GetDualWieldCritCap(BCS:GetOHWeaponSkill(), true))
		))
	else
		text:SetText(format("%.1f%%", math.min(critChance, BCS:GetCritCap(BCS:GetMHWeaponSkill()))))
	end

	statFrame.tooltip = format(L.MELEE_EFF_CRIT_VS_BOSS_TOOLTIP)
	statFrame.tooltipSubtext = format(L.MELEE_EFF_CRIT_VS_BOSS_TOOLTIP_SUB)
	AddTooltip(statFrame)
end

function BCS:SetSpellCritChance(statFrame)
	local text = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]

	label:SetText(L.SPELL_CRIT_SHORT)

	local generic = BCS:GetSpellCritChance()
	local spell1, spell2, spell3, spell4, spell5, spell6 = BCS:GetSpellCritFromClass(playerClass)
	local total1 = generic + spell1
	local total2 = generic + spell2
	local total3 = generic + spell3
	local total4 = generic + spell4
	local total5 = generic + spell5
	local total6 = generic + spell6

	if total1 > 100 then total1 = 100 end
	if total2 > 100 then total2 = 100 end
	if total3 > 100 then total3 = 100 end
	if total4 > 100 then total4 = 100 end
	if total5 > 100 then total5 = 100 end
	if total6 > 100 then total6 = 100 end

	-- warlock spells that can crit are all destruction so just add this to generic
	local all = generic
	if playerClass == "WARLOCK" then
		all = total1
	-- if priest have both talents add lowest to generic cos there will be no more spells left that can crit
	elseif playerClass == "PRIEST" then
		all = min(total2, total3)
	end
	text:SetText(SchoolText("crit", all))

	statFrame.tooltip = L.SPELL_CRIT_TOOLTIP
	statFrame.tooltipSubtext = L.SPELL_CRIT_TOOLTIP_SUB

	SetTooltip(statFrame, function()
		StatFrame_OnEnter()
		if playerClass == "DRUID" then
			if spell1 > 0 then
				AddValueLine(format(L.CRIT_MOONFIRE, total1))
			end
			if spell2 > 0 then
				AddValueLine(format(L.CRIT_REGROWTH, total2))
			end

		elseif playerClass == "PALADIN" then
			if spell1 > 0 then
				AddValueLine(format(L.CRIT_HOLYLIGHT, total1))
			end
			if spell2 > 0 then
				AddValueLine(format(L.CRIT_FLASHOFLIGHT, total2))
			end
			if spell3 > 0 then
				AddValueLine(format(L.CRIT_HOLYSHOCK, total3))
			end

		elseif playerClass == "WARLOCK" then
			if spell3 > 0 and spell3 ~= spell1 then
				AddValueLine(format(L.CRIT_FIRE, total1 + spell3))
				if spell2 > 0 and (total2 + spell3) ~= total3 then
					AddValueLine(format(L.CRIT_SEARING, total2 + spell3))
				end
			else
				if spell2 > 0 and spell2 ~= spell1 then
					AddValueLine(format(L.CRIT_SEARING, total2))
				end
			end

		elseif playerClass == "PRIEST" then -- all healing spells are holy, change tooltip if player have both talents
			if spell1 > 0 then
				if spell3 > 0 then
					AddValueLine(format(L.CRIT_HEALING, total1))
				end
				AddValueLine(format(L.CRIT_HOLY, total1 + spell3))
			end
			if spell2 > 0 then
				AddValueLine(format(L.CRIT_DISC, total2 + spell3))
			end
			if spell3 > 0 then
				if spell2 > 0 then
					AddValueLine(format(L.CRIT_SHADOW, total3))
				else
					AddValueLine(format(L.CRIT_OFFENCE, total3))
				end
			end
			if spell4 > 0 then
				AddValueLine(format(L.CRIT_PRAYER, total4 + spell1))
			end

		elseif playerClass == "MAGE" then -- dont show specific spells if they have same chance as fire spells
			if spell1 > 0 then
				AddValueLine(format(L.CRIT_ARCANE, total1))
			end
			if spell2 > 0 then
				AddValueLine(format(L.CRIT_FIRE, total2))
			end
			if spell3 > 0 and spell3 ~= spell2 then
				AddValueLine(format(L.CRIT_FIREBLAST, total3))
			end
			if spell4 > 0 and spell4 ~= spell2 then
				AddValueLine(format(L.CRIT_SCORCH, total4))
			end
			if spell5 > 0 and spell5 ~= spell2 then
				AddValueLine(format(L.CRIT_FLAMESTRIKE, total5))
			end
			if spell6 > 0 then
				AddValueLine(format(L.CRIT_FROZEN, total6))
			end

		elseif playerClass == "SHAMAN" then
			if spell1 > 0 then
				AddValueLine(format(L.CRIT_LIGHTNINGBOLT, total1))
			end
			if spell2 > 0 then
				AddValueLine(format(L.CRIT_CHAINLIGHTNING, total2))
			end
			if spell3 > 0 then
				AddValueLine(format(L.CRIT_LIGHTNINGSHIELD, total3))
			end
			if spell4 > 0 then
				AddValueLine(format(L.CRIT_FIREFROST, total4))
			end
			if spell5 > 0 then
				AddValueLine(format(L.CRIT_HEALING, total5))
			end
			if spell6 > 0 then
				AddValueLine(format(L.CRIT_INSTANT, total6))
			end
		end

		-- what is left after gear, talents and buffs
		local rest = generic
		BCS:ForEachSource({ "spell_crit" }, function(_, value) rest = rest - value end)
		if rest >= 0.05 then Line(L.FROM_INTELLECT, "+" .. Percent(rest), 0.7, 0.7, 0.7) end
		AddSchoolLines("crit", 1000, { "spell_crit" })
		GameTooltip:Show()
	end)
end

function BCS:SetRangedCritChance(statFrame)
	local text = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]

	label:SetText(L.RANGED_CRIT_COLON)

	-- If no ranged attack then set to n/a
	if UnitHasRelicSlot("player") or not GetInventoryItemLink("player", 18) then
		text:SetText(NOT_APPLICABLE)
		return
	end

	local crit = BCS:GetRangedCritChance()
	text:SetText(Percent(crit))

	statFrame.tooltip = L.RANGED_CRIT_TOOLTIP
	statFrame.tooltipSubtext = L.RANGED_CRIT_TOOLTIP_SUB
	statFrame.details = function() Line(L.AGAINST_BOSS, Percent(max(0, crit - 3))) end

	AddTooltip(statFrame)
end

function BCS:SetHealing(statFrame)
	local text = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]
	local damageAndHealing = BCS:GetSpellPower()
	local healingOnly, treebonus, ironclad = BCS:GetHealingPower()
	local total = damageAndHealing + healingOnly
	local tooltipExtra

	if ironclad > 0 then
		tooltipExtra = format(L.IRONCLAD, ironclad)
	end

	total = total + max(treebonus or 0, BestTree())

	label:SetText(L.HEAL_POWER_COLON)
	text:SetText(format("%d", total))

	if healingOnly ~= 0 then
		statFrame.tooltip = format(L.SPELL_HEALING_POWER_SECONDARY_TOOLTIP, total, damageAndHealing, healingOnly)
	else
		statFrame.tooltip = format(L.SPELL_HEALING_POWER_TOOLTIP, total)
	end
	statFrame.tooltipSubtext = L.SPELL_HEALING_POWER_TOOLTIP_SUB
	statFrame.tooltipExtra = tooltipExtra
	statFrame.details = function()
		local _, _, _, _, fromSpirit = BCS:GetSpellPower()
		if fromSpirit > 0 then Line(L.FROM_SPIRIT, "+" .. fromSpirit, 0.7, 0.7, 0.7) end
		AddSourceLines({ "damage_and_healing", "healing" }, "")
	end
	AddTooltip(statFrame)
end

function BCS:SetManaRegen(statFrame)
	local text = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]

	label:SetText(L.MANA_REGEN_COLON)

	-- if not a mana user and not a druid set to N/A
	if UnitPowerType("player") ~= 0 and playerClass ~= "DRUID" then
		text:SetText(NOT_APPLICABLE)
		return
	end

	local base, casting, mp5 = BCS:GetManaRegen()
	local mp2 = mp5 * 0.4
	local totalRegen = base + mp2
	local totalRegenWhileCasting = (casting / 100) * base + mp2

	if totalRegenWhileCasting ~= totalRegen then
		text:SetText(format("%d (%d)", totalRegen, totalRegenWhileCasting))
	else
		text:SetText(format("%d", totalRegen))
	end

	statFrame.tooltip = format(L.SPELL_MANA_REGEN_TOOLTIP, totalRegen)
	statFrame.tooltipSubtext = L.SPELL_MANA_REGEN_TOOLTIP_SUB
	statFrame.details = function()
		Line(L.WHILE_CASTING, format("%d", totalRegenWhileCasting))
		Line(L.FROM_SPIRIT, format("+%d", base), 0.7, 0.7, 0.7)
		if mp5 > 0 then
			Line(L.FROM_MP5, format("+%d", mp2), 0.7, 0.7, 0.7)
			GameTooltip:AddLine(format(L.MP5, mp5), 0.7, 0.7, 0.7)
		end
		if casting > 0 then GameTooltip:AddLine(format(L.CASTING_PART, casting), 0.7, 0.7, 0.7, 1) end
	end

	AddTooltip(statFrame)
end

function BCS:SetSpellHaste(statFrame)
	local text = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]

	label:SetText(L.HASTE_COLON)
	local _, haste = BCS:GetHaste()
	text:SetText(SchoolText("haste", haste))

	statFrame.tooltip = L.SPELL_HASTE_TOOLTIP
	statFrame.tooltipSubtext = L.SPELL_HASTE_TOOLTIP_SUB
	SetTooltip(statFrame, function()
		StatFrame_OnEnter()
		AddRacialHaste()
		AddSchoolLines("haste", haste, { "haste", "spell_haste" })
		GameTooltip:Show()
	end)
end

function BCS:SetDodge(statFrame, leveldiff)
	local text = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]

	label:SetText(L.DODGE_COLON)
	text:SetText(Percent(BCS:GetEffectiveDodgeChance(leveldiff)))

	statFrame.tooltip = L.PLAYER_DODGE_TOOLTIP
	statFrame.tooltipSubtext = L.PLAYER_DODGE_TOOLTIP_SUB

	AddTooltip(statFrame)
end

function BCS:SetParry(statFrame, leveldiff)
	local text = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]

	label:SetText(L.PARRY_COLON)
	text:SetText(Percent(BCS:GetEffectiveParryChance(leveldiff)))

	statFrame.tooltip = L.PLAYER_PARRY_TOOLTIP
	statFrame.tooltipSubtext = L.PLAYER_PARRY_TOOLTIP_SUB

	AddTooltip(statFrame)
end

function BCS:SetBlock(statFrame, leveldiff)
	local text = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]
	local blockChance = BCS:GetEffectiveBlockChance(leveldiff)
	local tooltipExtra

	if blockChance > 0 then
		tooltipExtra = format(L.BLOCK_VALUE, BCS:GetBlockValue())
	end

	label:SetText(L.BLOCK_COLON)
	text:SetText(Percent(blockChance))

	statFrame.tooltip = L.PLAYER_BLOCK_TOOLTIP
	statFrame.tooltipSubtext = L.PLAYER_BLOCK_TOOLTIP_SUB
	statFrame.tooltipExtra = tooltipExtra
	AddTooltip(statFrame)
end

-- the chance that a hit misses you, or that you dodge, parry or block it
function BCS:GetAvoidance(leveldiff)
	local base, mod = Client.Defense()
	local miss = 5 + (base + mod - (UnitLevel("player") + leveldiff) * 5) * 0.04
	return max(0, miss + BCS:GetEffectiveBlockChance(leveldiff) + BCS:GetEffectiveParryChance(leveldiff)
		+ BCS:GetEffectiveDodgeChance(leveldiff))
end

function BCS:SetTotalAvoidance(statFrame, leveldiff)
	local text = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]

	local total = BCS:GetAvoidance(leveldiff)

	label:SetText(L.TOTAL_COLON)
	text:SetText(Percent(total))
	statFrame.details = AddSurvival

	statFrame.tooltip = L.TOTAL_AVOIDANCE_TOOLTIP
	statFrame.tooltipSubtext = L.TOTAL_AVOIDANCE_TOOLTIP_SUB

	AddTooltip(statFrame)
end

function BCS:SetDefense(statFrame)
	local label = _G[statFrame:GetName() .. "Label"]
	local text = _G[statFrame:GetName() .. "StatText"]

	local base, modifier = Client.Defense()
	local posBuff = 0
	local negBuff = 0

	label:SetText(DEFENSE_COLON)

	if (modifier > 0) then
		posBuff = modifier
	elseif (modifier < 0) then
		negBuff = modifier
	end

	FormatStat(DEFENSE_COLON, base, posBuff, negBuff, statFrame, text)

	statFrame.tooltip = L.DEFENSE_TOOLTIP
	statFrame.tooltipSubtext = L.DEFENSE_TOOLTIP_SUB
	statFrame.details = function()
		Line(L.NEEDED_BOSS, BCS.DEFENSE_CAP)
		Line(L.CRIT_BOSS, Percent(BCS:GetCritTaken()))
		GameTooltip:AddLine(L.CRIT_TAKEN_NOTE, 0.7, 0.7, 0.7, 1)
	end

	AddTooltip(statFrame)
end

function BCS:SetRangedDamage(statFrame)
	local label = _G[statFrame:GetName() .. "Label"]
	local damageText = _G[statFrame:GetName() .. "StatText"]

	label:SetText(DAMAGE_COLON)

	-- If no ranged attack then set to n/a
	if UnitHasRelicSlot("player") or not GetInventoryItemLink("player", 18) then
		damageText:SetText(NOT_APPLICABLE)
		statFrame.damage = nil
		return
	end

	AddDamageTooltip(damageText, statFrame, nil, nil, true)
end

function BCS:SetRangedAttackSpeed(statFrame)
	local label = _G[statFrame:GetName() .. "Label"]
	local damageText = _G[statFrame:GetName() .. "StatText"]

	label:SetText(SPEED .. ":")

	-- If no ranged attack then set to n/a
	if UnitHasRelicSlot("player") or not GetInventoryItemLink("player", 18) then
		damageText:SetText(NOT_APPLICABLE)
		statFrame.damage = nil
		return
	end

	AddDamageTooltip(damageText, statFrame, nil, nil, true)

	damageText:SetText(format("%.2f", (UnitRangedDamage("player"))))
end

function BCS:SetRangedAttackPower(statFrame)
	local text = _G[statFrame:GetName() .. "StatText"]
	local label = _G[statFrame:GetName() .. "Label"]

	label:SetText(ATTACK_POWER_COLON)

	-- If no ranged attack then set to n/a
	if UnitHasRelicSlot("player") or not GetInventoryItemLink("player", 18) then
		text:SetText(NOT_APPLICABLE)
		return
	end

	if HasWandEquipped() then
		text:SetText("--")
		return
	end

	local base, posBuff, negBuff = UnitRangedAttackPower("player")

	FormatStat(RANGED_ATTACK_POWER, base, posBuff, negBuff, statFrame, text)
	statFrame.tooltipSubtext = format(RANGED_ATTACK_POWER_TOOLTIP, max((base + posBuff + negBuff), 0) / ATTACK_POWER_MAGIC_NUMBER)
	statFrame.details = function()
		local speed, low, high = UnitRangedDamage("player")
		AddWeaponLines(low, high, speed)
		Line(L.WEAPON_SKILL, BCS:GetRangedWeaponSkill())
		AddSourceLines({ "ranged_attack_power" }, "")
	end

	AddTooltip(statFrame)
end

-- what you have / what you need, green when you have enough
local function Progress(have, need, unit)
	local text = format("%.4g", have) .. " / " .. format("%.4g", need) .. unit
	if have >= need then return GREEN_FONT_COLOR_CODE .. text .. FONT_COLOR_CODE_CLOSE end
	return text
end

-- your hit, and what you need against a boss
function BCS:GetHitCap(kind)
	local hit, skill = BCS:GetHitRating(), BCS:GetMHWeaponSkill()
	if kind == "RANGED" then hit, skill = BCS:GetRangedHitRating(), BCS:GetRangedWeaponSkill() end
	local need = BCS:GetBaseMissChance(skill)
	if not BCS:UseTurtleRules() and BOSS_SKILL - skill > 10 then need = need + 1 end
	if kind == "WHITE" and Client.HasOffhandWeapon() then need = need + 19 end
	return hit, max(need, 0)
end

function BCS:SetHitCap(statFrame, kind)
	local label, tooltip = L["CAP_" .. kind], L["CAP_" .. kind .. "_TOOLTIP"]
	local subtext = L["CAP_" .. kind .. "_TOOLTIP_SUB"]
	if kind == "SPELL" then
		local hit, fire, frost, arcane, shadow, holy = BCS:GetSpellHitRating()
		hit = hit + max(fire, frost, arcane, shadow, holy)
		SetRow(statFrame, label, Progress(hit, SPELL_HIT_CAP, "%"), tooltip, subtext)
		return
	end
	if kind == "RANGED" and (UnitHasRelicSlot("player") or not GetInventoryItemLink("player", 18)) then
		SetRow(statFrame, label, NOT_APPLICABLE)
		return
	end
	local hit, need = BCS:GetHitCap(kind)
	SetRow(statFrame, label, Progress(hit, need, "%"), tooltip, subtext)
end

-- A boss has 5% crit, and 0.04% more or less for each point his 315 skill
-- differs from your defense: at 440 defense nothing is left.
local DEFENSE_CAP = BOSS_SKILL + 5 / 0.04
BCS.DEFENSE_CAP = DEFENSE_CAP

function BCS:GetCritTaken()
	local base, modifier = Client.Defense()
	return max(0, (DEFENSE_CAP - base - modifier) * 0.04)
end

function BCS:SetDefenseCap(statFrame)
	local base, modifier = Client.Defense()
	SetRow(statFrame, DEFENSE_COLON, Progress(base + modifier, DEFENSE_CAP, ""), L.CAP_DEFENSE_TOOLTIP, L.CAP_DEFENSE_TOOLTIP_SUB)
end

function BCS:SetCritTaken(statFrame)
	SetRow(statFrame, L.CRIT_TAKEN_COLON, Percent(BCS:GetCritTaken()), L.CRIT_TAKEN_TOOLTIP, L.CRIT_TAKEN_TOOLTIP_SUB)
end

function BCS:UpdatePaperdollStats(prefix, index)
	for i = 1, 6 do
		local frame = _G[prefix .. i]
		SetTooltip(frame, nil)
		frame.tooltip = nil
		frame.tooltipSubtext = nil
		frame.tooltipExtra = nil
		frame.details = nil
	end

	local stat1 = _G[prefix .. 1]
	local stat2 = _G[prefix .. 2]
	local stat3 = _G[prefix .. 3]
	local stat4 = _G[prefix .. 4]
	local stat5 = _G[prefix .. 5]
	local stat6 = _G[prefix .. 6]

	if (index == "PLAYERSTAT_BASE_STATS") then
		BCS:SetStat(stat1, 1)
		BCS:SetStat(stat2, 2)
		BCS:SetStat(stat3, 3)
		BCS:SetStat(stat4, 4)
		BCS:SetStat(stat5, 5)
		BCS:SetArmor(stat6)
		-- the numbers replace the sentence here as well
		stat6.tooltipSubtext = nil
		local _, total = UnitArmor("player")
		stat6.tooltip = ARMOR .. " " .. total
		stat6.details = function()
			local _, armor = UnitArmor("player")
			local level = UnitLevel("player")
			local reduction = armor / (85 * level + 400)
			Header(L.GIVES_YOU)
			Line(L.LESS_DAMAGE, Percent(100 * reduction / (reduction + 1)))
			AddStatSources(6, armor)
			AddGearScore()
		end
	elseif (index == "PLAYERSTAT_MELEE_COMBAT") then
		BCS:SetWeaponSkill(stat1)
		BCS:SetDamage(stat2)
		BCS:SetAttackSpeed(stat3)
		BCS:SetAttackPower(stat4)
		BCS:SetHitRating(stat5, "MELEE")
		BCS:SetMeleeCritChance(stat6)
	elseif (index == "PLAYERSTAT_MELEE_BOSS") then
		BCS:SetWeaponSkill(stat1)
		BCS:SetBossMissChance(stat2)
		BCS:SetBossDodgeChance(stat3)
		BCS:SetBossGlanceReduction(stat4)
		BCS:SetBossCritCap(stat5)
		BCS:SetEffectiveBossCrit(stat6)
	elseif (index == "PLAYERSTAT_RANGED_COMBAT") then
		BCS:SetRangedWeaponSkill(stat1)
		BCS:SetRangedDamage(stat2)
		BCS:SetRangedAttackSpeed(stat3)
		BCS:SetRangedAttackPower(stat4)
		BCS:SetHitRating(stat5, "RANGED")
		BCS:SetRangedCritChance(stat6)
	elseif (index == "PLAYERSTAT_SPELL_COMBAT") then
		-- School-specific spell power is already cached by ScanAllGear
		BCS:SetSpellPower(stat1)
		BCS:SetHitRating(stat2, "SPELL")
		BCS:SetSpellCritChance(stat3)
		BCS:SetHealing(stat4)
		BCS:SetManaRegen(stat5)
		BCS:SetSpellHaste(stat6)
	elseif (index == "PLAYERSTAT_SPELL_SCHOOLS") then
		BCS:SetSpellPower(stat1, "Arcane")
		BCS:SetSpellPower(stat2, "Fire")
		BCS:SetSpellPower(stat3, "Frost")
		BCS:SetSpellPower(stat4, "Holy")
		BCS:SetSpellPower(stat5, "Nature")
		BCS:SetSpellPower(stat6, "Shadow")
	elseif (index == "PLAYERSTAT_DEFENSES") then
		BCS:SetArmor(stat1)
		BCS:SetDefense(stat2)
		BCS:SetDodge(stat3, 0)
		BCS:SetParry(stat4, 0)
		BCS:SetBlock(stat5, 0)
		BCS:SetTotalAvoidance(stat6, 0)
	elseif (index == "PLAYERSTAT_DEFENSES_BOSS") then
		BCS:SetArmor(stat1, 3)
		BCS:SetDefense(stat2)
		BCS:SetDodge(stat3, 3)
		BCS:SetParry(stat4, 3)
		BCS:SetBlock(stat5, 3)
		BCS:SetTotalAvoidance(stat6, 3)
	elseif (index == "PLAYERSTAT_BOSS_CAPS") then
		BCS:SetHitCap(stat1, "SPECIAL")
		BCS:SetHitCap(stat2, "WHITE")
		BCS:SetHitCap(stat3, "RANGED")
		BCS:SetHitCap(stat4, "SPELL")
		BCS:SetDefenseCap(stat5)
		BCS:SetCritTaken(stat6)
	end
end

-- roles ---------------------------------------------------------------------------------------

local function Rename(statFrame, label) _G[statFrame:GetName() .. "Label"]:SetText(label) end

function BCS:SetAttackHaste(statFrame)
	local haste = BCS:GetHaste()
	SetRow(statFrame, L.HASTE_COLON, Percent(haste), L.ATTACK_HASTE_TOOLTIP, L.ATTACK_HASTE_TOOLTIP_SUB)
	statFrame.details = function()
		local speed, offhandSpeed = UnitAttackSpeed("player")
		Line(L.ATTACK_SPEED, format("%.2f", speed) .. (offhandSpeed and format(" | %.2f", offhandSpeed) or ""))
		AddAttackHaste()
	end
	MarkBuffed(statFrame, { "haste", "attack_haste" })
end

-- your best school, or spell penetration when all schools are the same
local function SetBestSchool(statFrame)
	local _, best, name = BCS:GetSpellPower()
	if best > 0 then
		BCS:SetSpellPower(statFrame, name)
		Rename(statFrame, name .. ":")
		-- green only while a buff is active, like the other rows
		local text = _G[statFrame:GetName() .. "StatText"]
		text:SetText((string.gsub(string.gsub(text:GetText(), "|c%x%x%x%x%x%x%x%x", ""), "|r", "")))
		MarkBuffed(statFrame, { "damage_and_healing", "only_damage", strlower(name) })
	else
		SetRow(statFrame, L.PENETRATION_COLON, BCS:GetSpellPen(), L.PENETRATION_TOOLTIP, L.PENETRATION_TOOLTIP_SUB)
	end
end

-- spell damage without the extra of one school: that has its own row
local function SetGeneralPower(statFrame)
	local both, _, _, damageOnly = BCS:GetSpellPower()
	SetRow(statFrame, L.SPELL_POWER_FULL, both + damageOnly, format(L.SPELL_POWER_TOOLTIP, both + damageOnly), L.SPELL_POWER_TOOLTIP_SUB)
	statFrame.details = function()
		local _, _, _, _, fromSpirit = BCS:GetSpellPower()
		for _, school in ipairs(BCS.SCHOOLS) do
			local extra = BCS:GetSpellPower(school)
			if extra > 0 then Line(SchoolName(school), both + damageOnly + extra) end
		end
		if fromSpirit > 0 then Line(L.FROM_SPIRIT, "+" .. fromSpirit, 0.7, 0.7, 0.7) end
		AddSourceLines({ "damage_and_healing", "only_damage" }, "")
	end
	MarkBuffed(statFrame, { "damage_and_healing", "only_damage" })
end

local function SetRegen(statFrame, whileCasting)
	BCS:SetManaRegen(statFrame)
	local base, casting, mp5 = BCS:GetManaRegen()
	if statFrame.tooltip then
		local part = whileCasting and casting / 100 or 1
		_G[statFrame:GetName() .. "StatText"]:SetText(format("%d", base * part + mp5 * 0.4))
	end
	Rename(statFrame, whileCasting and L.WHILE_CASTING_COLON or L.MANA_REGEN_FULL)
end

local function Survival(set)
	return function(statFrame)
		set(BCS, statFrame, 0)
		local boss = set == BCS.SetDodge and BCS:GetEffectiveDodgeChance(3) or set == BCS.SetParry and BCS:GetEffectiveParryChance(3)
			or BCS:GetEffectiveBlockChance(3)
		statFrame.details = function()
			Line(L.AGAINST_BOSS, Percent(boss))
			AddSurvival()
		end
		local text = _G[statFrame:GetName() .. "StatText"]
		local _, _, value = strfind(text:GetText(), "([%d%.]+)")
		text:SetText(format("%.1f%%", tonumber(value)))
	end
end

-- one decimal is enough here
local function Shorten(statFrame)
	local text = _G[statFrame:GetName() .. "StatText"]
	local _, _, value = strfind(text:GetText() or "", "^([%d%.]+)%%$")
	if value then text:SetText(format("%.1f%%", tonumber(value))) end
end

local ROWS = {
	attack_power = function(f) BCS:SetAttackPower(f) Rename(f, L.ATTACK_POWER_FULL) end,
	damage = function(f) BCS:SetDamage(f) end,
	hit = function(f) BCS:SetHitRating(f, "MELEE") Rename(f, L.HIT_COLON) MarkBuffed(f, { "hit" }) end,
	crit = function(f) BCS:SetMeleeCritChance(f) Rename(f, L.SPELL_CRIT_SHORT) Shorten(f) end,
	haste = function(f) BCS:SetAttackHaste(f) end,
	weapon_skill = function(f)
		BCS:SetWeaponSkill(f)
		local text = _G[f:GetName() .. "StatText"]
		local main, off = BCS:GetMHWeaponSkill(), BCS:GetOHWeaponSkill()
		local two = Client.HasOffhandWeapon() and main ~= off
		text:SetText(two and main .. " | " .. off or main)
		Rename(f, two and L.SKILL_COLON or L.WEAPON_SKILL_FULL)
	end,
	defense = function(f)
		BCS:SetDefense(f)
		local base, modifier = Client.Defense()
		_G[f:GetName() .. "StatText"]:SetText(base + modifier)
	end,
	dodge = Survival(BCS.SetDodge),
	parry = Survival(BCS.SetParry),
	block = Survival(BCS.SetBlock),
	avoidance = function(f) BCS:SetTotalAvoidance(f, 0) Rename(f, L.AVOIDANCE_COLON) Shorten(f) end,
	ranged_attack_power = function(f) BCS:SetRangedAttackPower(f) Rename(f, L.ATTACK_POWER_FULL) end,
	ranged_damage = function(f) BCS:SetRangedDamage(f) end,
	ranged_hit = function(f) BCS:SetHitRating(f, "RANGED") Rename(f, L.HIT_COLON) end,
	ranged_crit = function(f) BCS:SetRangedCritChance(f) Rename(f, L.SPELL_CRIT_SHORT) Shorten(f) end,
	ranged_speed = function(f) BCS:SetRangedAttackSpeed(f) Rename(f, L.ATTACK_SPEED .. ":") end,
	spell_power = SetGeneralPower,
	best_school = SetBestSchool,
	spell_hit = function(f) BCS:SetHitRating(f, "SPELL") Rename(f, L.HIT_COLON) MarkBuffed(f, { "spell_hit" }) end,
	spell_crit = function(f) BCS:SetSpellCritChance(f) MarkBuffed(f, { "spell_crit" }) end,
	spell_haste = function(f) BCS:SetSpellHaste(f) MarkBuffed(f, { "haste", "spell_haste" }) end,
	healing = function(f) BCS:SetHealing(f) MarkBuffed(f, { "damage_and_healing", "healing" }) end,
	regen = function(f) SetRegen(f) end,
	casting_regen = function(f) SetRegen(f, true) end,
}

local ROLES = {
	tank = { "defense", "dodge", "parry", "block", "avoidance", "hit" },
	feral = { "attack_power", "hit", "crit", "haste", "dodge", "defense" },
	melee = { "attack_power", "damage", "hit", "crit", "haste", "weapon_skill" },
	ranged = { "ranged_attack_power", "ranged_damage", "ranged_hit", "ranged_crit", "ranged_speed", "regen" },
	caster = { "spell_power", "best_school", "spell_hit", "spell_crit", "spell_haste", "regen" },
	healer = { "healing", "spell_power", "spell_crit", "spell_haste", "regen", "casting_regen" },
}
BCS.ROLE_NAMES = { "tank", "feral", "melee", "ranged", "caster", "healer" }

-- the role of each talent tree, the last one is for a character without talents
local TREES = {
	WARRIOR = { "melee", "melee", "tank", "melee" },
	PALADIN = { "healer", "tank", "melee", "melee" },
	SHAMAN = { "caster", "melee", "healer", "melee" },
	DRUID = { "caster", "feral", "healer", "feral" },
	PRIEST = { "healer", "healer", "caster", "healer" },
	ROGUE = { "melee", "melee", "melee", "melee" },
	HUNTER = { "ranged", "ranged", "ranged", "ranged" },
}

function BCS:FindRole()
	local trees = TREES[playerClass]
	local best, role = 0, trees and trees[4] or "caster"
	for tab = 1, GetNumTalentTabs() do
		local points = 0
		for talent = 1, GetNumTalents(tab) do
			local _, _, _, _, rank = GetTalentInfo(tab, talent)
			points = points + (rank or 0)
		end
		if points > best and trees and trees[tab] then best, role = points, trees[tab] end
	end
	BCS.foundRole = role
end

function BCS:IsRole(role) return ROLES[role] ~= nil end

function BCS:GetRole()
	if ROLES[BCSConfig.role or ""] then return BCSConfig.role, false end
	if not BCS.foundRole then BCS:FindRole() end
	return BCS.foundRole, true
end

function BCS:UpdateRole(prefix)
	local stats = ROLES[BCS:GetRole()]
	for i = 1, 6 do
		local frame = _G[prefix .. i]
		SetTooltip(frame, nil)
		frame.tooltip, frame.tooltipSubtext, frame.tooltipExtra, frame.details = nil, nil, nil, nil
		ROWS[stats[i]](frame)
	end
end

-- frames -------------------------------------------------------------------------------------

local BACKGROUND = "Interface\\PaperDollInfoFrame\\UI-Character-StatBackground"

-- the three parts of the background of a panel
local function CreateBackground(parent, name, x)
	local parts = {
		{ "Top", 16, 0, 0.125 }, { "Middle", 53, 0.125, 0.1953125 }, { "Bottom", 16, 0.484375, 0.609375 },
	}
	local y = 0
	for _, part in ipairs(parts) do
		local texture = parent:CreateTexture(name .. part[1], "BORDER")
		texture:SetTexture(BACKGROUND)
		texture:SetWidth(115)
		texture:SetHeight(part[2])
		texture:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
		texture:SetTexCoord(0, 0.8984375, part[3], part[4])
		y = y - part[2]
	end
end

-- six rows with a label and a value: name1 to name6
function BCS:CreateRows(parent, name, x, y, width, font)
	for i = 1, 6 do
		local row = CreateFrame("Frame", name .. i, parent)
		row:SetWidth(width or 104)
		row:SetHeight(13)
		row:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y - (i - 1) * 13)
		row:EnableMouse(true)
		row:SetScript("OnLeave", function() GameTooltip:Hide() end)
		local label = row:CreateFontString(name .. i .. "Label", "BACKGROUND", "GameFontNormalSmall")
		label:SetPoint("LEFT", row, "LEFT", 0, 0)
		if font then label:SetFont(font, 11) end
		-- the game shows this layer while the mouse is on the row
		local glow = row:CreateTexture(nil, "HIGHLIGHT")
		glow:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
		glow:SetPoint("TOPLEFT", row, "TOPLEFT", -3, 0)
		glow:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 3, 0)
		glow:SetVertexColor(1, 0.82, 0, 0.35)
		glow:SetBlendMode("ADD")   -- keeps the text below it bright
		-- its own frame, other addons know it by this name
		local stat = CreateFrame("Frame", name .. i .. "Stat", row)
		stat:SetWidth(30)
		stat:SetHeight(13)
		stat:SetPoint("RIGHT", row, "RIGHT", 0, 0)
		local text = stat:CreateFontString(name .. i .. "StatText", "BACKGROUND", "GameFontHighlightSmall")
		text:SetPoint("RIGHT", stat, "RIGHT", 0, 0)
		text:SetJustifyH("RIGHT")
		if font then text:SetFont(font, 11) end
	end
end

-- The same place, size and artwork as the default stats: the base stats on the
-- left, what matters for your role on the right.
local function CreateBox()
	local frame = CreateFrame("Frame", "BCSFrame", PaperDollFrame)
	frame:SetWidth(230)
	frame:SetHeight(78)
	frame:SetPoint("TOPLEFT", PaperDollFrame, "TOPLEFT", 67, -291)
	CreateBackground(frame, "PlayerStatLeft", 0)
	CreateBackground(frame, "PlayerStatRight", 115)
	BCS:CreateRows(frame, "PlayerStatFrameLeft", 6, -3)
	BCS:CreateRows(frame, "PlayerStatFrameRight", 121, -3)
	frame:SetScript("OnShow", function()
		BCS.needScanGear, BCS.needScanTalents, BCS.needScanAuras = true, true, true
		BCS:UpdateStats()
		ReadAgain(true)
	end)
	CharacterAttributesFrame:Hide()
	Client.StopDefaultStats()
end

function BCS:Load()
	if BCSFrame then return end
	BCSConfig = BCSConfig or {}
	BCS.needScanGear, BCS.needScanTalents, BCS.needScanAuras = true, true, true
	BCS.gearChanged, BCS.auraChanged = GetTime(), GetTime()
	BCS.needUpdate = true
	CreateBox()
	BCS:CreateWindow()
end
