# BetterCharacterStats

BetterCharacterStats shows the stats that matter for your role, in the character window you already know. Hover over a stat to see where every point comes from. One folder runs on the 1.12.1 and the 1.14.2 client.

![The character window of a mage and a druid](images/sheet.png)

*The pictures on this page are drawn from the addon with sample characters. In the game it uses the original artwork.*

## Changes in this fork

### Six stats for every role

The left side stays as it was. The right side shows what your role needs.

![The six roles](images/roles.png)

- The addon finds your role by your talents. Change your talents and the stats change with you.
- Do you tank with other talents? Type `/bcs role tank`. It remembers this per character.

### See your trinkets work

![Spell power before and while a trinket is active](images/buffs.png)

- A stat turns green while a trinket or proc raises it.
- Active buffs come first in the list, then your gear from high to low.
- Trinkets with charges, such as Zandalarian Hero Charm, count every charge.

### What your base stats do

![Strength as a cat and Stamina as a bear](images/stats.png)

- Hover over a base stat to see what it gives you: attack power, crit, dodge, health, mana or mana per 5 seconds.
- Below that you see where it comes from: your character, your gear, your talents and your buffs. The list adds up to the number at the top.
- Armor works the same way. A bear sees how much armor Dire Bear Form gives.
- Druids see what counts in their current form. Agility only gives attack power as a cat, for example.

### All stats with one click

![The panel with all stats](images/panel.png)

- Click the BCS button above your stats, or type `/bcs all`. Click again to close the panel.
- Click a title to open or close a group.
- It stays the way you left it.

### Gear score

![Gear score in the tooltip of Armor](images/score.png)

- Some groups ask for it. Hover over Armor, or type `/bcs score`.
- It is the same weighted score as in BetterCharacterPanel, so your numbers match. Rare and uncommon items count for less than epic ones.
- On 1.12.1 it needs [ClassicAPI](https://github.com/brues-code/ClassicAPI) or [Nampower](https://github.com/brues-code/nampower). Without one of them, the line is not there.

### Everything else

- **Against a boss:** hit, crit, dodge and defense also show what you need or what is left against a level 63 boss.
- **Schools:** spell hit, crit and haste show all spells first, and your best school between brackets.
- **Haste:** every bonus multiplies, like in the game.
- **More talents and buffs:** Arcane Impact, Mental Strength, Malice, Serrated Blades, Dual Wield Specialization and many more.
- **Less work for your game:** gear is read once per change, and nothing is read while the window is closed.
- **1.14.2:** the same stats, without extra mods.

See the [changelog](CHANGELOG.md) for the full list.

## What it does

| Role | The six stats |
|---|---|
| Tank | Defense, dodge, parry, block, avoidance, hit |
| Bear and cat | Attack power, hit, crit, haste, dodge, defense |
| Melee | Attack power, damage, hit, crit, haste, weapon skill |
| Ranged | Attack power, damage, hit, crit, attack speed, mana regeneration |
| Caster | Spell power, best school, hit, crit, haste, mana regeneration |
| Healer | Healing, spell power, crit, haste, mana regeneration, regeneration while casting |

## Works with

Nothing is required. On 1.12.1, [ClassicAPI](https://github.com/brues-code/ClassicAPI) adds:

- The gear score. Nampower adds it too.
- Melee and ranged crit straight from the game.
- Trinket buffs whose own text does not say what they give. The addon reads the "Use:" text of the trinket instead.

- **WeakAuras on 1.14.2:** [this text](docs/haste-weakaura.txt) shows your haste and spell power on your screen. Copy it and import it in WeakAuras. It is set to Arcane. Change `"arcane"` in the first line of its code to your own school, or to `"all"`.
- **pfUI:** the panel takes over its look.
- **Other addons:** ask for your haste with `BCS:CurrentHaste()`, or put `"attack"`, `"arcane"` or another school between the brackets.

## Commands

| Command | What it does |
|---|---|
| `/bcs` | List all commands |
| `/bcs role` | Show your role |
| `/bcs role <name>` | Pick a role: tank, feral, melee, ranged, caster or healer |
| `/bcs role auto` | Find the role by your talents again |
| `/bcs score` | Your gear score |
| `/bcs all` | Panel with all stats on or off, the same as the BCS button |
| `/bcs report` | A text to copy when a stat is wrong |
| `/bcs rules <name>` | Boss formulas: turtle, classic or auto |

## Good to know

- Is a stat wrong or missing? Open `/bcs report` while the item or buff is active. It lists every text the addon did not use.
- Item texts can load late. The addon reads them again for a few seconds, so a number can still change right after you open the window.
- The addon reads English texts. They are all in `Patterns.lua`. One line adds a new one.
- Spell power shows what counts for all schools. The extra of your best school has its own line.
- Two percentages on one stat make each other stronger. What they give together is divided between them, so the list adds up.
- Crit and dodge from Agility only show at level 60.
- With a percentage active, the points of your gear are read from its texts. An enchant with an unusual text can then count for your character instead.
- Gear score only looks at item level, quality and slot. It does not know if a stat is good for you.
- Talents that lower your chance to be critically hit are not included.

## Tested on both clients

Monza tested on 1.12.1 and Valsha on 1.14.2. Not every class and item was tried, so a stat can still be missing. Type `/console scriptErrors 1` to show errors. Report them on GitHub or Discord with the error text, a screenshot or the text of `/bcs report`.

## Credits

- Moh, Bennylava, Lexie and [Spit](https://github.com/Otari98/BetterCharacterStats) created and built BetterCharacterStats.
- [pepopo978](https://github.com/pepopo978/BetterCharacterStats) maintains the version this fork is based on, with MarcelineVQ, Mats391 and others.
- Valsha tested on 1.14.2, found many missing stats and came up with ideas.
- [ShikawaLePaladin](https://github.com/ShikawaLePaladin/BetterCharacterStats), [thetimel3ss](https://github.com/thetimel3ss/BetterCharacterStats) and Extended Character Stats were the source of some ideas.
- The gear score formula comes from the [BetterCharacterPanel fork](https://github.com/mycoursehqazsedc00-boop/BetterCharacterPanel) by bisman, who took it from S_ItemTip. That one is based on ShaguScore by [Shagu](https://github.com/shagu/ShaguScore).
