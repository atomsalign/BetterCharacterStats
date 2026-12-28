if BetterCharacterStats_Classic then setfenv(1, BetterCharacterStats_Classic) end   -- 1.14.2, see Classic.lua

-- Every game text the addon understands. To support a new text, add one line.
--
--   { "text with (%d+)", "stat" }            the number counts for that stat
--   { "...", { "stat1", "stat2" } }          it counts for each of them
--   { "(%d+) ... (%d+)", "stat1", "stat2" }  first and second number
--   mult = 2.5       multiply the number first
--   fixed = {...}    the text has no useful number, use these values
--   class = "MAGE"   only for that class
--   unless = "..."   skip the line when it also holds this text
--
-- "/bcs report" lists the texts on your character that no line here matches.

BCS = BCS or {}

local EQUIP = ITEM_SPELL_TRIGGER_ONEQUIP or "Equip:"
local SCHOOLS = { "Arcane", "Fire", "Frost", "Holy", "Nature", "Shadow" }
local MAGE_FIRE = { "mage_fire_spells", "mage_fireblast", "mage_flamestrike", "mage_scorch" }

local P = {}
BCS.Patterns = P

-- "Name of the set (3/8)"
P.SET_NAME = "^(.+) %(%d+/%d+%)$"
-- "Set: ..." is an active bonus, "(3) Set: ..." is one you do not have yet
P.SET_ACTIVE = "^Set: "
P.SET_INACTIVE = "^%(%d+%) Set: "
-- "Use:" and "Chance on hit:" only work for a while, then they show up as a buff
P.USE = "^" .. (ITEM_SPELL_TRIGGER_ONUSE or "Use:")
P.PROC = "^" .. (ITEM_SPELL_TRIGGER_ONPROC or "Chance on hit:")

-- Items and enchants -----------------------------------------------------------
P.GEAR = {
	-- hit
	{ EQUIP .. " Improves your chance to hit by (%d+)%%.", "hit" },
	{ "/Hit %+(%d+)", "hit" },
	{ "^" .. EQUIP .. " Improves your chance to hit with spells and attacks by (%d+)%%", { "hit", "spell_hit" } },
	{ EQUIP .. " Improves your chance to hit with spells by (%d+)%%.", "spell_hit" },
	{ "/Spell Hit %+(%d+)", "spell_hit" },
	{ "Improves your chance to hit and get a critical strike with spells by (%d+)%%", { "spell_hit", "spell_crit" } }, -- Scythe of Elune
	{ "%+(%d+)%% Ranged Hit", "ranged_hit" },

	-- crit. Melee crit comes from the game itself
	{ EQUIP .. " Improves your chance to get a critical strike by (%d+)%%.", "ranged_crit" },
	{ EQUIP .. " Improves your chance to get a critical strike with missile weapons by (%d+)%%.", "ranged_crit" },
	{ "%+(%d+)%% Critical Strike", "ranged_crit" },
	{ "%+(%d+)%% Ranged Crit", "ranged_crit" },
	{ EQUIP .. " Improves your chance to get a critical strike with spells by (%d+)%%.", "spell_crit" },
	{ "(%d+)%% Spell Critical Strike", "spell_crit" },

	-- spell power
	{ EQUIP .. " Increases damage and healing done by magical spells and effects by up to (%d+)%.", "damage_and_healing" },
	{ "Spell Damage %+(%d+)", "damage_and_healing" },
	{ "^%+(%d+) Spell Damage and Healing", "damage_and_healing" },
	{ "^%+(%d+) Damage and Healing Spells", "damage_and_healing" },
	{ "^%+(%d+) Spell Power", "damage_and_healing" },
	{ EQUIP .. " Increases your spell damage by up to (%d+) and your healing by up to (%d+).", "only_damage", "healing" }, -- Atiesh
	{ "Increases damage done by magical spells and effects by up to (%d+)", "only_damage" },
	-- the six schools are added below

	-- healing
	{ EQUIP .. " Increases healing done by spells and effects by up to (%d+).", "healing" },
	{ "Healing Spells %+(%d+)", "healing" },
	{ "^%+(%d+) Healing Spells", "healing" },
	{ "Healing %+(%d+)", "healing" },

	-- mana
	{ "^Mana Regen %+(%d+)", "mp5" },
	{ EQUIP .. " Restores (%d+) mana per 5 sec.", "mp5", unless = "to all party members" },
	{ "^Healing %+%d+ and (%d+) mana per 5 sec.", "mp5" },
	{ "^%+(%d+) mana every 5 sec.", "mp5" },
	{ "^" .. EQUIP .. " Allows (%d+)%% of your Mana regeneration to continue while casting.", "casting" },

	-- haste: "haste" is for attacks and spells
	{ "^" .. EQUIP .. " Increases your attack and casting speed by (%d+)%%", "haste" },
	{ "^%+(%d+)%% Haste", "haste" },
	{ "^Haste %+(%d+)%%", "haste" },
	{ "Attack Speed %+(%d+)%%", "haste", unless = "Ranged" },   -- gloves, Libram, Iron Counterweight. Also speeds up spells
	{ "%+(%d+)%% Attack Speed", "haste", unless = "Ranged" },
	{ "^" .. EQUIP .. " Increases your casting speed by (%d+)%%", "spell_haste" },
	{ "^" .. EQUIP .. " Increases your attack speed by (%d+)%%", "attack_haste" },

	-- penetration
	{ "^" .. EQUIP .. " Your attacks ignore (%d+) of the target's armor", "armor_pen" },
	{ "^" .. EQUIP .. " Decreases the magical resistances of your spell targets by (%d+)", "spell_pen" },
	{ "^%+(%d+) Spell Penetration", "spell_pen" },

	-- block value
	{ "(%d+) Block", "block" },
	{ EQUIP .. " Increases the block value of your shield by (%d+)", "block" },
	{ "Block Value %+(%d+)", "block" },
}

