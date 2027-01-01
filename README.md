<p align="center"><img src="media/icon-400.png" width="96" height="96" alt="Macro Assist Forever icon"></p>

<h1 align="center">Macro Assist Forever</h1>

<p align="center">Find and edit macros with live checks on WoW Retail and WoW: Forever.</p>

<p align="center">
<a href="https://github.com/cjber/macro-assist-forever/actions/workflows/ci.yml"><img src="https://github.com/cjber/macro-assist-forever/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
<a href="https://github.com/cjber/macro-assist-forever/releases/latest"><img src="https://img.shields.io/github/v/release/cjber/macro-assist-forever" alt="Latest release"></a>
<a href="https://www.curseforge.com/wow/addons/macro-assist-forever"><img src="https://img.shields.io/curseforge/dt/1795141?label=CurseForge%20downloads" alt="CurseForge downloads"></a>
<br><br><a href="https://github.com/sponsors/cjber"><img src="docs/github-sponsors-button.png" alt="Sponsor me on GitHub"></a> <a href="https://ko-fi.com/cjber"><img src="https://ko-fi.com/img/githubbutton_sm.svg" alt="Support me on Ko-fi"></a>
</p>

Macro Assist Forever puts every macro in one searchable list beside an editor that checks the macro as you type. It opens wherever the game's macro panel does, and it never runs a macro for you.

## Features

- **Every macro in one list.** General and character tabs sit on the window's right edge. Each row shows the icon, the name and what the macro mainly does. Search by name or by that summary. Right-click a row to move it up or down or hide it; your order and hidden macros are kept per tab.
- **An editor made for macros.** JetBrains Mono (your chat font on Chinese and Korean clients), line numbers, the current line highlighted, and colour for commands, conditions, units and spells. A **What it does** panel under the code explains each click and modifier branch in plain words.
- **Completions as you type.** Type `/` for a command, `[` for a condition, `@` for a unit, or start a spell name. Each suggestion shows its value right now. While you are grouped, the list also offers the other members' names.
- **Problems with a fix.** A wavy underline marks text the game cannot run. Put the caret on it to read why, and press Tab to apply the fix. The status bar says what the macro would do now and counts your characters out of 255.
- **Recipes for your class.** Type plain words such as `pet` or `heal mouseover`, or press Recipes, for ready-made macros checked against your spellbook. A recipe whose spell you have not learned is greyed with its level.
- **Icon picker, Import and Shorten.** Pick an icon from the macro's own spells, your spellbook or every icon in the game. Import checks a pasted macro before creating it. Shorten offers a rewrite that keeps an over-long macro working within 255 characters.
- **History and other characters.** Every save, rename and delete keeps the previous version, the newest 20 per macro, and Restore puts one back, deleted macros included. Characters copies a macro from another of your characters, showing what differs first.
- **A window you can move and resize.** Drag the title bar to move it and the corner grip to make it bigger. It opens where you left it, and it stays open in combat with every change switched off until combat ends.

<p align="center"><img src="docs/screenshots/completion.png" alt="The macro editor offering conditions with their current values while a misspelt command is underlined"></p>

<p align="center">Conditions offered as you type with their values right now, and the status bar naming the problem. This image is a generated preview.</p>

<p align="center"><img src="docs/screenshots/window.png" alt="The macro list beside the editor, with the What it does panel under the code"></p>

<p align="center">The list on the left, the selected macro in the editor and the What it does panel explaining each branch under the code.</p>

<p align="center"><img src="docs/screenshots/order-menu.png" alt="The right-click menu on a macro row, with Move, Hide, Show hidden macros and Reset order"></p>

<p align="center">Right-click a macro to move it, hide it, show hidden macros or reset the order.</p>

<p align="center"><img src="docs/screenshots/recipes-popup.png" alt="The Recipes window listing hunter macros beside a full preview"></p>

<p align="center">Recipes lists macros for your class beside the whole macro, greying one you have not learned yet.</p>

<p align="center"><img src="docs/screenshots/picker.png" alt="The icon picker in place of the code, the macro's own icons first"></p>

