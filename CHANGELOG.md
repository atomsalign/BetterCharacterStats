# Changelog

## 1.21.0 (2027-01-02)

With ClassicAPI on 1.12.1:

- Gear score, also without Nampower.
- Melee and ranged crit come from the game. The addon no longer searches your spellbook for the Attack spell.
- Buffs of trinkets count when only the "Use:" text of the trinket says what they give, as on 1.14.2.

## 1.20.0 (2026-12-29)

- The tooltips of the base stats show what they give you: attack power, crit, dodge, armor, health,
  mana, spell crit and mana per 5 seconds.
- Below that they show where the stat comes from: your character, gear, talents, racials and buffs.
  The list adds up to the total. Armor has this too.
- Druids see the bonuses of their current form, such as Heart of the Wild.
- A cat or bear never counts as holding two weapons.
- Percentages show one decimal everywhere: 36.2% instead of 36.20%.

## 1.19.0 (2026-12-29)

- A BCS button above the right side opens and closes the panel with all stats, the same as `/bcs all`.
- Long values on the right side get a narrower font, so they fit.

## 1.18.0 (2026-12-28)

- Gear score in the tooltip of Armor, and with `/bcs score`. On 1.12.1 this needs Nampower.

## 1.17.1 (2026-12-28)

- "Miss %" with two weapons was the chance for normal attacks only, without saying so. It is now
  called "White Miss", and the tooltips show special and normal attacks apart.

## 1.17.0 (2026-12-28)

First version of this fork, based on the version of pepopo978.

### Added

- 1.14.2 client support in the same folder.
- Six stats for each role on the right side: tank, bear and cat, melee, ranged, caster and healer.
  Your talents decide the role, or `/bcs role`.
- Tooltips list everything that gives a stat. Buffs come first and in green.
- Boss numbers in the tooltips: needed hit and defense, crit cap, avoidance and the chance to be
  critically hit.
- `/bcs all`: a panel with all stats, with groups you can close.
- `/bcs report`: every text on your character, and which ones the addon did not use.
- `BCS:CurrentHaste()` for WeakAuras and other addons.
- Buffs of trinkets and procs in many more wordings, such as Talisman of Ephemeral Power, Wrath of
  Cenarius, Cosmic Residue and Zandalarian Hero Charm.
- Talents that were missing, such as Arcane Impact, Mental Strength, Malice, Serrated Blades and
  Dual Wield Specialization.

### Changed

- The two lists above the stats are gone. The window looks like the original one.
- Haste effects multiply.
- Spell hit, crit and haste show your best school between brackets.

### Fixed

- Armor and total avoidance in "Defenses vs Boss" use the level of the boss.
- Glancing blow damage stops at 95%.
- The hit of Surefooted counts right away.
- Set bonuses for the damage of one school count, and two mana bonuses of one set both count.
- More than seven debuffs are read, and the newest buff counts for Zeal.
- "Crit Cap" has its explanation.

### Faster

- Gear is read once per change instead of twice.
- Melee crit reads one spell instead of the whole spellbook.
- Nothing is read while the character window is closed.