-- Set bonuses, counted once per set ----------------------------------------------
P.SETS = {
	{ "Improves your chance to hit by (%d+)%%.", "hit" },
	{ "Improves your chance to hit with spells by (%d+)%%.", "spell_hit" },
	{ "Improves your chance to get a critical strike by (%d+)%%.", "ranged_crit" },
	{ "Improves your chance to get a critical strike with spells by (%d+)%%.", "spell_crit" },
	{ "Increases damage and healing done by magical spells and effects by up to (%d+)%.", "damage_and_healing" },
	{ "Increases healing done by spells and effects by up to (%d+)%.", "healing" },
	{ "Allows (%d+)%% of your Mana regeneration to continue while casting.", "casting" },
	{ "Restores (%d+) mana per 5 sec.", "mp5" },
	{ "Increases your attack and casting speed by (%d+)%%", "haste" },
	{ "Your attacks ignore (%d+) of the target's armor", "armor_pen" },
	{ "Decreases the magical resistances of your spell targets by (%d+)", "spell_pen" },
	{ "Increases the block value of your shield by (%d+)", "block" },
	{ "Improves your chance to get a critical strike with Holy spells by (%d+)%%.", "priest_holy_spells", class = "PRIEST" },
	{ "Increases your chance of a critical hit with Prayer of Healing by (%d+)%%.", "priest_prayer", class = "PRIEST" },
}

-- Oils on the main hand weapon -------------------------------------------------
P.OILS = {
	{ "^Brilliant Wizard Oil", fixed = { damage_and_healing = 36, spell_crit = 1 } },
	{ "^Lesser Wizard Oil", fixed = { damage_and_healing = 16 } },
	{ "^Minor Wizard Oil", fixed = { damage_and_healing = 8 } },
	{ "^Wizard Oil", fixed = { damage_and_healing = 24 } },
	{ "^Brilliant Mana Oil", fixed = { healing = 25, mp5 = 12 } },
	{ "^Lesser Mana Oil", fixed = { mp5 = 8 } },
	{ "^Minor Mana Oil", fixed = { mp5 = 4 } },
}

