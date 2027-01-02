# Changelog

All notable changes to Macro Assist Forever are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project uses semantic versioning.

## [1.0.1] - 2027-01-02

### Fixed

- Searching the macro list for text that matches no macro now says "No macros match your search." instead of leaving the list blank.

## [1.0.0] - 2027-01-01

<!-- discord-image: docs/screenshots/window.png -->

### Added

- **WoW Retail support.** Use the same download on WoW Retail and WoW: Forever. The editor suggests commands, conditions, spells and icons for your game, and Retail has class recipes for all 13 classes.
- **Patch notes in Addon Gazette.** With Addon Gazette installed, Macro Assist Forever's release notes show in game after each update. Without it nothing changes.
- **More completions.** `[known:` suggests your learned spells, and `[nomod:` and `[nospec:` suggest values like their plain forms.

### Changed

- Ships with the same shared code as your other Forever addons, so they keep working together.

### Fixed

- Conditions on `/dismount`, `/leavevehicle`, `/tm`, `/settitle` and the battle pet commands no longer show a warning, because those commands do read them.
- Commands that ignore conditions, such as `/gquit` and `/logout`, now say so.
- **The window's X works again when you open it with /macro.** It was hidden under the window, so only Escape closed it.
- **Pasting a long macro into Import no longer covers the line under the box.**
- The completion list's tooltip describes the highlighted suggestion when the mouse rests over the list.
- "What it does" explains `[@cursor]`, and reads `[pvpcombat]` as "with PvP talents", which is what it tests.

## [0.9.0] - 2026-12-17

<!-- discord-image: docs/screenshots/window.png -->

### Added

- **Drag the grip in the window's bottom-right corner to make it bigger.** The macro list shows more macros and the editor gets wider, the size is kept for next time, and a right-click on the grip puts it back to the normal size.
- **Right-click a macro in the list to move it up or down, or hide it.** Each tab keeps your own order, so the macros you use most sit at the top, and a hidden macro still works on your action bars and key bindings. Show hidden macros lists them again to unhide, and Reset order puts the game's order back, thanks to eisn for the idea.

### Fixed

- **"What it does" no longer gives a target to spells that take none.** Call Pet or an Aspect reads as the spell alone instead of "Call Pet your target".
- **Completion now shows yes or no for combat and cursor too**, like every other condition, and the tag works in every client language.

## [0.8.36] - 2026-12-16

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.8.35] - 2026-12-15

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.8.34] - 2026-12-14

### Fixed

- **The icon picker no longer freezes the game the first time you open it.** The addon now carries the game's icon list, because asking the game for it stopped everything for up to a few seconds.

## [0.8.33] - 2026-12-14

### Fixed

- **The icon picker opens without freezing the game.** It no longer prepares every icon in the game before it shows, so opening it, scrolling, and clearing a search are much quicker.

## [0.8.32] - 2026-12-13

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.8.31] - 2026-12-11

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.8.30] - 2026-12-10

### Added

- **Tooltips on Save, Cancel and the close button.** Hovering Save, Cancel or the close button now states that closing the window or pressing Escape saves edits out of combat, matching Blizzard's macro window, and that Cancel discards them.

### Fixed

- Long macro lines wrap again in the editor instead of ending in an ellipsis. Thanks to kaanvict for the report.
- The editor's caret, typing and clicks follow the client's own wrapped rows, so a long condition line edits at the character under the pointer and the highlight and line numbers sit on the row the caret is on.
- Dragging a macro out of the list or from its icon during combat no longer raises the game's "interface action failed" error. Drag it after combat ends.

## [0.8.29] - 2026-12-06

### Fixed

- **A long wrapped line keeps its real rows.** The editor now measures each character's whole width, so an oversized `/cast` line wraps where the game wraps it instead of drawing as one row, and the caret, typing and clicks stay on the text. Thanks to briped for the report and retests.
- Macro Assist recognises your client's slash commands, such as `/decir` in Spanish, when checking, completing and shortening macros.

## [0.8.28] - 2026-12-05

### Fixed

- On a long line that wraps, the caret, typing, clicks, problem underlines and their tooltip now line up with the text, because the editor wraps lines exactly where the game does. Thanks to briped for the report and retests.

## [0.8.27] - 2026-12-04

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.8.26] - 2026-12-04

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.8.25] - 2026-12-04

### Fixed