<p align="center">The icon picker opens in place of the code: the macro's own icons, then your spellbook, then every icon.</p>

<p align="center"><img src="docs/screenshots/history.png" alt="The History window listing earlier versions and deleted macros"></p>

<p align="center">History lists each earlier version of the macro and keeps deleted macros restorable.</p>

## Install

Install it from [CurseForge](https://www.curseforge.com/wow/addons/macro-assist-forever), or download the zip from [Releases](https://github.com/cjber/macro-assist-forever/releases) and extract the same zip into the folder for your game.

- WoW Retail uses `_retail_/Interface/AddOns/`.
- WoW: Forever uses `_forever_/Interface/AddOns/`.

Check that the file is at `AddOns/MacroAssistForever/MacroAssistForever.toc`.

## Usage

- `/macro`, `/m`, the game menu or your key binding open the macro window as before. `/macroassist` and the addon compartment open it on its own. Escape or X closes it, and closing saves your text out of combat.
- Click a macro to edit it. Save writes it now, Cancel goes back to the saved text, and Delete asks for a second click.
- In completions, Tab or Down moves forward, Shift-Tab or Up moves back, and Enter inserts.
- Right-click a macro to move it up, down, to the top or to the bottom, or to hide it. The same menu has Show hidden macros, where you can unhide one, and Reset order.
- Right-click the corner grip to put the window back to its normal size.
- `/macroassist report` shows a report to paste into a bug report.

Translated into German, French, Spanish, Brazilian Portuguese, Russian, Korean and Chinese (machine translated; corrections welcome through the [translation form](https://github.com/cjber/macro-assist-forever/issues/new?template=translation.yml)).

## Known limitations

- A macro holds at most 255 characters. Import refuses anything longer.
- The game does not let addons change macros in combat, so every button that writes is off until combat ends.
- Addons cannot reach web sites such as wago.io, so Import takes pasted text. Characters lists only characters you have logged in on with this addon.
- In some fights and instances the game hides other players' names from addons, so a live value such as `@mouseover` or a group member's name can be missing.
- On WoW: Forever, icons added by a game patch need an addon update.
- The screenshots show WoW: Forever.

## For addon authors

`MacroAssistForever.API` (`version = 1`) gives other addons the editor's parser, checks, plain-language summary, character counter and completions. [docs/api.md](docs/api.md) has the details.

## Works alongside

Macro Assist Forever leaves Blizzard's macro panel, its key binding and the macro store in place, so other macro and action bar addons keep working.

## Development

```sh
python3 tools/doctor.py            # check this machine's tools against CI's pins
python3 tools/gate.py              # format, lint, typecheck, specs, generated data and changelog
python3 tools/gate.py --changed    # only the steps your diff reaches
```

[AGENTS.md](AGENTS.md) covers the rest, including releasing and contributing. Report security problems privately, as [SECURITY.md](https://github.com/cjber/.github/blob/main/SECURITY.md) describes.

## Support

The addon is free and stays GPL-3.0. If it saves you time, you can [sponsor me on GitHub](https://github.com/sponsors/cjber), which takes no fees, or [buy me a coffee on Ko-fi](https://ko-fi.com/cjber).

## Credits

Thanks to the JetBrains Mono project for the bundled font (SIL Open Font License) and to warcraft.wiki.gg for the macro condition reference. Moving and resizing the window takes the idea from [MacroToolkit](https://www.curseforge.com/wow/addons/macro-toolkit) and [ImprovedMacroFrame](https://www.curseforge.com/wow/addons/improved-macro-frame); no code was copied. Reordering and hiding macros was eisn's idea on CurseForge. [THIRD_PARTY.md](THIRD_PARTY.md) lists every input and its licence.

<!-- forever-credits:start -->

Thanks to briped, kaanvict, Kal66, zizhengwu, Pinnnnnnnnnn, carlramrod, lansman, eisn and everyone who reported a bug or asked for a feature.

<!-- forever-credits:end -->

## Licence

GPL-3.0-or-later. See [LICENSE](LICENSE). World of Warcraft is a trademark of Blizzard Entertainment, Inc. This addon is not affiliated with or endorsed by Blizzard Entertainment.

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
