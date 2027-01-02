-- The game functions that differ between the clients, 1.12.1 version.
-- compat_classic.lua has the same functions for 1.14.2.

BCS = BCS or {}
local C = {}
BCS.Client = C

C.MAX_BUFFS = 32
C.MAX_DEBUFFS = 16

-- fill the hidden tooltip ----------------------------------------------------------

function C.ReadItem(tooltip, slot, link)
	local _, _, item = string.find(link, "(item:%d+:%d+:%d+:%d+)")
	if not item then return end
	tooltip:SetHyperlink(item)
	return true
end

function C.ReadTemporaryEnchant(tooltip)
	return tooltip:SetInventoryItem("player", 16)
end

function C.ReadTalent(tooltip, tab, talent)
	tooltip:SetTalent(tab, talent)
end

-- index starts at 1. Returns false when there is no such buff
function C.ReadBuff(tooltip, index)
	local buff = GetPlayerBuff(index - 1, "HELPFUL")
	if not buff or buff < 0 then return false end
	tooltip:SetPlayerBuff(buff)
	return true, GetPlayerBuffTexture(buff), GetPlayerBuffApplications(buff)
end

function C.ReadDebuff(tooltip, index)
	local buff = GetPlayerBuff(index - 1, "HARMFUL")
	if not buff or buff < 0 then return false end
	tooltip:SetPlayerBuff(buff)
	return true
end

-- the character ----------------------------------------------------------------------

-- the form you are in, as its number on the bar
function C.ActiveForm()
	for index = 1, GetNumShapeshiftForms() do
		local _, _, active = GetShapeshiftFormInfo(index)
		if active then return index end
	end
end

function C.ReadSpell(tooltip, index) tooltip:SetSpell(index, BOOKTYPE_SPELL) end

function C.HasOffhandWeapon()
	-- a cat or bear has one weapon: its claws
	local _, class = UnitClass("player")
	if class == "DRUID" and UnitPowerType("player") ~= 0 then return false end
	return OffhandHasWeapon() and true or false
end

function C.ItemSubType(slot)
	local _, _, id = string.find(GetInventoryItemLink("player", slot) or "", "item:(%d+)")
	if not id then return end
	local _, _, _, _, _, subType = GetItemInfo(id)
	return subType
end

-- item level, quality and slot type. The game does not tell the item level, ClassicAPI
-- and Nampower do. Returns nothing without one of them
local function HasItemInfo() return C_Item ~= nil and C_Item.GetItemInfo ~= nil end
C.ITEM_LEVELS = function() return HasItemInfo() or GetItemLevel ~= nil end
function C.ItemLevel(link)
	local _, _, id = string.find(link, "item:(%d+)")
	id = tonumber(id)
	if not id then return end
	if HasItemInfo() then
		local _, _, quality, level, _, _, _, _, equipSlot = C_Item.GetItemInfo(id)
		return level, quality, equipSlot
	end
	if not GetItemLevel then return end
	local found, level = pcall(GetItemLevel, id)
	local _, _, quality, _, _, _, _, equipSlot = GetItemInfo(id)
	return found and level or nil, quality, equipSlot
end

function C.Defense()
	return UnitDefense("player")
end

function C.KnowsSpell(name)
	local index = 1
	while true do
		local spell = GetSpellName(index, BOOKTYPE_SPELL)
		if not spell then return false end
		if spell == name then return true end
		index = index + 1
	end
end

-- Only the tooltip of the Attack spell shows melee crit. Search it once, then
-- remember where it is.
local attackIndex, attackName
function C.MeleeCrit(GetLines)
	if GetCritChance then return GetCritChance() or 0 end   -- ClassicAPI knows it right away
	local function Read(index)
		for _, text in ipairs(GetLines("SetSpell", index, BOOKTYPE_SPELL)) do
			local _, _, value = string.find(text, BCS.Patterns.MELEE_CRIT)
			if value then return tonumber(value) end
		end
	end
	if attackIndex and GetSpellName(attackIndex, BOOKTYPE_SPELL) == attackName then
		local crit = Read(attackIndex)
		if crit then return crit end
	end
	attackIndex = nil
	local index = 1
	while true do
		local name = GetSpellName(index, BOOKTYPE_SPELL)
		if not name then return 0 end
		local crit = Read(index)
		if crit then
			attackIndex, attackName = index, name
			return crit
		end
		index = index + 1
	end
end

-- The name of the buff an item gives when you use it. 1.12.1 does not know, ClassicAPI does
function C.ItemBuff(link)
	if not (C_Item and C_Item.GetItemSpell) then return end
	local _, _, id = string.find(link, "item:(%d+)")
	if id then return (C_Item.GetItemSpell(tonumber(id))) end
end

-- 1.12.1 can not tell, the addon calculates it. ClassicAPI reads it from the game
function C.RangedCrit()
	local crit = GetRangedCritChance and GetRangedCritChance()
	if crit and crit > 0 then return crit end
end

-- the window -----------------------------------------------------------------------

function C.StatName(index)
	return getglobal("SPELL_STAT" .. (index - 1) .. "_NAME")
end

local STATS = { "STRENGTH", "AGILITY", "STAMINA", "INTELLECT", "SPIRIT" }
function C.ShowStatTooltip(index)
	PaperDollStatTooltip("player", STATS[index])
end

function C.StopDefaultStats()
	for _, name in ipairs({ "UNIT_DAMAGE", "PLAYER_DAMAGE_DONE_MODS", "UNIT_ATTACK_SPEED", "UNIT_RANGEDDAMAGE",
		"UNIT_ATTACK", "UNIT_STATS", "UNIT_ATTACK_POWER", "UNIT_RANGED_ATTACK_POWER" }) do
		PaperDollFrame:UnregisterEvent(name)
	end
end
