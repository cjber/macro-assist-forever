Macro Assist Forever puts every macro in one searchable list on WoW Retail and WoW: Forever. The editor checks your macro as you type. It opens wherever the game's macro panel does, and it never runs a macro for you.

![The macro editor offering conditions with their current values while a misspelt command is underlined](https://raw.githubusercontent.com/cjber/macro-assist-forever/main/docs/screenshots/completion.png)

Generated preview: conditions offered as you type with their values right now, and the status bar naming the problem.

The first image is a generated preview of the WoW: Forever UI. The others are captures from the game client.

![The macro list beside the editor, with the What it does panel under the code](https://raw.githubusercontent.com/cjber/macro-assist-forever/main/docs/screenshots/window.png)

The list on the left, the selected macro in the editor and the What it does panel explaining each branch under the code.

![The right-click menu on a macro row, with Move, Hide, Show hidden macros and Reset order](https://raw.githubusercontent.com/cjber/macro-assist-forever/main/docs/screenshots/order-menu.png)

Right-click a macro to move it, hide it, show hidden macros or reset the order.

![The Recipes window listing hunter macros beside a full preview](https://raw.githubusercontent.com/cjber/macro-assist-forever/main/docs/screenshots/recipes-popup.png)

Recipes lists macros for your class beside the whole macro, greying one you have not learned yet.

![The icon picker in place of the code, the macro's own icons first](https://raw.githubusercontent.com/cjber/macro-assist-forever/main/docs/screenshots/picker.png)

The icon picker opens in place of the code: the macro's own icons, then your spellbook, then every icon.

![The History window listing earlier versions and deleted macros](https://raw.githubusercontent.com/cjber/macro-assist-forever/main/docs/screenshots/history.png)

History lists each earlier version of the macro and keeps deleted macros restorable.

## Features

- **Every macro in one list.** General and character tabs sit on the window's right edge. Each row shows the icon, the name and what the macro mainly does. Search by name or by that summary. Right-click a row to move it up or down or hide it; your order and hidden macros are kept per tab.
- **An editor made for macros.** JetBrains Mono (your chat font on Chinese and Korean clients), line numbers, the current line highlighted, and colour for commands, conditions, units and spells. A **What it does** panel under the code explains each condition, such as holding Shift or using a given mouse button, in plain words.
- **Completions as you type.** Type `/` for a command, `[` for a condition, `@` for a unit, or start a spell name. Each suggestion shows its value right now. In a party or raid, the list also offers the other members' names.
- **Problems with a fix.** A wavy underline marks text the game cannot run. Put the text cursor on it to read why, and press Tab to apply the fix. The status bar says what the macro would do now and counts your characters out of 255.
- **Recipes for your class.** Type plain words such as `pet` or `heal mouseover`, or press Recipes, for ready-made macros checked against your spellbook. A recipe whose spell you have not learned is greyed with its level.
- **Icon picker, Import and Shorten.** Pick an icon from the macro's own spells, your spellbook or every icon in the game. Import checks a pasted macro before creating it. Shorten offers a rewrite that keeps an over-long macro working within 255 characters.
- **History and other characters.** Every save, rename and delete keeps the previous version, the newest 20 per macro, and Restore puts one back, deleted macros included. Characters copies a macro from another of your characters, showing what differs first.
- **A window you can move and resize.** Drag the title bar to move it and the corner grip to make it bigger. It opens where you left it, and it stays open in combat with every change switched off until combat ends.

The game does not let addons change macros in combat, so every button that writes is off until combat ends, and a macro holds at most 255 characters.

## Usage

Install with the CurseForge app or extract the same zip into `_retail_/Interface/AddOns/` for WoW Retail or `_forever_/Interface/AddOns/` for WoW: Forever.

`/macro`, `/m`, the game menu or your key binding open this window in place of the game's macro panel. `/macroassist` and the addon compartment open it on its own. Right-click a macro to move or hide it, and drag the corner grip to resize the window. Right-click the grip to go back to the normal size.

For a bug report, paste `/macroassist report`.

Translated into German, French, Spanish, Brazilian Portuguese, Russian, Korean and Chinese (machine translated; corrections welcome through the [translation form](https://github.com/cjber/macro-assist-forever/issues/new?template=translation.yml)).

<!-- forever-family:start -->

## The Forever addons

Each one works on its own, and they work together when you install more than one.

| Addon | What it does | Issues |
|---|---|---|
| [Shortest Path Forever](https://www.curseforge.com/wow/addons/shortest-path-forever) | Plans journeys on foot, by air, by sea and through portals, with directions in the tracker. | [Issues](https://github.com/cjber/shortest-path-forever/issues) |
| [Adventure Guide Forever](https://www.curseforge.com/wow/addons/adventure-guide-forever) | Suggests quests for your level and routes you from one to the next. | [Issues](https://github.com/cjber/adventure-guide-forever/issues) |
| [SkillUp Forever](https://www.curseforge.com/wow/addons/skillup-forever) | Shows skill-up chances, recipe costs and levelling routes in the Professions window. | [Issues](https://github.com/cjber/skillup-forever/issues) |
| [Legacy Forever](https://www.curseforge.com/wow/addons/legacy-forever) | Shows your unfinished Legacy challenges on the world map and tracks the ones you choose. | [Issues](https://github.com/cjber/legacy-forever/issues) |
| [Tweaks Forever](https://www.curseforge.com/wow/addons/tweaks-forever) | Adds quest automation, rare alerts and merchant options to the game's settings. | [Issues](https://github.com/cjber/tweaks-forever/issues) |
| [Field Guide Forever](https://www.curseforge.com/wow/addons/field-guide-forever) | Keeps a cosmetic journal of the creatures you kill, zone by zone. | [Issues](https://github.com/cjber/field-guide-forever/issues) |
| [Commissions Forever](https://www.curseforge.com/wow/addons/commissions-forever) | Lists your commission turn-ins, the materials in your bags and the next NPC to visit. | [Issues](https://github.com/cjber/commissions-forever/issues) |
| [Macro Assist Forever](https://www.curseforge.com/wow/addons/macro-assist-forever) | Adds a macro window with every macro in one list, a mono editor with live checks, and history. | [Issues](https://github.com/cjber/macro-assist-forever/issues) |

Bug reports, feature requests and pull requests are welcome on each addon's GitHub. Everyone whose report or idea ships is thanked by name on the Thanks page in game, in the store page and in the changelog, unless they ask not to be.

For help, ideas and each day's release notes, join [cjber's Workshop on Discord](https://discord.gg/FpHugGxRJY).

<!-- forever-family:end -->

<!-- forever-credits:start -->

Thanks to briped, kaanvict, Kal66, zizhengwu, Pinnnnnnnnnn, carlramrod, lansman, eisn and everyone who reported a bug or asked for a feature.

<!-- forever-credits:end -->

Free, with nothing locked behind it. If it saves you time, you can [sponsor me on GitHub](https://github.com/sponsors/cjber), which takes no fees, or [buy me a coffee on Ko-fi](https://ko-fi.com/cjber). For help and each day's release notes, [join me on Discord](https://discord.gg/FpHugGxRJY).

[![Join me on Discord](https://raw.githubusercontent.com/cjber/macro-assist-forever/main/docs/discord-button.png)](https://discord.gg/FpHugGxRJY) [![Sponsor me on GitHub](https://raw.githubusercontent.com/cjber/macro-assist-forever/main/docs/github-sponsors-button.png)](https://github.com/sponsors/cjber) [![Support me on Ko-fi](https://raw.githubusercontent.com/cjber/macro-assist-forever/main/docs/kofi-button.png)](https://ko-fi.com/cjber)

Source code and issues: [github.com/cjber/macro-assist-forever](https://github.com/cjber/macro-assist-forever). Licence: GPL-3.0-or-later.

Built with AI assistance.