-- Talents ------------------------------------------------------------------------
P.TALENTS = {
	-- hit
	{ "Increases your chance to hit with melee weapons by (%d+)%%.", { "hit", "melee_only_hit" } },            -- Precision (rogue), older text
	{ "Increases your chance to hit with melee and ranged attacks by (%d+)%%", "hit" },                         -- Precision (rogue)
	{ "Increases hit chance by (%d+)%%, and by an additional (%d+)%% while dual wielding", "hit", "dual_hit" }, -- Surefooted
	{ "increases chance to hit with melee attacks and spells by (%d+)%%.", { "hit", "spell_hit" } },            -- Natural Weapons
	{ "Increases your chance to hit with melee attacks and spells by (%d+)%%.", { "hit", "spell_hit" } },       -- Precision (paladin)
	{ "Increases your chance to hit with spells and melee attacks by (%d+)%%", { "hit", "spell_hit" } },        -- Elemental Devastation
	{ "your chance to hit with your offhand weapon by (%d+)%%", "offhand_hit" },                                -- Dual Wield Specialization
	{ "chance to hit with Wands.- by %d+%% and (%d+)%%", "ranged_hit" },                                        -- Wand Specialization
	{ "opponent can resist your Frost and Fire spells by (%d+)%%.", { "spell_hit_fire", "spell_hit_frost" } },  -- Elemental Precision
	{ "opponent can resist your Arcane spells by (%d+)%%.", "spell_hit_arcane" },                               -- Arcane Focus
	{ "enemies to resist your Holy and Discipline spells by (%d+)%%.", "spell_hit_holy" },                      -- Piercing Light
	{ "target's chance to resist your Shadow spells by (%d+)%%.", "spell_hit_shadow" },                         -- Shadow Focus
	{ "enemies to resist your Affliction spells by (%d+)%%.", "spell_hit_shadow" },                             -- Suppression

	-- crit
	{ "Increases your critical strike chance with ranged weapons by (%d+)%%.", "ranged_crit" },                 -- Lethal Shots
	{ "Increases your critical strike chance with all attacks by (%d+)%%", "ranged_crit" },                     -- Killer Instinct
	{ "^Increases your critical strike chance by (%d+)%%", "ranged_crit", class = "ROGUE" },                    -- Malice
	{ "Increases your spell damage and critical s%a+ chance by (%d+)%%.", "spell_crit" },                       -- Arcane Instability, "srike" in the game

	-- mana
	{ "Allows (%d+)%% of your Mana regeneration to continue while casting.", "casting" },                       -- Meditation, Reflection, Arcane Meditation

	-- haste
	{ "Increases your total [Ii]ntellect by %d+%% and your spell casting speed by (%d+)%%", "spell_haste" },    -- Mental Strength
	{ "Increases the casting speed of your Arcane spells by (%d+)%%", "spell_haste_arcane" },                    -- Accelerated Arcana
	{ "Increases the casting speed of your Affliction spells by (%d+)%%", "spell_haste_shadow" },               -- Rapid Deterioration
	{ "Zeal increases your attack and casting speed by an additional (%d+)%% per stack", "vengeful_strikes" },
	{ "Increases your melee attack speed by (%d+)%%", "attack_haste" },                                         -- Blade Rush
	{ "Increases your Parry chance and attack speed by (%d+)%%", "attack_haste" },                              -- Swift Reflexes

	-- penetration
	{ "attacks to ignore ([%d%.]+) of your target's Armor per level", "master_of_arms" },
	{ "attacks to ignore (%d+) of your target's Armor%.", "armor_pen" },                                        -- Serrated Blades
	{ "Reduces your target's resistance to all your spells by (%d+)", "spell_pen" },                            -- Arcane Subtlety

	-- values used in the calculations
	{ "Increases spell damage and healing by up to (%d+)%% of your total Spirit.", "spiritual_guidance" },
	{ "Increases the effects of your Inner Fire spell by (%d+)%%.", "improved_inner_fire" },
	{ "Increases healing done by spells and effects by up to (%d+)%% of your Armor from items", "ironclad" },
	{ "Increases your armor value from items by (%d+)%%", "toughness" },
	{ "increases block amount by (%d+)%%", "enhancing_totems" },
	{ "amount of damage absorbed by your shield by (%d+)%%", "block_mod" },                                     -- Shield Specialization
	{ "increases the amount blocked by (%d+)%%", "block_mod" },

	-- crit of single spells
	{ "critical effect chance of your Holy Light and Flash of Light by (%d+)%%.", { "paladin_holy_light", "paladin_flash" }, class = "PALADIN" },
	{ "chance to get a critical strike with Holy Shock by (%d+)%%.", "paladin_shock", class = "PALADIN" },
	{ "critical strike chance of your Moonfire spell by (%d+)%%.", "druid_moonfire", class = "DRUID" },
	{ "critical effect chance of your Regrowth spell by (%d+)%%.", "druid_regrowth", class = "DRUID" },
	{ "critical strike chance of your Destruction spells by (%d+)%%.", { "warlock_destruction_spells", "warlock_searing_pain" }, class = "WARLOCK" },
	{ "critical strike chance of your Searing Pain spell by (%d+)%%.", "warlock_searing_pain", class = "WARLOCK" },
	{ "critical strike chance of your Arcane Explosion and Arcane Missiles spells by an additional (%d+)%%.", "mage_arcane_spells", class = "MAGE" },
	{ "critical strike chance of your Arcane spells by an additional (%d+)%%", "mage_arcane_spells", class = "MAGE" },
	{ "critical strike chance of your Fire Blast and Scorch spells by (%d+)%%.", { "mage_fireblast", "mage_scorch" }, class = "MAGE" },
	{ "critical strike chance of your Flamestrike spell by (%d+)%%.", "mage_flamestrike", class = "MAGE" },
	{ "critical strike chance of your Fire spells by (%d+)%%.", MAGE_FIRE, class = "MAGE" },
	{ "critical strike chance of all your spells against frozen targets by (%d+)%%.", "mage_shatter", class = "MAGE" },
	{ "critical effect chance of your Holy and Discipline spells by (%d+)%%.", { "priest_holy_spells", "priest_discipline_spells" }, class = "PRIEST" },
	{ "spell damage and the critical strike chance of your offensive spells by (%d+)%%", "priest_offensive_spells", class = "PRIEST" },
	{ "critical strike chance of your Lightning Bolt and Chain Lightning spells by an additional (%d+)%%.", { "shaman_lightning_bolt", "shaman_chain_lightning" }, class = "SHAMAN" },
	{ "critical effect chance of your healing and lightning spells by (%d+)%%.",
		{ "shaman_lightning_bolt", "shaman_chain_lightning", "shaman_lightning_shield", "shaman_healing_spells" }, class = "SHAMAN" },
	{ "critical strike chance of your instant cast spells by (%d+)%%", "shaman_instant_spells", class = "SHAMAN" },
}

