if BetterCharacterStats_Classic then setfenv(1, BetterCharacterStats_Classic) end   -- 1.14.2, see Classic.lua

BCS = BCS or {}

BCS["L"] = {

	-- defense
	DEFENSE_TOOLTIP = [[|cffffffffDefense Skill|r]],
	DEFENSE_TOOLTIP_SUB = [[Higher defense makes you harder to hit and makes monsters less likely to land a crushing blow.]],

	PLAYER_DODGE_TOOLTIP = [[|cffffffffDodge|r]],
	PLAYER_DODGE_TOOLTIP_SUB = [[Your chance to dodge enemy melee attacks.
	Players can not dodge attacks from behind.]],

	PLAYER_PARRY_TOOLTIP = [[|cffffffffParry|r]],
	PLAYER_PARRY_TOOLTIP_SUB = [[Your chance to parry enemy melee attacks.
	Players and monsters can not parry attacks from behind.]],

	PLAYER_BLOCK_TOOLTIP = [[|cffffffffBlock|r]],
	PLAYER_BLOCK_TOOLTIP_SUB = [[Your chance to block enemy physical attacks with a shield.
	Players and monsters can not block attacks from behind.]],

	TOTAL_AVOIDANCE_TOOLTIP = [[|cffffffffAvoidance|r]],
	TOTAL_AVOIDANCE_TOOLTIP_SUB = [[Your total chance to avoid enemy physical attacks.]],

	-- melee
	MELEE_HIT_TOOLTIP = [[|cffffffffMelee Hit|r]],
	MELEE_HIT_TOOLTIP_SUB = [[Increases chance to hit with melee attacks.]],
	MELEE_CRIT_TOOLTIP = [[|cffffffffMelee Crit|r]],
	MELEE_CRIT_TOOLTIP_SUB = [[Your chance to land a critical strike with melee attacks.]],
	MELEE_WEAPON_SKILL_TOOLTIP = [[|cffffffffMelee Weapon Skill|r]],
	MELEE_WEAPON_SKILL_TOOLTIP_SUB = [[Higher weapon skill reduces your chance to miss and increases damage of your glancing blows, while using melee weapons.]],

	--boss
	MELEE_MISS_VS_BOSS_TOOLTIP = [[|cffffffffChance To Miss Boss(lvl 63)|r]],
	MELEE_MISS_VS_BOSS_TOOLTIP_SUB = [[Your chance to miss with melee attacks. With two weapons, normal attacks miss 19%% more. Special attacks do not.]],
	MELEE_DODGE_VS_BOSS_TOOLTIP = [[|cffffffffChance Boss(lvl 63) Dodges|r]],
	MELEE_DODGE_VS_BOSS_TOOLTIP_SUB = [[The formula is 5%% dodge chance + (315 - your weapon skill) * 0.1%%.]],
	MELEE_GLANCE_VS_BOSS_TOOLTIP = [[|cffffffffPercent Glancing Damage vs Boss(lvl 63)|r]],
	MELEE_GLANCE_VS_BOSS_TOOLTIP_SUB = [[Against lvl 63 Boss you have a 40%% chance to do a glancing blow that does reduced damage.  The amount of damage reduction is based on your weapon skill but the formula is too complicated to show here.]],
	MELEE_CRIT_CAP_VS_BOSS_TOOLTIP = [[|cffffffffCritical Chance Cap|r]],
	MELEE_CRIT_CAP_VS_BOSS_TOOLTIP_SUB = [[A critical hit can only happen if an attack is not already a miss, dodged, or glancing.  This means your crit cap is (100%% - miss chance%% - dodge chance%% - glance chance%%).  Any crit chance you have over your crit cap is wasted.]],
	MELEE_EFF_CRIT_VS_BOSS_TOOLTIP = [[|cffffffffEffective Critical Chance|r]],
	MELEE_EFF_CRIT_VS_BOSS_TOOLTIP_SUB = [[If you are under your crit cap, this will match your normal crit chance.	If you are over your crit cap, this will be your crit cap.]],

	-- ranged
	RANGED_WEAPON_SKILL_TOOLTIP = [[|cffffffffRanged Weapon Skill|r]],
	RANGED_WEAPON_SKILL_TOOLTIP_SUB = [[Higher weapon skill reduces your chance to miss with a ranged weapon.]],
	RANGED_CRIT_TOOLTIP = [[|cffffffffRanged Crit|r]],
	RANGED_CRIT_TOOLTIP_SUB = [[Your chance to land a critical strike with ranged weapons.]],
	RANGED_HIT_TOOLTIP = [[|cffffffffRanged Hit|r]],
	RANGED_HIT_TOOLTIP_SUB = [[Increases chance to hit with ranged weapons.]],

	-- spells
	SPELL_HIT_TOOLTIP = [[|cffffffffSpell Hit|r]],
	SPELL_HIT_SECONDARY_TOOLTIP = [[|cffffffffSpell Hit (%d%%|cff20ff20+%d%% %s|r|cffffffff)|r]],
	SPELL_HIT_TOOLTIP_SUB = [[Increases chance to land a harmful spell.]],

	SPELL_CRIT_TOOLTIP = [[|cffffffffSpell Crit|r]],
	SPELL_CRIT_TOOLTIP_SUB = [[Your chance to land a critical strike with spells.]],

	SPELL_POWER_TOOLTIP = [[|cffffffffSpell Power %d|r]],
	SPELL_POWER_TOOLTIP_SUB = [[Increases damage done by spells and effects.]],
	SPELL_POWER_SECONDARY_TOOLTIP = [[|cffffffffSpell Power %d (%d|cff20ff20+%d %s|r|cffffffff)|r]],
	SPELL_POWER_SECONDARY_TOOLTIP_SUB = [[Increases damage done by spells and effects.]],

	SPELL_SCHOOL_TOOLTIP = [[|cffffffff%s Spell Power %s|r]],
	SPELL_SCHOOL_SECONDARY_TOOLTIP = [[|cffffffff%s Spell Power %d (%d|cff20ff20+%d|r|cffffffff)|r]],
	SPELL_SCHOOL_TOOLTIP_SUB = [[Increases damage done by %s spells and effects.]],

	SPELL_HEALING_POWER_TOOLTIP = [[|cffffffffHealing Power %d|r]],
	SPELL_HEALING_POWER_SECONDARY_TOOLTIP = [[|cffffffffHealing Power %d (%d|cff20ff20+%d|r|cffffffff)|r]],
	SPELL_HEALING_POWER_TOOLTIP_SUB = [[Increases healing done by spells and effects.]],

	SPELL_MANA_REGEN_TOOLTIP = [[|cffffffffMana Regeneration %d|r]],
	SPELL_MANA_REGEN_TOOLTIP_SUB = [[Mana every 2 seconds when you are not casting.]],

	SPELL_HASTE_TOOLTIP = "Spell Haste",
	SPELL_HASTE_TOOLTIP_SUB = "Reduces cast time of your spells. Every bonus multiplies with the others.",

	-- caps
	PLAYERSTAT_BOSS_CAPS = "Caps vs Boss",
	CAP_SPECIAL = "Special hit:",
	CAP_SPECIAL_TOOLTIP = "Hit for special attacks",
	CAP_SPECIAL_TOOLTIP_SUB = "Your hit / the hit you need to never miss a level 63 boss with special attacks. Weapon skill lowers what you need.",
	CAP_WHITE = "White hit:",
	CAP_WHITE_TOOLTIP = "Hit for normal attacks",
	CAP_WHITE_TOOLTIP_SUB = "Your hit / the hit you need to never miss a level 63 boss with normal attacks. Two weapons need 19% more.",
	CAP_RANGED = "Ranged hit:",
	CAP_RANGED_TOOLTIP = "Hit for ranged attacks",
	CAP_RANGED_TOOLTIP_SUB = "Your ranged hit / the hit you need to never miss a level 63 boss.",
	CAP_SPELL = "Spell hit:",
	CAP_SPELL_TOOLTIP = "Hit for spells",
	CAP_SPELL_TOOLTIP_SUB = "Your spell hit in your best school / the most that helps against a level 63 boss. 1% always misses.",
	CAP_DEFENSE_TOOLTIP = "Defense against critical hits",
	CAP_DEFENSE_TOOLTIP_SUB = "Your defense / the defense you need so a level 63 boss can not critically hit you.",
	CRIT_TAKEN_COLON = "Boss crit:",
	CRIT_TAKEN_TOOLTIP = "Chance to be critically hit",
	CRIT_TAKEN_TOOLTIP_SUB = "The chance that a hit of a level 63 boss is a critical hit, by your defense. Talents that lower it are not included.",

	FROM_SPIRIT = "Spirit",
	FROM_GAME = "Other effects",
	FROM_INTELLECT = "Intellect",
	SCHOOL_TOTAL = "%s spells: %s",
	SCHOOL_STATS = "Hit %s, crit %s, haste %s",
	AFFLICTION = "Affliction",
	DESTRUCTION = "Destruction",
	SPELL_CRIT_SHORT = "Crit:",

	-- roles
	ATTACK_POWER_FULL = "Attack Power:",
	SPELL_POWER_FULL = "Spell Power:",
	WEAPON_SKILL_FULL = "Weapon Skill:",
	SKILL_COLON = "Skill:",
	HIT_COLON = "Hit:",
	AVOIDANCE_COLON = "Avoidance:",
	MANA_REGEN_FULL = "Mana Regen:",
	WHILE_CASTING_COLON = "While Casting:",
	PENETRATION_COLON = "Penetration:",
	PENETRATION_TOOLTIP = "Spell Penetration",
	PENETRATION_TOOLTIP_SUB = "Lowers the resistances of your target.",
	ATTACK_HASTE_TOOLTIP = "Attack Haste",
	ATTACK_HASTE_TOOLTIP_SUB = "Makes you attack faster. Every bonus multiplies with the others.",

	-- the BCS button
	SHOW_ALL = "Show all stats",
	HIDE_ALL = "Hide all stats",

	-- gear score
	GEAR_SCORE = "Gear score",
	UNKNOWN_ITEMS = "Items not counted: %d",

	-- lines in the tooltips
	DAMAGE = "Damage",
	ATTACK_SPEED = "Attack Speed",
	DPS = "Damage per second",
	WEAPON_SKILL = "Weapon skill",
	WHILE_CASTING = "While casting",
	ALL_SPELLS = "All spells",
	NEEDED_BOSS = "Needed for a boss",
	NEEDED_SPECIAL = "Needed for special attacks",
	NEEDED_WHITE = "Needed for normal attacks",
	SPECIAL_MISS = "Special attacks miss a boss",
	WHITE_MISS = "Normal attacks miss a boss",
	ALL_MISS = "Attacks miss a boss",
	AGAINST_BOSS = "Against a boss",
	MOST_THAT_HELPS = "Crit cap for a boss",
	BOSS_DODGES = "A boss dodges",
	GLANCING_DAMAGE = "Damage of glancing blows",
	AVOIDANCE_BOSS = "Avoidance against a boss",
	ARMOR_BOSS = "Damage stopped by armor",
	CRIT_BOSS = "Chance a boss crits you",
	CRIT_TAKEN_NOTE = "Talents that lower it are not included.",
	OTHER_SOURCES = "Others (%d)",
	FROM_MP5 = "Items and buffs",
	MP5 = "That is %d mana per 5 seconds.",
	CASTING_PART = "%d%% of your Spirit regeneration continues while casting.",

	-- panel with all stats

	PLAYERSTAT_BASE_STATS = "Base Stats",
	PLAYERSTAT_DEFENSES = "Defenses",
	PLAYERSTAT_DEFENSES_BOSS = "Defenses vs Boss",
	PLAYERSTAT_MELEE_COMBAT = "Melee",
	PLAYERSTAT_MELEE_BOSS = "Melee vs Boss",
	PLAYERSTAT_RANGED_COMBAT = "Ranged",
	PLAYERSTAT_SPELL_COMBAT = "Spell",
	PLAYERSTAT_SPELL_SCHOOLS = "Schools",
	WEAPON_SKILL_COLON = "Wep Skill:",
	MISS_CHANCE_COLON = "Miss %:",
	WHITE_MISS_COLON = "White Miss:",
	DODGE_CHANCE_COLON = "Dodge %:",
	GLANCE_REDUCTION_COLON = "Glance Dmg:",
	CRIT_CAP_COLON = "Crit Cap:",
	BOSS_CRIT_COLON = "Eff. Crit:",
	MELEE_HIT_RATING_COLON = "Hit Rating:",
	RANGED_HIT_RATING_COLON = "Hit Rating:",
	SPELL_HIT_RATING_COLON = "Hit Rating:",
	MELEE_CRIT_COLON = "Crit Chance:",
	RANGED_CRIT_COLON = "Crit Chance:",
	SPELL_CRIT_COLON = "Crit Chance:",
	MANA_REGEN_COLON = "Regen:",
	HEAL_POWER_COLON = "Healing:",
	HASTE_COLON = "Haste:",
	ARMOR_PEN_COLON = "Target's armor reduction:",
	DODGE_COLON = DODGE .. ":",
	PARRY_COLON = PARRY .. ":",
	BLOCK_COLON = BLOCK .. ":",
	TOTAL_COLON = "Total:",
	SPELL_POWER_COLON = "Power:",
	SPELL_SCHOOL_ARCANE = "Arcane",
	SPELL_SCHOOL_FIRE = "Fire",
	SPELL_SCHOOL_FROST = "Frost",
	SPELL_SCHOOL_HOLY = "Holy",
	SPELL_SCHOOL_NATURE = "Nature",
	SPELL_SCHOOL_SHADOW = "Shadow",

	BLOCK_VALUE = "Block Value: %d",
	IRONCLAD = "Healing power from Ironclad: %d",

	HIT_FIRE = "Fire spells: %.f%%",
	HIT_FROST = "Frost spells: %.f%%",
	HIT_ARCANE = "Arcane spells: %.f%%",
	HIT_AFFLICTION = "Affliction spells: %.f%%",
	HIT_SHADOW = "Shadow spells: %.f%%",
	HIT_HOLY_DISC = "Holy and Discipline spells: %.f%%",
	SPELL_PEN = "Spell penetration: %d",

	CRIT_MOONFIRE = "Moonfire: %.2f%%",
	CRIT_REGROWTH = "Regrowth: %.2f%%",
	CRIT_HOLYLIGHT = "Holy Light: %.2f%%",
	CRIT_FLASHOFLIGHT = "Flash of Light: %.2f%%",
	CRIT_HOLYSHOCK = "Holy Shock: %.2f%%",
	CRIT_SEARING = "Searing Pain: %.2f%%",
	CRIT_HEALING = "Healing spells: %.2f%%",
	CRIT_HOLY = "Holy spells: %.2f%%",
	CRIT_DISC = "Discipline spells: %.2f%%",
	CRIT_SHADOW = "Shadow spells: %.2f%%",
	CRIT_OFFENCE = "Offensive spells: %.2f%%",
	CRIT_PRAYER = "Prayer of Healing: %.2f%%",
	CRIT_ARCANE = "Arcane spells: %.2f%%",
	CRIT_FIRE = "Fire spells: %.2f%%",
	CRIT_FIREBLAST = "Fire Blast: %.2f%%",
	CRIT_SCORCH = "Scorch: %.2f%%",
	CRIT_FLAMESTRIKE = "Flamestrike: %.2f%%",
	CRIT_FROZEN = "Frozen targets: %.2f%%",
	CRIT_LIGHTNINGBOLT = "Lightning Bolt: %.2f%%",
	CRIT_CHAINLIGHTNING = "Chain Lightning: %.2f%%",
	CRIT_LIGHTNINGSHIELD = "Lightning Shield: %.2f%%",
	CRIT_INSTANT = "Instant cast spells: %.2f%%",
	CRIT_FIREFROST = "Fire and Frost spells: %.2f%%",

}