- On a wrapped line, the caret stays where you type instead of sitting on a row above the text it edits. Thanks to briped for the report.
- A problem's explanation now sits just above the text it explains instead of following the mouse, so it never covers the completion list, and it hides while the editor is not focused. Thanks to briped for the report.

## [0.8.24] - 2026-12-03

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.8.23] - 2026-11-30

### Fixed

- Use a visible bullet separator in the character copy picker, macro list summaries and import diagnostics on the Russian client. Thanks to lansman for the fix.

## [0.8.22] - 2026-11-29

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.8.21] - 2026-11-27

### Fixed

- Opening macros with `/macroassist` or the addon compartment no longer opens Blizzard's macro panel underneath, which could make the game's own windows, such as Edit Mode with the damage meter, raise an error naming this addon. Thanks to carlramrod for the report.
- With the controller interface on, the icon picker's filter menu no longer causes blocked-action errors naming Macro Assist Forever.
- The icon picker reads the icon list straight from the game, so it no longer changes state that Blizzard's own icon pickers use.

## [0.8.20] - 2026-11-27

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

### Changed

- **The Thanks page lists more players.** More of the people whose reports and ideas shipped are now thanked by name in game.

## [0.8.19] - 2026-11-26

### Fixed

- Saving, renaming, copying or restoring a macro with the question mark icon keeps the question mark, so the icon still follows what the macro casts. A macro already stuck on one icon goes back when you pick the question mark for it again. Thanks to user_2ah7snz09jll7yv5 for the report.

## [0.8.18] - 2026-11-26

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.8.17] - 2026-11-26

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.8.16] - 2026-11-25

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.8.15] - 2026-11-25

### Fixed

- Closing the macro window no longer blocks the game's controller interactions. While Blizzard's macro panel is open, `/m`, `/macroassist` and the addon compartment no longer close it again: close it with the X or Escape.

## [0.8.14] - 2026-11-24

### Fixed

- Closing the macro window no longer blocks the game's controller interactions.

## [0.8.13] - 2026-11-24

### Changed

- Use the game’s inset frames for the editor, suggestions and icon picker, and its progress bar art for the character count.
- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.8.12] - 2026-11-22

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.8.11] - 2026-11-22

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.8.10] - 2026-11-21

### Changed

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.8.9] - 2026-11-21

### Changed

- **Tab cycles through editor suggestions.** Use Tab to move forward, Shift-Tab to move back, and Enter to insert the highlighted suggestion. In chat messages, choose a name before pressing Enter to insert it. With the list closed, Tab applies the quick fix under the cursor.

### Fixed

- **Raid message completion uses bare character names on Forever realms.** It no longer inserts the character's surname.

## [0.8.8] - 2026-11-21

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.8.7] - 2026-11-21

### Changed

- Ships with the same shared code as your other Forever addons, so they keep working together.

### Fixed

- **Copying macros from another character tells apart characters with the same name.** On a Forever realm each character's macros were saved under its first name and surname alone, so two characters with the same name on different servers shared one entry. Each character now has its own.

## [0.8.6] - 2026-11-20

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.8.5] - 2026-11-20

### Changed

- Ships with the same shared code as your other Forever addons, so they keep working together.

### Fixed

- **Searching the icon picker does less work on each letter.** The search lowered every icon name and the typed text again for each of the client's 30,000 icons on every keystroke. It now lowers the typed text once and matches the icons' file names, which are already lowercase, and the same icons are found in the same order.
- **The macro list reuses each macro's summary.** Refreshing the list (a macro changed, a tab switch, typing in the filter) parsed every macro body again to rebuild its one-line summary. A summary depends only on its body, so the list now parses only a macro whose text changed.

## [0.8.4] - 2026-11-20

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.8.3] - 2026-11-19

### Changed