-- Buffs --------------------------------------------------------------------------
P.BUFFS = {
	-- hit
	{ "Chance to hit increased by (%d+)%%.", "hit" },
	{ "Improves your chance to hit by (%d+)%%.", "hit" },
	{ "Increases attack power by %d+ and chance to hit by (%d+)%%.", "hit" },
	{ "Spell hit chance increased by (%d+)%%.", "spell_hit" },
	{ "Increases your chance to hit with spells by (%d+)%%", "spell_hit" },

	-- crit
	{ "Increases critical chance of spells by 10%%, melee and ranged by 5%% and grants 140 attack power", fixed = { ranged_crit = 5, spell_crit = 10 } },
	{ "Agility increased by 25, Critical hit chance increases by (%d+)%%.", "ranged_crit" },
	{ "Increases chance for a melee, ranged, or spell critical by (%d+)%% and all attributes by %d+.", { "ranged_crit", "spell_crit" } },
	{ "Critical strike chance increased by (%d+)%%.", "ranged_crit" },
	{ "Increases ranged and melee critical chance by (%d+)%%.", "ranged_crit" },
	{ "Chance for a critical hit with a spell increased by (%d+)%%.", "spell_crit" },
	{ "Inner Focus", fixed = { spell_crit = 25 } },
	{ "Increases spell critical chance by (%d+)%%.", "spell_crit" },
	{ "Chance to get a critical strike with spells is increased by (%d+)%%", "spell_crit" },
	{ "While active, target's critical hit chance with spells and attacks increases by 10%%.", fixed = { spell_crit = 10 } },
	{ "Critical strike chance with spells and melee attacks increased by (%d+)%%.", "spell_crit" },
	{ "Increases critical strike chance of Fire spells by (%d+)%%", "warlock_fire_spells", class = "WARLOCK" },
	{ "Increases critical strike chance from Fire damage spells by (%d+)%%.", MAGE_FIRE, class = "MAGE" },
	{ "Elemental Mastery", fixed = { shaman_lightning_bolt = 100, shaman_chain_lightning = 100, shaman_firefrost_spells = 100 }, class = "SHAMAN" },

	-- spell power
	{ "Magical damage dealt is increased by up to (%d+).", "only_damage" },
	{ "Magical damage and healing dealt is increased by (%d+)", "damage_and_healing" }, -- Talisman of Ephemeral Power
	{ "Spell effects increased by (%d+)%.", "only_damage" }, -- Wrath of Cenarius
	{ "Spell effects increased by up to (%d+)%.", "only_damage" },
	{ "Magical damage dealt by spells and abilities is increased by up to (%d+)", "only_damage" },
	{ "Spell damage is increased by up to (%d+)", "only_damage" },
	{ "Spell damage increased by up to (%d+)", "only_damage" },
	{ "Spell Damage increased by (%d+)", "only_damage" },
	{ "Increased damage done by magical spells and effects by (%d+).", "inner_fire" },
	{ "Increases damage and healing done by magical spells and effects by up to (%d+)%.", "damage_and_healing" },
	{ "Your damage and healing done by magical spells and effects is increased by up to (%d+)", "damage_and_healing" },
	{ "Spell damage and healing increased by up to (%d+)", "damage_and_healing" },

	-- healing
	{ "Healing done by magical spells is increased by up to (%d+).", "healing" },
	{ "Increases healing done by magical spells by up to (%d+) for 3600 sec.", "healing" },
	{ "Healing increased by up to (%d+).", "healing" },
	{ "Healing spells increased by up to (%d+).", "healing" },
	{ "Increases healing done by magical spells and effects by up to (%d+).", "healing" },
	{ "Healing done is increased by up to (%d+)", "healing" },
	{ "Healing Bonus increased by (%d+)", "healing" },

	-- mana
	{ "Increases hitpoints by 300. 15%% haste to melee attacks. (%d+) mana regen every 5 seconds.", "mp5" },
	{ "Increases hitpoints by 300. (%d+)%% haste to melee attacks", "attack_haste" },
	{ "Restores (%d+) mana per 5 sec%.", "mp5" },
	{ "Restores (%d+) mana per 5 seconds.", "mp5" },
	{ "Regenerate (%d+) mana per 5 sec.", "mp5" },
	{ "Restores (%d+) mana every 1 sec.", "mp5", mult = 5 },
	{ "Regenerating (%d+) Mana every 5 seconds.", "mp5", mult = 2.5 },
	{ "Mana Regeneration increased by (%d+) every 5 seconds.", "mp5", mult = 2.5 },
	{ "(%d+)%% of your Mana regeneration continuing while casting.", "casting" },
	{ "(%d+)%% of your mana regeneration to continue while casting.", "casting" },
	{ "Allows (%d+)%% of mana regeneration while casting.", "casting" },
	{ "continue (%d+)%% of their Mana regeneration", "casting" },
	{ "Mana regeneration increased by (%d+)%%.  (%d+)%% Mana regeneration may continue while casting.", "spirit_regen", "casting" }, -- Innervate

	-- haste
	{ "^Increases attack speed by (%d+)%% and spell casting speed by (%d+)%%", "attack_haste", "spell_haste" },
	{ "^Increases attack speed by (%d+)%%%.?$", "attack_haste" },
	{ "^Attack speed increased by (%d+)%%", "attack_haste" },
	{ "^Melee attack speed increased by (%d+)%%", "attack_haste" },
	{ "^Increases attack and spell casting speed by (%d+)%%", "haste" },
	{ "^Increases casting and attack speed by (%d+)%%", "haste" },
	{ "^Increases attack and casting speed by (%d+)%%", "haste" },
	{ "^Increases your attack and casting speed by (%d+)%%", "haste" },
	{ "^Attack and casting speed increased by (%d+)%%", "zeal_haste" },
	{ "increases casting speed by (%d+)%%", "spell_haste" },
	{ "^Casting speed increased by (%d+)%%", "spell_haste" },

	-- other
	{ "^Ignore (%d+) of enemies' armor", "armor_pen" },
	{ "^Current target's armor is reduced by (%d+)", "armor_pen" },
	{ "Block value increased by (%d+)", "block" }, -- Glyph of Deflection
	{ "Block Value increased by (%d+)", "block" },
}

