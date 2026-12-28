setfenv(1, BetterCharacterStats_Classic)

-- The game functions that differ between the clients, 1.14.2 version.
-- compat.lua has the same functions for 1.12.1.

BCS = BCS or {}
local C = {}
BCS.Client = C

C.MAX_BUFFS = 40
C.MAX_DEBUFFS = 40

-- fill the hidden tooltip ----------------------------------------------------------

function C.ReadItem(tooltip, slot)
	tooltip:SetInventoryItem("player", slot)
end

function C.ReadTemporaryEnchant(tooltip)
	return tooltip:SetInventoryItem("player", 16)
end

function C.ReadTalent(tooltip, tab, talent)
	tooltip:SetTalent(tab, talent)
end

function C.ReadBuff(tooltip, index)
	local name, icon, count = UnitBuff("player", index)
	if not name then return false end
	tooltip:SetUnitBuff("player", index)
	return true, icon, count, name
end

function C.ReadDebuff(tooltip, index)
	local name = UnitDebuff("player", index)
	if not name then return false end
	tooltip:SetUnitDebuff("player", index)
	return true
end

-- the character ----------------------------------------------------------------------

-- the form you are in, as its number on the bar
function C.ActiveForm()
	local index = GetShapeshiftForm()
	return index and index > 0 and index or nil
end

function C.ReadSpell(tooltip, index)
	if tooltip.SetSpellBookItem then tooltip:SetSpellBookItem(index, BOOKTYPE_SPELL) else tooltip:SetSpell(index, BOOKTYPE_SPELL) end
end

function C.HasOffhandWeapon()
	-- a cat or bear has one weapon: its claws
	local _, class = UnitClass("player")
	if class == "DRUID" and UnitPowerType("player") ~= 0 then return false end
	if C_PaperDollInfo and C_PaperDollInfo.OffhandHasWeapon then
		if C_PaperDollInfo.OffhandHasWeapon() then return true end
	end
	local _, speed = UnitAttackSpeed("player")
	return speed ~= nil and speed > 0
end

function C.ItemSubType(slot)
	local link = GetInventoryItemLink("player", slot)
	if not link then return end
	local _, _, _, _, _, _, subType = GetItemInfo(link)
	return subType
end

-- item level, quality and slot type
C.ITEM_LEVELS = function() return true end
function C.ItemLevel(link)
	local _, _, quality, level, _, _, _, _, equipSlot = GetItemInfo(link)
	return level, quality, equipSlot
end

-- UnitDefense can miss bonuses on this client, the skill list has them
function C.Defense()
	for index = 1, 200 do
		local name, isHeader, _, rank, _, modifier = GetSkillLineInfo(index)
		if not name then break end
		if not isHeader and name == DEFENSE then return rank, modifier end
	end
	return UnitDefense("player")
end

function C.KnowsSpell(name)
	for index = 1, 1000 do
		local spell = GetSpellBookItemName(index, BOOKTYPE_SPELL)
		if not spell then return false end
		if spell == name then return true end
	end
	return false
end

function C.MeleeCrit()
	return GetCritChance() or 0
end

-- the name of the buff an item gives when you use it
function C.ItemBuff(link)
	return GetItemSpell and GetItemSpell(link) or nil
end

-- the spell damage of a school, from the game
function C.SpellDamage(index)
	if not GetSpellBonusDamage then return end
	return GetSpellBonusDamage(index)
end

function C.RangedCrit()
	local crit = GetRangedCritChance()
	if crit and crit > 0 then return crit end
end

-- the window -----------------------------------------------------------------------

local STATS = {
	"Increases your attack power with melee weapons and the amount you block with a shield.",
	"Increases your armor, your chance to dodge and your chance to score a critical hit.",
	"Increases your health.",
	"Increases your mana and your chance to score a critical hit with spells.",
	"Increases how fast you regenerate health and mana.",
}
function C.ShowStatTooltip(index)
	GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
	GameTooltip:SetText(this.tooltip, 1, 1, 1)
	GameTooltip:AddLine(STATS[index], NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, 1)
	GameTooltip:Show()
end

-- the default stats are hidden, the character window needs its events for the rest
function C.StopDefaultStats() end

-- texts this client may not have under the old name
local TEXTS = {
	ARMOR_COLON = "Armor:", DEFENSE_COLON = "Defense:", DAMAGE_COLON = "Damage:", ATTACK_POWER_COLON = "Power:",
	ATTACK_SPEED_COLON = "Attack Speed (seconds):", DAMAGE_PER_SECOND = "Damage per Second", SPEED = "Speed",
	MELEE_ATTACK_POWER = "Melee Attack Power", RANGED_ATTACK_POWER = "Ranged Attack Power",
	MELEE_ATTACK_POWER_TOOLTIP = "Increases damage with melee weapons by %.1f damage per second.",
	RANGED_ATTACK_POWER_TOOLTIP = "Increases damage with ranged weapons by %.1f damage per second.",
	ARMOR_TOOLTIP = "Reduces physical damage taken from level %d attackers by %.1f%%", ATTACK_POWER_MAGIC_NUMBER = 14,
	SPELLS_PER_PAGE = 12, BOOKTYPE_SPELL = "spell",
	SPELL_STAT1_NAME = "Strength", SPELL_STAT2_NAME = "Agility", SPELL_STAT3_NAME = "Stamina", SPELL_STAT4_NAME = "Intellect", SPELL_STAT5_NAME = "Spirit",
}
for name, text in pairs(TEXTS) do
	if _G[name] == nil then rawset(BetterCharacterStats_Classic, name, text) end
end
function C.StatName(index)
	local name = "SPELL_STAT" .. index .. "_NAME"
	return _G[name] or TEXTS[name]
end