- **Macro Assist Forever carries ForeverCore inside itself.** It now works with ForeverCore turned off or uninstalled, and your ForeverCore settings carry over. You no longer need to install ForeverCore separately. If you have it installed, you can keep it or remove it. (cjber/forever-core#801)

### Fixed

- **Move the macro window.** Drag it by its title bar or any edge to get it off the Spellbook or Character pane. It opens where you left it, after a reload too (#230).
- **/macroassist says why Macro Assist Forever stopped.** While Macro Assist Forever cannot start, typing /macroassist repeats the line naming the fix instead of reading "Unknown command".
- **/macroassist keeps working after a startup error.** If part of Macro Assist Forever fails to start, /macroassist still answers.

## [0.8.2] - 2026-11-18

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.8.1] - 2026-11-18

<!-- forever-core-sync -->

### Changed

- **Updates are published on CurseForge and GitHub.** Wago publishing has ended, so install and update from CurseForge. (cjber/forever-core#649)

### Fixed

- **A turned-off ForeverCore is named as the problem.** With ForeverCore turned off, Macro Assist Forever now says so at login, instead of naming every other Forever addon as out of date. (cjber/forever-core#816)
- **The addon compartment entry says why Macro Assist Forever stopped.** While Macro Assist Forever cannot start, clicking its entry repeats the line naming the fix instead of raising a Lua error.
- **Shift-clicking a spell inserts a name the macro check accepts.** A spellbook subtitle such as Racial is left out, and only a rank such as `(Rank 2)` is kept. (#220)
- **Shift-clicking an item that cannot be equipped inserts `/use`, not `/equip`.** (#221)
- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.8.0] - 2026-11-17

<!-- forever-core-sync -->
<!-- discord-image: docs/screenshots/window.png -->

- **Shift-click an item or spell to insert its name in the focused macro editor.** Drop a picked-up spell or item onto the focused editor too. At the start of a line, items and spells include their macro command. Thanks to Kal66 for the idea. (#174)
- **Spell and item names display correctly on Chinese and Korean clients.** The editor uses the client chat font on these locales. Thanks to zizhengwu for the report. (#193)
- Ships with the same shared code as your other Forever addons, so they keep working together.

### For addon authors

- Publish `MacroAssistForever.API` version 1, minor 0: Parse, Check, Explain, Length, MacroLimit and Complete, with fresh results and invalid-argument answers. (#21)

## [0.7.3] - 2026-11-16

<!-- forever-core-sync -->

- **Macro Assist Forever now loads without ForeverCore and says on screen what to do.** When ForeverCore is missing,
  turned off or out of date, one line names the fix: install it from CurseForge, enable it in the AddOns list, or
  update the addon that is out of date.
- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.7.2] - 2026-11-16

<!-- forever-core-sync -->

- **This is the last update published on Wago.** Future updates come from CurseForge only. If you installed this addon through Wago or the WowUp Wago source, install it from CurseForge to keep getting updates; your settings stay.
- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.7.1] - 2026-11-16

<!-- discord-image: docs/screenshots/roster.png -->

- **The roster panel is gone, the editor has its full width back, and group members' names now complete in the
  editor.** The names appear after `@` and `target=`, as the first argument of `/invite`, `/target`, `/tell` and the
  other player commands, and in any word inside a `/raid`, `/party` or other chat message, so an assignment completes
  without leaving the editor. Thanks to Pinnnnnnnnnn for the idea. (#182)

## [0.7.0] - 2026-11-16

<!-- discord-image: docs/screenshots/roster.png -->

- **A party or raid roster sits beside the editor.** While you are grouped, a compact panel lists every member. Drag a
  name onto any word in the macro to replace that word and leave the rest of the text alone. Thanks to Pinnnnnnnnnn
  for the idea. (#153)
- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.6.1] - 2026-11-14

- **A long macro stays beside its line numbers.** A pasted line wider than the editor now wraps onto its own rows,
  shows its whole text, and keeps every line number beside the line it names. Thanks to Kal66 for the report. (#171)

## [0.6.0] - 2026-11-14

<!-- discord-image: docs/screenshots/characters.png -->

- **Copy a macro from another character.** Characters lists the other characters' General and character macros and
  shows the lines that differ from the macro already using that name in a scrolling diff. Keep both saves it under a
  free name, Replace asks for a second click, and both are off in combat.
- **Renaming a macro keeps the editor on it.** Further edits and Save continue to change the renamed macro, leaving
  neighbouring macros untouched.
- **A history restore the game refuses leaves everything as it was.** The macro, its saved history and the editor text
  stay unchanged instead of reporting a restore that did not happen.
- **Recipes shows the whole macro, not just its first line.** The preview draws every laid-out row of the selected
  recipe on its own, indents every wrapped row, and scrolls when the macro is taller than the box. (#165)
- **The Recipes status line sits beside Import.** "Learn at level 20." and the other messages no longer draw over
  the third recipe row, staying on the Import button's row at the bottom of the popup. (#167)

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.5.0] - 2026-11-13

<!-- discord-image: docs/screenshots/recipes-popup.png -->

- **Recipes for your class, checked against your spellbook.** Recipes in the macro window opens a native popup with
  the general recipes and your class's, each with its whole macro beside the list. A recipe with a spell you have not
  learned is greyed, with the level the client reports, and Import creates it through the same checked path as an
  imported macro.

## [0.4.5] - 2026-11-12

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.4.4] - 2026-11-12

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.4.3] - 2026-11-12

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.4.2] - 2026-11-12

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.4.1] - 2026-11-11

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.4.0] - 2026-11-11

<!-- discord-image: docs/screenshots/import.png -->

- **Each macro says where it sits on your action bars and which key presses it.** The header names every slot the
  selected macro is on, with the key bound to that slot, and a macro on no bar is marked in the list as "Not on a bar"
  so it cannot be lost.
- **Import a macro by pasting it.** Addons have no network access, so Import takes text from wago.io or another
  character and checks it with the same parser and diagnostics as the editor before it is saved. Prose, MySlot exports
  and text over 255 characters are refused with the reason, and a good macro opens the name and icon picker.
- **Shorten a macro over 255 characters.** The status line offers Shorten when a lossless rewrite exists. The preview
  shows only the changed lines, with the old line in red and the new one in green, and Apply puts the rewrite in the
  editor without saving. It trims whitespace the macro does not need, uses each command's shortest alias, collapses an
  empty trailing clause and drops the clauses the checker calls unreachable.
- **Recipes found by typing plain words.** A line such as `pet` or `heal mouseover` offers checked recipes for your
  class in the completion list, with every spell name resolved in your client's language. Tab replaces the line with
  the whole macro. Each recipe is checked when it ships for a clean parse and a body within the 255-character limit,
  and a recipe whose spell this client does not know is left out.

## [0.3.4] - 2026-11-11

- **The players who helped are on the Thanks page.** Settings, Forever addons, Thanks lists everyone whose report or idea shipped in Macro Assist Forever, ranked by how much they gave. (#98)

## [0.3.3] - 2026-11-11

<!-- forever-core-sync -->

- Ships with the same shared code as your other Forever addons, so they keep working together.

## [0.3.2] - 2026-11-11

- **Tells you which addon to update.** If another Forever addon you have installed is older than this one and stops it starting, the message now names that addon, so you know exactly what to update.
- **Deleting the last macro no longer errors.** The window keeps the deleted macro's index while the client refreshes
  the list, so the delete clears its draft and leaves the tab empty.
- **Delete's armed label fits its button.** The label reads Confirm, the tooltip says a second click deletes, and the
  fixed width keeps History in place.
- **The icon picker opens without a frame drop.** Its All icons rows and labels are cached per column count and kind
  filter, so reopening it walks only what changed.
- **The icon picker's status line stays readable.** The editor's status text and counter hide while the picker is
  open, and its left text truncates before the right hint.

## [0.3.1] - 2026-11-11

- **Works again after updating.** Updating to the last version could leave the addon switched off in the game's AddOns list with "ForeverCore: missing", because the update did not bring Forever Core with it. Forever Core now comes inside this addon's download again, from CurseForge, Wago or GitHub alike, so updating is all it takes (cjber/shortest-path-forever#731).

## [0.3.0] - 2026-11-11

- **The icon picker lives in the macro window.** Clicking the header icon, or Rename, swaps the code surface for one
  scrolling grid: the macro's Automatic icon and what it casts, your spellbook, and every client icon with a count.
  Search by icon file name or by your own spells and items, filter by class, spell school or item slot, and hover an
  icon for its name and file name. The header name is editable in place, a pick previews in the header and list row,
  and Save keeps it while Cancel restores the old one.
- **List row icons wear the same frame as the header icon**, neutral grey on a normal row and gold on the selected
  row, so the row reads like the header instead of a bare picture.

<!-- discord-image: docs/screenshots/picker.png -->

## [0.2.3] - 2026-11-11

- **Forever Core now installs alongside it.** Forever Core is on CurseForge, so the CurseForge app installs and updates it with this addon instead of the addon carrying its own copy. On Wago, install Forever Core from its own page.

## [0.2.2] - 2026-11-10

### Fixed

- **The General and character tabs hang off the window's right edge again**, as they do in the game's spellbook and
  Professions windows. The list and editor use the window's full width.

## [0.2.1] - 2026-11-10

- **Forever Core now comes in the same download.** This addon needs Forever Core, and until Forever Core has its own CurseForge page every Forever addon's download carries a copy of it, so the addon loads with nothing else to install.

## [0.2.0] - 2026-11-10

- **Needs Forever Core.** The shared tracker column, bug report and leaderboards now come from one Forever Core addon
  that installs with it, so every Forever addon's tracker scale, lock and position stay in step. Your tracker settings
  carry over.

<!-- discord-image: docs/screenshots/window.png -->

## [0.1.3] - 2026-11-10

- **The General and character tabs moved beside the list.** Both keep their book and portrait art and their checked
  ring, and they now sit on the left edge of the window next to the macros they filter.
- **List rows show the main action and a count of the other cases**, such as "Arcane Shot +2", instead of a long
  sentence that an ellipsis cut short.
- **The macro icon in the header can be dragged to an action bar**, and its tooltip says so. Rows still drag the same
  way.
- **History keeps the last 20 versions of each macro and can restore one.** Every save, rename and delete stores the
  macro's previous name, icon and text, a renamed macro keeps its history, and a deleted macro stays restorable from a
  Deleted section. Each row shows its time and what changed against the next newer version, such as "Line 3 changed",
  "2 lines changed", "+1 line" or "Renamed to X", and a deleted macro's row keeps its name and summary. Restore goes
  through the same save path and is off in combat like the other write buttons.

## [0.1.2] - 2026-11-10

- **The macro window is split into a searchable list and a full-height editor.** Each row shows the macro icon, name
  and summary on two lines, the selected row has a soft gold fill and left bar, and the count sits beside the search
  box. A "What it does" panel at the bottom of the code surface reads each click and modifier branch from the parse.
  The editor has a line-number gutter, a status bar that turns red with the full problem message and Tab to fix, and
  completions kept inside the surface with live value tags.
- **The caret, line highlight, wavy underlines and completions follow the real text and the editor's own word wrap.**
  Clicking to the right of a line keeps the cursor on that line, and the wavy underlines no longer block clicks; put
  the cursor on one to read it and press Tab to apply its fix.
- **The editor shows a caret again.** A white caret sits at the insert position and blinks while the editor has focus, so
  you can see where typing goes.
- **Editor text is larger and its lines have room to breathe.** Macro text is now 14 units on 19-unit lines, still in
  the same window, and a 255-character macro still fits without scrolling.
- **The General and character tabs are square tabs on the window's right edge.** General shows a book and the
  character tab shows your own portrait, and the list now starts higher, in the space the old tabs floated above.

## [0.1.1] - 2026-11-10

- **Spells behind a spellbook flyout now count as yours.** Call Pet, Aspect and the other spells inside a flyout
  button appear in completion and are no longer flagged as "Spell not in your spellbook".
- **Typing a condition no longer writes "Unknown macro option" to chat.** A half-typed or unknown condition stays in
  the checker until it is complete, and the live value and "Now" line only ask the client about conditions it knows.
- **`[pet]` and `[nopet]` work with no name**, as do the bare stance, form, group, modifier and channeling forms. Only
  conditions that really need a value are flagged.
- **Hovering a wavy underline shows its message again**, and moving the caret into a problem shows it too.
- **The status row is accurate.** It says "Nothing fires now" when a macro has commands but none matches, names a unit
  only when the macro targets one explicitly, and drops the `!` toggle guard from the shown spell.
- **Command completions show a readable category instead of a raw key** such as `CHAT_COMMAND`, in both the detail
  column and the tooltip.

## [0.1.0] - 2026-11-09

<!-- discord-image: docs/screenshots/window.png -->

- **The macro window now has a list and an editor of its own.** General and character tabs show every macro with its
  icon, name and a one-line summary, and the selected macro opens in a mono-font editor with line numbers, colour and a
  current-line highlight.
- **Completions, live condition values and problems appear as you type.** Commands, conditions, units and your spells
  with their ranks are offered at the caret; a wavy underline explains a problem and can fix it; and the status line
  says what would fire now with your current target and how many of the 255 characters the macro uses.
- **New, Change Name/Icon, Save, Cancel and Delete work in the window.** Edits are saved when the window closes, Delete
  asks for a second click, and every macro write is refused in combat with a line saying why.
- **Every way in toggles the macro window.** `/macro`, `/m`, the game menu's Macros button, `/macroassist` and the
  addon compartment each open the window when it is closed and close it when it is open. `/macroassist` and the
  compartment also work in combat, like `/macro` does.