-- Haste buffs have many wordings. These fill in what the lines above did not
-- find. The text is in small letters here. The first match for a stat counts.
P.ANY_HASTE = {
	{ "attack and casting speed[^%d]-by (%d+)%%", "haste" },
	{ "attack and spell casting speed[^%d]-by (%d+)%%", "haste" },
	{ "casting and attack speed[^%d]-by (%d+)%%", "haste" },
	{ "(%d+)%% [%a ]-attack and casting speed", "haste" },
	{ "casting speed[^%d]-by (%d+)%%", "spell_haste" },
	{ "(%d+)%% [%a ]-casting speed", "spell_haste" },
	{ "spell haste[^%d]-by (%d+)%%", "spell_haste" },
	{ "(%d+)%% [%a ]-spell haste", "spell_haste" },
	{ "attack speed[^%d]-by (%d+)%%", "attack_haste" },
	{ "(%d+)%% [%a ]-attack speed", "attack_haste" },
}
-- not for buffs that slow, that only might do something, or for ranged weapons
P.NO_HASTE = { "reduce", "decrease", "slow", "chance", "ranged" }

-- The same for spell power, healing and spell crit: trinkets and procs have many
-- wordings. Only used when no line above found something in the text.
P.ANY_POWER = {
	{ "spell damage by up to (%d+) and your healing by up to (%d+)", "only_damage", "healing" },
	{ "spell damage by up to (%d+) and healing by up to (%d+)", "only_damage", "healing" },
	{ "damage and healing[^%d]-by u?p? ?t?o? ?(%d+)", "damage_and_healing" },
	{ "healing and damage[^%d]-by u?p? ?t?o? ?(%d+)", "damage_and_healing" },
	{ "spell power[^%d]-by u?p? ?t?o? ?(%d+)", "damage_and_healing" },
	{ "%+?(%d+) spell power", "damage_and_healing" },
	{ "magical? damage[^%d]-by u?p? ?t?o? ?(%d+)", "only_damage" },
	{ "spell damage[^%d]-by u?p? ?t?o? ?(%d+)", "only_damage" },
	{ "damage[^%d]-magical spells[^%d]-by u?p? ?t?o? ?(%d+)", "only_damage" },
	{ "damage[^%d]- of your spells[^%d]-by u?p? ?t?o? ?(%d+)", "only_damage" },
	{ "damage[^%d]- by your spells[^%d]-by u?p? ?t?o? ?(%d+)", "only_damage" },
	{ "healing[^%d]-by u?p? ?t?o? ?(%d+)", "healing" },
}
-- only for the tooltips, the game counts these itself
P.ANY_ATTACK_POWER = {
	{ "ranged attack power[^%d]-by (%d+)", "ranged_attack_power" },
	{ "melee attack power[^%d]-by (%d+)", "attack_power" },
	{ "attack power[^%d]-by (%d+)", "attack_power", both = true },
}
-- not your own base stats
P.NO_STAT = { "demon", "pet", "target", "totem", "regeneration", "based", "damage", "healing", "effectiveness", "aura", "spell",
	"your target", "enem", "expose", "shield", "bonus of" }
P.ANY_SPELL_CRIT = {
	{ "critical[^%d]-spells[^%d]-by (%d+)%%", "spell_crit" },
	{ "spell critical[^%d]-by (%d+)%%", "spell_crit" },
	{ "critical[^%d]-of all spells[^%d]-by (%d+)%%", "spell_crit" },
	{ "critical[^%d]-with a spell[^%d]-by (%d+)%%", "spell_crit" },
}
-- not for damage you take, for what only happens now and then, or for one kind of spell
P.NO_POWER = { "reduce", "decrease", "taken", "absorb", "attacker", "next", "each time", "every time", "when you", "chance to",
	"critical damage", "damage bonus", "versus", "against", "undead" }
P.NO_SPELL_CRIT = { "against", "frozen", "lightning", "reduce", "decrease", "next", "damage bonus", "damage of", "taken", "holy", "fire", "frost", "arcane", "nature", "shadow", "destruction" }

-- buffs with charges that each give this much. Their text shows one charge
P.PER_CHARGE = {
	["Unstable Power"] = 17,   -- Zandalarian Hero Charm
	["Ascendance"] = 40,       -- Talisman of Ascendance
}

-- buffs by name, for when their text says nothing useful
P.NAMED_BUFFS = {
	["Cosmic Residue"] = { spell_haste = 5 },
	["Spell Blasting"] = { only_damage = 132 }, -- Wrath of Cenarius
}

P.DEBUFFS = {
	{ "Chance to hit reduced by (%d+)%%.", "hit_debuff" },
	{ "Chance to hit decreased by (%d+)%% and %d+ Nature damage every %d+ sec.", "hit_debuff" },
	{ "Lowered chance to hit.", fixed = { hit_debuff = 25 } },
	{ "Spell critical%-hit chance reduced by (%d+)%%.", "spell_crit", mult = -1 },
}

for _, school in ipairs(SCHOOLS) do
	local stat = string.lower(school)
	table.insert(P.GEAR, { EQUIP .. " Increases damage done by " .. school .. " spells and effects by up to (%d+).", stat })
	table.insert(P.GEAR, { "^%+(%d+) " .. school .. " Spell Damage", stat })
	table.insert(P.GEAR, { school .. " Damage %+(%d+)", stat })
	table.insert(P.SETS, { "Increases damage done by " .. school .. " spells and effects by up to (%d+)", stat })
	table.insert(P.BUFFS, { school .. " damage dealt by spells and abilities is increased by up to (%d+)", stat })
end

-- Other texts the calculations look for
P.TREE_FORM = "Tree of Life Form"
P.TREE_AURA = "Tree of Life Aura"
P.SHADOWFORM = "^Shadowform$"
P.IMPROVED_SHADOWFORM = "Improved Shadowform"
P.STONESKIN = "^Stoneskin$"
P.MELEE_CRIT = "([%d.]+)%% chance to crit"

-- drop the lines for other classes once, instead of checking on every read
local _, playerClass = UnitClass("player")
for _, name in ipairs({ "GEAR", "SETS", "OILS", "TALENTS", "BUFFS", "DEBUFFS" }) do
	local mine = {}
	for _, rule in ipairs(P[name]) do
		if not rule.class or rule.class == playerClass then table.insert(mine, rule) end
	end
	P[name] = mine
end
