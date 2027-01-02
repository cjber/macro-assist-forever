-- The macro window (WFA-35): the player's way in through /macro (ShowMacroFrame, which the slash handler calls),
-- /macroassist and the addon compartment, a cold /macroassist that never loads Blizzard_MacroUI, the list and both
-- tabs, editing and saving, completion and a fix, New, Rename and Delete, closing by our X and the editor's
-- Escape, reopening, combat with the window open, the gamepad interface on and off, and an old saved file.
-- luacheck: read globals scenario ADDON

local world = assert(loadfile("tests/sim/macro_world.lua"))()
local ForeverCore = dofile("tests/forever_core.lua")

-- ForeverCore is a hard dependency, so every scenario runs with it registered and loaded first, as the client does
-- for a TOC's ## Dependencies. The scenario runner fires each addon's ADDON_LOADED in that order.
local declare = scenario
local function scenario(name, work)
	declare(name, { addons = ForeverCore.addons() }, work)
end

local PLAYER = "MacroAssistForeverFrame"

local function check(condition, message)
	if not condition then
		error(message, 2)
	end
end

local function equal(actual, expected, label)
	check(actual == expected, ("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)))
end

-- Types a new macro name the way a player does, then lets a frame pass: the client notifies OnTextChanged on the next
-- frame for both SetText (user input false) and typed text (user input true).
local function typeName(sim, window, text)
	local edit = window.header.nameEdit
	edit:SetText("")
	edit:Insert(text)
	sim:advance(0.05)
end

-- This is the function Blizzard's /macro and /m handlers call (Blizzard_ChatFrameBase/Shared/SlashCommands.lua), and
-- the game menu's Macros button and the chat menu too. The simulator does not register the client's chat command
-- table and boots no game menu, so calling ShowMacroFrame is the same path from our side.
local function pressMacroCommand(sim)
	sim:input(function()
		sim.G.ShowMacroFrame()
	end)
	sim:advance(0.3)
end

local function panelOpen(sim)
	local window = sim.G[PLAYER]
	return sim.G.MacroFrame ~= nil and sim.G.MacroFrame:IsShown() and window ~= nil and window:IsShown()
end

local function panelClosed(sim)
	local window = sim.G[PLAYER]
	return sim.G.MacroFrame ~= nil and not sim.G.MacroFrame:IsShown() and (window == nil or not window:IsShown())
end

local function clickWindowClose(sim, window)
	local panel = sim.G.MacroFrame
	local button = panel and panel:IsShown() and panel.CloseButton or window.CloseButton
	if button ~= window.CloseButton then
		equal(select(2, button:GetPoint(1)), window.CloseButton, "Blizzard's close button overlays ours")
		check(not window.CloseButton:IsShown(), "the paired window still has an addon-owned close button")
	end
	check(button:IsVisible(), "the active close button is hidden")
	sim:click(button)
end

-- The client's own Escape path: the panel manager closes the panel in Blizzard's context.
local function pressEscape(sim)
	sim:input(function()
		sim.G.CloseAllWindows()
	end)
	sim:advance(0.2)
end

local function open(sim)
	pressMacroCommand(sim)
	local window = sim.G[PLAYER]
	check(window, "the addon did not build its window")
	check(sim.G.MacroFrame:IsShown(), "Blizzard's MacroFrame is not shown")
	check(window:IsShown(), "our window is not shown over MacroFrame")
	check(sim.G.MacroFrame:GetAlpha() == 0, "MacroFrame is not drawn at alpha 0 under our window")
	check(window:GetWidth() >= sim.G.MacroFrame:GetWidth(), "our window is narrower than MacroFrame")
	check(window:GetHeight() >= sim.G.MacroFrame:GetHeight(), "our window is shorter than MacroFrame")
	check(window:GetFrameLevel() > sim.G.MacroFrame:GetFrameLevel(), "our window is not above MacroFrame")
	check(window:IsMouseEnabled(), "our window does not take the mouse over MacroFrame")
	return window
end

local function rows(window)
	local out = {}
	window.scrollBox:ForEachFrame(function(row)
		if row:IsShown() and row.macroIndex then
			out[#out + 1] = row
		end
	end)
	return out
end

local function rowNamed(window, name)
	for _, row in ipairs(rows(window)) do
		if row.Name:GetText() == name then
			return row
		end
	end
end

-- The list's names in the order it draws them.
local function listNames(window)
	local names = {}
	for index, row in ipairs(rows(window)) do
		names[index] = row.Name:GetText()
	end
	return table.concat(names, ",")
end

local function selectedRow(window)
	for _, row in ipairs(rows(window)) do
		if row.Selected:IsShown() then
			return row
		end
	end
end

local function historyRows(window)
	local out = {}
	window.history.scrollBox:ForEachFrame(function(row)
		if row:IsShown() then
			out[#out + 1] = row
		end
	end)
	return out
end

local function historyEntry(window, summary)
	for _, row in ipairs(historyRows(window)) do
		if row.Time:IsShown() and row.Summary:GetText():find(summary, 1, true) then
			return row
		end
	end
end

local function textOf(window)
	return window.editor.edit:GetText()
end

-- The client reports the EditBox's caret rect after a cursor or text change; the simulator stores the cursor but
-- does not measure one, so the scenario reports the rect from the editor's own measured rows.
local function reportCursor(editor, position)
	editor.edit:SetCursorPosition(position)
	local index = editor.RowAtCursor(editor.rows, position)
	local row = index and editor.rows[index]
	if not row then
		return
	end
	local move = editor.edit:GetScript("OnCursorChanged")
	move(editor.edit, editor.RowOffset(row, position, editor.textMeasure), -row.y, 1, editor.lineHeight)
end

-- The sim dispatches scripts but does not implement the multiline EditBox's default Enter action.
local function pressEditorEnter(editor)
	local enter = editor.edit:GetScript("OnEnterPressed")
	if enter then
		enter(editor.edit)
	else
		editor.edit:Insert("\n")
	end
end

local function setText(sim, window, text, edited)
	sim:input(function()
		local editor = window.editor
		editor.edit:SetText(text)
		editor:RefreshAll()
		reportCursor(editor, #text)
	end)
	if edited then
		window.editor.onEdited()
	end
	sim:advance(0.05)
end

local function characterTab(sim, window)
	sim:click(window.Tabs[2])
	sim:advance(0.1)
	return window
end

local function paste(sim, panel, text)
	sim:input(function()
		panel.edit:SetText(text)
	end)
	sim:advance(0.05)
end

local function actionButton(panel, label)
	for _, child in ipairs({ panel:GetChildren() }) do
		if child.GetText and child:GetText() == label then
			return child
		end
	end
end

local function copySourceRows(panel)
	local out = {}
	panel.sourceScroll:ForEachFrame(function(row)
		if row:IsShown() then
			out[#out + 1] = row
		end
	end)
	return out
end

local function diffText(panel)
	local out = {}
	panel.diffScroll:ForEachFrame(function(row)
		if row:IsShown() and row.Text then
			out[#out + 1] = row.Text:GetText()
		end
	end)
	return out
end

local function openNamed(sim)
	world.install(sim)
	sim.world.units.target = { name = "Defias Pillager", level = 12, friendly = false }
	sim:login()
	return open(sim)
end

scenario("the list, both tabs and the editor show the selected macro", function(sim)
	local window = openNamed(sim)
	equal(#rows(window), 2, "the General tab lists only account macros")
	equal(selectedRow(window).Name:GetText(), "General One", "the first account macro is selected")
	check(selectedRow(window).SelectedBar:IsShown(), "the selected row has no gold bar")
	equal(window.header.meta:GetText(), "General macro, not on a bar", "the header names the tab and the bar")
	equal(window.count:GetText(), "2/120", "the count sits beside the search box")
	equal(window.editor.now:GetText():find("Arcane Shot", 1, true) ~= nil, true, "the status says what fires now")

	characterTab(sim, window)
	check(window.Tabs[2].SelectedTexture:IsShown(), "the character tab is not checked")
	check(not window.Tabs[1].SelectedTexture:IsShown(), "the General tab stayed checked")
	local arcane = rowNamed(window, "Arcane")
	check(arcane, "the character tab does not list Arcane")
	check(arcane.IconFrame:IsShown(), "the selected row icon has no frame")
	check(rowNamed(window, "Pet").IconFrame:IsShown(), "a normal row icon has no frame")
	equal(#rows(window), 5, "the character tab lists only character macros")
	equal(selectedRow(window).Name:GetText(), "Arcane", "the first character macro is selected")
	equal(window.header.name:GetText(), "Arcane", "the header shows the selected name")
	equal(window.header.meta:GetText(), "Character macro, not on a bar", "the header names the tab and the bar")
	equal(window.count:GetText(), "5/30", "the count follows the character tab")
	equal(textOf(window), "#showtooltip\n/cast [@mouseover,harm,nodead][] Arcane Shot", "the editor holds the body")
	check(window.explainPanel:IsShown(), "the What it does panel is hidden")
	equal(window.explainPanel.rows[1].key:GetText(), "Click", "the panel does not start with the click case")
	equal(
		window.explainPanel.rows[1].text:GetText(),
		"Arcane Shot your mouseover enemy, otherwise your target",
		"the panel does not read the click branch"
	)
	equal(
		window.editor.now:GetText():find("on Defias Pillager", 1, true),
		nil,
		"the live line names no unit when the matching clause has none"
	)
	equal(window.editor.now:GetText():find("Arcane Shot", 1, true) ~= nil, true, "the live line still says what fires")
	equal(
		arcane.Summary:GetText(),
		"Arcane Shot • Not on a bar",
		"the row shows the main action and that it is on no bar"
	)
	check(window.Tabs[1]:GetLeft() >= window:GetRight() - 2, "the side tabs do not hang off the window's right edge")

	local trap = rowNamed(window, "Trap")
	sim:click(trap)
	sim:advance(0.1)
	equal(selectedRow(window).Name:GetText(), "Trap", "clicking a row selects it")
	equal(window.editor.edit:GetText(), "/cast Freezing Trap", "the editor follows the selection")
	local drag = trap:GetScript("OnDragStart")
	sim:input(function()
		drag(trap)
	end)
	equal(sim.pickedMacro, trap.macroIndex, "dragging a row picks up its macro")
end)

scenario("a group member completes inside a raid message", function(sim)
	world.install(sim)
	-- A named realm, where UnitFullName's second return is the realm the "Name-Realm" completion joins on.
	sim.world.player.realm = "Forever"
	sim:login()
	local window = open(sim)
	characterTab(sim, window)
	local editor = window.editor

	-- Solo there is no group to offer, and the completion list stays empty for the message word.
	setText(sim, window, "/raid Tank 1: Alph", false)
	sim:input(function()
		editor:RefreshCompletions()
	end)
	for _, item in ipairs(editor.completion.items) do
		check(item.kind ~= "member", "a solo player was offered a group member")
	end

	sim:joinGroup({
		{ name = "Alphonse", className = "Mage", classFile = "MAGE" },
		{ name = "Bertie", className = "Priest", classFile = "PRIEST" },
	})
	-- The completion reads the group when it runs, so joining does not need an event to refresh a roster. A space in
	-- the message opens no popup; a started word offers the names it starts, the player's own included.
	setText(sim, window, "/raid Tank 1: ", false)
	sim:input(function()
		editor:RefreshCompletions()
	end)
	equal(#editor.completion.items, 0, "a space in a raid message opened the completion list")

	setText(sim, window, "/raid Tank 1: Sy", false)
	sim:input(function()
		editor:RefreshCompletions()
	end)
	local sawPlayer = false
	for _, item in ipairs(editor.completion.items) do
		if item.label == "Syrberus-Forever" then
			sawPlayer = true
		end
	end
	check(sawPlayer, "the player was not offered their own name")

	setText(sim, window, "/raid Tank 1: Alph", false)
	sim:input(function()
		editor:RefreshCompletions()
	end)
	check(editor.popup:IsShown(), "the raid message did not open the completion list")
	local member
	for _, item in ipairs(editor.completion.items) do
		if item.label == "Alphonse-Forever" then
			member = item
			break
		end
	end
	check(member, "the party member was not offered inside the raid message")
	equal(member.kind, "member", "a group name has the member kind")
	equal(member.detail, "Mage", "a group name shows the member's class")

	pressEditorEnter(editor)
	equal(textOf(window), "/raid Tank 1: Alph\n", "Enter preserved the raid message and started a new line")
	setText(sim, window, "/raid Tank 1: Alph", false)
	sim:input(function()
		editor:RefreshCompletions()
	end)
	check(editor.edit:GetScript("OnTabPressed")(editor.edit), "Tab did not choose a member suggestion")
	check(editor.edit:GetScript("OnEnterPressed") ~= nil, "navigating did not enable Enter to insert the member")
	pressEditorEnter(editor)
	equal(textOf(window), "/raid Tank 1: Alphonse-Forever", "the member name did not replace the typed word")
	check(not editor.popup:IsShown(), "the popup stayed open after inserting the member name")

	sim:leaveGroup()
	sim:expectNoErrors(ADDON)
end)

scenario("unsupported link routing preserves native ownership with mouse and gamepad", function(sim)
	world.install(sim)
	sim:loadBlizzard("Blizzard_ChatFrameBase")
	local chat = sim.G.ChatFrameUtil
	check(chat and type(chat.InsertLink) == "function", "native insertion source was not loaded")
	local original = chat.InsertLink
	check(
		debug.getinfo(original, "S").source:find("Blizzard_ChatFrameBase/Mainline/ChatFrameUtilOverrides.lua", 1, true),
		"insertion must come from pinned Blizzard source"
	)
	check(sim.G.issecurevariable(chat, "InsertLink"), "native insertion starts tainted")
	sim:login()
	local window = open(sim)
	for _, gamepad in ipairs({ false, true }) do
		sim:setGamepad(gamepad)
		window.editor.edit:SetFocus()
		equal(chat.InsertLink, original, "the addon replaced native insertion")
		equal(sim.taint.slots[chat] and sim.taint.slots[chat].InsertLink, nil, "native insertion carries addon taint")
		sim:gamepadNavigate()
	end
	sim:expectNoErrors(ADDON)
	sim:expectNoGamepadTaint(ADDON)
end)

-- forever_sim's EditBox.Insert appends and ignores the caret and letter cap, tracked in
-- https://github.com/cjber/forever-core/issues/755. This fixture fills the gap on our own EditBox only.
-- Bag routing and ChatFrameUtil.InsertLink remain pinned Blizzard Lua.
scenario("bag and spellbook Shift-click insert only into the focused editor with mouse and gamepad", function(sim)
	world.install(sim)
	sim:loadBlizzard("Blizzard_ChatFrameBase")
	sim:loadBlizzard("Blizzard_PlayerSpells/SpellBook/Blizzard_SpellBookItem.lua")
	local G = sim.G
	local link = "|cffffffff|Hitem:118::::::::|h[Minor Healing Potion]|h|r"
	local nativeItemClick = G.HandleModifiedItemClick
	G.IsModifiedClick = function(kind)
		return kind == "CHATLINK"
	end
	G.C_Container.GetContainerItemLink = function()
		return link
	end
	G.C_Item.GetItemInfo = function()
		return nil
	end -- uncached, so use hyperlink display text
	G.C_Item.GetItemSpell = function()
		return "Minor Healing"
	end
	G.CursorHasItem = function()
		return false
	end
	sim:login()
	local window = open(sim)
	local edit = window.editor.edit
	edit.Insert = function(self, text)
		local before = self:GetText():sub(1, self:GetCursorPosition())
		local after = self:GetText():sub(self:GetCursorPosition() + 1)
		local limit = self:GetMaxLetters()
		if limit > 0 then
			text = text:sub(1, math.max(0, limit - #before - #after))
		end
		self:SetText(before .. text .. after)
		self:SetCursorPosition(#before + #text)
		self:GetScript("OnTextChanged")(self, true)
	end
	local bag = G.CreateFrame("Frame", nil, G.UIParent)
	bag:SetID(0)
	local item = G.CreateFrame("ItemButton", nil, bag, "ContainerFrameItemButtonTemplate")
	item:SetID(1)
	check(
		debug.getinfo(item.OnModifiedClick, "S").source:find("Mainline/ContainerFrame.lua", 1, true),
		"bag click must run pinned Mainline source"
	)
	check(
		debug.getinfo(nativeItemClick, "S").source:find("Mainline/ItemButtonTemplate.lua", 1, true),
		"item routing must run pinned Mainline source"
	)
	local spell = G.CreateFrame("Frame", nil, G.UIParent)
	G.Mixin(spell, G.SpellBookItemMixin)
	spell.elementData = {}
	spell.slotIndex = 1
	spell.spellBank = G.Enum.SpellBookSpellBank.Player
	spell.spellBookItemInfo = G.C_SpellBook.GetSpellBookItemInfo(1, spell.spellBank)
	G.C_SpellBook.GetSpellBookItemTradeSkillLink = function()
		return nil
	end
	G.C_SpellBook.GetSpellBookItemLink = function()
		return "|Hspell:3044|h[Arcane Shot]|h"
	end

	local readSpell = sim.impl["C_SpellBook.GetSpellBookItemInfo"]
	local passive = false
	sim.impl["C_SpellBook.GetSpellBookItemInfo"] = function(...)
		local info = readSpell(...)
		if info then
			info.isPassive = passive
		end
		return info
	end

	local chatEdit = G.CreateFrame("EditBox", nil, G.UIParent)
	for _, gamepad in ipairs({ false, true }) do
		sim:setGamepad(gamepad)
		window.editor:SetText("/cast  suffix")
		edit:SetCursorPosition(6)
		edit:SetFocus()
		sim:input(function()
			item:OnModifiedClick("LeftButton")
		end)
		equal(edit:GetText(), "/cast Minor Healing Potion suffix", "bag item inserted at caret")
		window.editor:SetText("")
		edit:SetFocus()
		sim:input(function()
			item:OnModifiedClick("LeftButton")
		end)
		equal(edit:GetText(), "/use Minor Healing Potion\n", "line-start item uses command")
		local before = edit:GetText()
		chatEdit:SetFocus()
		G.ACTIVE_CHAT_EDIT_BOX = chatEdit
		sim:input(function()
			item:OnModifiedClick("LeftButton")
		end)
		equal(edit:GetText(), before, "active chat cannot change the editor")
		equal(chatEdit:GetText(), link, "native chat receives the item link")
		chatEdit:SetText("")
		chatEdit:ClearFocus()
		G.ACTIVE_CHAT_EDIT_BOX = nil
		sim:input(function()
			item:OnModifiedClick("LeftButton")
		end)
		equal(edit:GetText(), before, "unfocused editor cannot change")
		window.editor:SetText("/cast  suffix")
		edit:SetCursorPosition(6)
		edit:SetFocus()
		sim:input(function()
			spell:OnModifiedIconClick("LeftButton")
		end)
		equal(edit:GetText(), "/cast Arcane Shot(Rank 4) suffix", "spellbook Shift-click inserts at caret")
		window.editor:SetText("")
		edit:SetFocus()
		sim:input(function()
			spell:OnModifiedIconClick("LeftButton")
		end)
		equal(edit:GetText(), "/cast Arcane Shot(Rank 4)\n", "spell line start uses cast command")
		before = edit:GetText()
		edit:ClearFocus()
		sim:input(function()
			spell:OnModifiedIconClick("LeftButton")
		end)
		equal(edit:GetText(), before, "unfocused spell insertion does nothing")

		window.editor:SetText("")
		edit:SetFocus()
		passive = true
		sim:input(function()
			spell:OnModifiedIconClick("LeftButton")
		end)
		equal(edit:GetText(), "", "passive spells are not inserted")
		passive = false

		local payload = { "spell", 1, G.Enum.SpellBookSpellBank.Player, 3044 }
		G.GetCursorInfo = function()
			return unpack(payload)
		end
		G.ClearCursor = function()
			payload = {}
		end
		sim:input(function()
			edit:GetScript("OnReceiveDrag")(edit)
		end)
		equal(edit:GetText(), "/cast Arcane Shot\n", "dropping a spell inserts its name")
		equal(#payload, 0, "successful drop clears the cursor")
		window.editor:SetText("")
		payload = { "item", 118, link }
		sim:input(function()
			edit:GetScript("OnMouseUp")(edit, "LeftButton")
		end)
		equal(edit:GetText(), "/use Minor Healing Potion\n", "mouse-up with an item cursor inserts once")
		equal(#payload, 0, "mouse-up consumes the item cursor")
		before = edit:GetText()
		edit:ClearFocus()
		payload = { "item", 118, link }
		sim:input(function()
			edit:GetScript("OnReceiveDrag")(edit)
		end)
		equal(edit:GetText(), before, "unfocused drop leaves editor unchanged")
		equal(#payload, 3, "unfocused drop leaves cursor unchanged")
		payload = {}

		sim:gamepadNavigate()
	end
	sim:expectNoErrors(ADDON)
	sim:expectNoGamepadTaint(ADDON)
end)

scenario("Characters without other snapshots explains the empty list", function(sim)
	world.install(sim)
	sim:login()
	local window = open(sim)
	sim:click(window.charactersButton)
	local panel = window.charactersPanel
	check(panel:IsShown(), "Characters did not open")
	equal(panel.status:GetText(), "No other character macros available", "the empty list explains its state")
	for _, child in ipairs({ panel:GetChildren() }) do
		if child.GetText and (child:GetText() == "Keep both" or child:GetText() == "Replace") then
			check(not child:IsEnabled(), "copy actions must be disabled without a selected source")
		end
	end
	sim:expectNoErrors(ADDON)
end)

scenario("Characters opens through the real footer control", function(sim)
	world.install(sim)
	sim:login()
	local window = open(sim)
	sim.G.MacroAssistForeverDB.characters["Other-Forever"] = {
		name = "Other",
		realm = "Forever",
		general = { { name = "General One", body = "/cast Other" } },
		character = { { name = "Character One", body = "/cast Character" } },
	}
	sim:click(window.charactersButton)
	sim:advance(0.1)
	check(window.charactersPanel:IsShown(), "Characters footer control did not open its panel")
	check(window.charactersPanel:GetWidth() == 440, "Characters panel lost its bounded width")
	check(window.refreshCharacterSources ~= nil, "Characters panel has no source refresh")
	check(
		window.charactersPanel.sourceScroll:GetDataProvider():GetSize() == 2,
		"Characters did not list each source scope"
	)
	local sourceRows = copySourceRows(window.charactersPanel)
	check(#sourceRows == 2, "Characters did not create source controls")
	sim:click(sourceRows[1])
	sim:advance(0.05)
	local texts = diffText(window.charactersPanel)
	equal(texts[1], "General One", "source selection did not name the conflicting macro")
	equal(texts[2], "- /cast Arcane Shot", "the conflict diff does not show the existing body")
	equal(texts[3], "+ /cast Other", "the conflict diff does not show the incoming body")
	local replaceButton
	for _, child in ipairs({ window.charactersPanel:GetChildren() }) do
		if child.GetText and child:GetText() == "Replace" then
			replaceButton = child
		end
	end
	check(replaceButton, "Replace control is missing")
	sim:click(replaceButton)
	equal(replaceButton:GetText(), "Confirm", "Replace did not arm confirmation")
	local _, _, beforeBody = sim.G.GetMacroInfo(1)
	sim:click(replaceButton)
	local _, _, afterBody = sim.G.GetMacroInfo(1)
	check(beforeBody ~= afterBody and afterBody == "/cast Other", "confirmed Replace did not update the target scope")
	equal(textOf(window), "/cast Other", "Replace left the old body in the editor")
	setText(sim, window, "/cast Other Two", true)
	sim:click(window.saveButton)
	sim:advance(0.1)
	equal(select(3, sim.G.GetMacroInfo(1)), "/cast Other Two", "Save wrote the old editor text over the replacement")
end)

scenario("a copied macro becomes the selection, so Save cannot land on its neighbour", function(sim)
	world.install(sim)
	sim:login()
	local window = open(sim)
	sim:click(rowNamed(window, "General Two"))
	sim:advance(0.05)
	sim.G.MacroAssistForeverDB.characters["Other-Forever"] = {
		name = "Other",
		realm = "Forever",
		general = { { name = "Aaa", body = "/say Aaa" } },
		character = {},
	}
	sim:click(window.charactersButton)
	sim:advance(0.05)
	local sources = copySourceRows(window.charactersPanel)
	equal(#sources, 1, "the copy panel did not list the other character's macro")
	sim:click(sources[1])
	sim:advance(0.05)
	local keep = actionButton(window.charactersPanel, "Keep both")
	check(keep and keep:IsEnabled(), "Keep both is not available for the chosen source")
	sim:click(keep)
	sim:advance(0.1)
	check(not window.charactersPanel:IsShown(), "the copy panel stayed open after copying")
	equal(select(1, sim.G.GetNumMacros()), 3, "the copy did not create a General macro")
	equal(window.header.name:GetText(), "Aaa", "the header does not show the copied macro")
	equal(textOf(window), "/say Aaa", "the editor does not hold the copied body")

	-- Save after the create must write the copied macro, not the macro that moved into the old index.
	setText(sim, window, "/say changed", true)
	sim:click(window.saveButton)
	sim:advance(0.1)
	equal(select(3, sim.G.GetMacroInfo(1)), "/say changed", "Save did not write the copied macro")
	equal(select(3, sim.G.GetMacroInfo(2)), "/cast Arcane Shot", "Save overwrote the macro that moved into index 2")
	equal(select(3, sim.G.GetMacroInfo(3)), "/cast Mend Pet", "Save overwrote the other General macro")
end)

scenario("a confirmed Replace cannot carry over to another tab", function(sim)
	world.install(sim)
	sim:login()
	sim:input(function()
		sim.G.CreateMacro("Heal", 134400, "/cast Heal", false)
		sim.G.CreateMacro("Heal", 134400, "/cast Character Old", true)
		sim.events.fire("UPDATE_MACROS")
	end)
	sim.G.MacroAssistForeverDB.characters["Other-Forever"] = {
		name = "Other",
		realm = "Forever",
		general = { { name = "Heal", body = "/cast General Incoming" } },
		character = { { name = "Heal", body = "/cast Character Incoming" } },
	}
	local window = open(sim)
	sim:click(rowNamed(window, "Heal"))
	sim:advance(0.05)
	sim:click(window.charactersButton)
	sim:advance(0.05)
	local panel = window.charactersPanel
	local sources = copySourceRows(panel)
	equal(#sources, 2, "the copy panel did not keep both scopes of the source")
	sim:click(sources[1])
	sim:advance(0.05)
	local replace = actionButton(panel, "Replace")
	sim:click(replace)
	equal(replace:GetText(), "Confirm", "Replace did not arm")
	characterTab(sim, window)
	sim:advance(0.05)
	check(not panel:IsShown(), "the copy panel survived a tab switch")
	-- The old armed button must not be able to write the other tab's macro it never showed.
	if replace and replace:GetText() == "Confirm" then
		sim:click(replace)
		sim:advance(0.1)
	end
	local maxAccount = sim.G.Constants.MacroConsts.MAX_ACCOUNT_MACROS
	equal(select(3, sim.G.GetMacroInfo(3)), "/cast Heal", "the armed Replace overwrote the General macro")
	equal(
		select(3, sim.G.GetMacroInfo(maxAccount + 3)),
		"/cast Character Old",
		"the armed Replace overwrote the Character tab's macro"
	)
end)

scenario("the copy diff is scrollable and shows every incoming line", function(sim)
	world.install(sim)
	sim:login()
	sim:input(function()
		sim.G.CreateMacro("Heal", 134400, "/cast Heal\n/stopcasting", false)
		sim.events.fire("UPDATE_MACROS")
	end)
	local long = string.rep("x", 255)
	sim.G.MacroAssistForeverDB.characters["Other-Forever"] = {
		name = "Other",
		realm = "Forever",
		general = {
			{ name = "Heal", body = "/cast Flash Heal\n/stopcasting" },
			{ name = "Long", body = long },
		},
		character = {},
	}
	local window = open(sim)
	sim:click(rowNamed(window, "Heal"))
	sim:advance(0.05)
	sim:click(window.charactersButton)
	sim:advance(0.05)
	local panel = window.charactersPanel
	check(panel.diffScroll, "the copy panel has no scrollable diff")
	equal(panel:GetHeight(), 360, "the copy panel lost its bounded height")
	local sources = copySourceRows(panel)
	sim:click(sources[1])
	sim:advance(0.1)
	equal(panel.status:GetText(), "Choose Keep both or Replace.", "selecting a source does not explain the choice")
	local texts = diffText(panel)
	check(#texts == 3, "the diff did not show the name, the old line and the incoming line")
	equal(texts[1], "Heal", "the diff lost the macro name")
	equal(texts[2], "- /cast Heal", "the diff lost the old line")
	equal(texts[3], "+ /cast Flash Heal", "the diff never shows the incoming line")

	sim:click(sources[2])
	sim:advance(0.1)
	texts = diffText(panel)
	check(texts[#texts] == "+ " .. long, "a 255-character incoming line is not shown in full")
end)

scenario("copy controls wait for a source, stop in combat, and reset when reopened", function(sim)
	world.install(sim)
	sim:login()
	sim.G.MacroAssistForeverDB.characters["Other-Forever"] = {
		name = "Other",
		realm = "Forever",
		general = { { name = "Other One", body = "/say one" } },
		character = {},
	}
	local window = open(sim)
	sim:click(window.charactersButton)
	sim:advance(0.05)
	local panel = window.charactersPanel
	local keep = actionButton(panel, "Keep both")
	local replace = actionButton(panel, "Replace")
	equal(panel.status:GetText(), "Choose a macro to copy.", "the open panel does not ask for a macro")
	check(not keep:IsEnabled() and not replace:IsEnabled(), "copy actions are enabled without a selected source")
	sim:click(copySourceRows(panel)[1])
	sim:advance(0.05)
	check(keep:IsEnabled() and replace:IsEnabled(), "copy actions stay disabled after choosing a source")
	sim:enterCombat()
	sim:advance(0.1)
	check(not keep:IsEnabled() and not replace:IsEnabled(), "copy actions are enabled in combat")
	sim:leaveCombat()
	sim:advance(0.1)
	check(keep:IsEnabled() and replace:IsEnabled(), "copy actions did not come back after combat")

	-- Closing the window hides the child panel with it; reopening starts from no selection, not the old status.
	clickWindowClose(sim, window)
	sim:advance(0.2)
	check(not panel:IsShown(), "the copy panel stayed shown with the window closed")
	local reopened = open(sim)
	check(not reopened.charactersPanel:IsShown(), "reopening brought the copy panel back")
	sim:click(reopened.charactersButton)
	sim:advance(0.05)
	equal(reopened.charactersPanel.status:GetText(), "Choose a macro to copy.", "the panel kept an old status")
	check(not actionButton(reopened.charactersPanel, "Keep both"):IsEnabled(), "the reopened panel kept its selection")
end)

scenario("a full tab refuses the copy and the reason does not linger", function(sim)
	world.install(sim)
	sim:login()
	local maximum = sim.G.Constants.MacroConsts.MAX_CHARACTER_MACROS
	sim:input(function()
		local count = select(2, sim.G.GetNumMacros())
		while count < maximum do
			count = count + 1
			sim.G.CreateMacro("Fill " .. count, 134400, "/say fill", true)
		end
		sim.events.fire("UPDATE_MACROS")
	end)
	sim.G.MacroAssistForeverDB.characters["Other-Forever"] = {
		name = "Other",
		realm = "Forever",
		general = {},
		character = { { name = "Extra", body = "/say extra" } },
	}
	local window = open(sim)
	characterTab(sim, window)
	sim:click(window.charactersButton)
	sim:advance(0.05)
	local panel = window.charactersPanel
	sim:click(copySourceRows(panel)[1])
	sim:advance(0.05)
	local keep = actionButton(panel, "Keep both")
	sim:click(keep)
	sim:advance(0.1)
	equal(panel.status:GetText(), "Macro limit reached", "a full tab does not say why the copy was refused")
	check(panel:IsShown(), "a refused copy closed the panel")
	equal(select(2, sim.G.GetNumMacros()), maximum, "a refused copy changed the macro count")

	-- A client that reports a full list as 0 rather than nil must not be read as a successful create.
	sim.G.CreateMacro = function()
		return 0
	end
	sim:click(keep)
	sim:advance(0.1)
	check(panel:IsShown(), "a 0 returned by CreateMacro was treated as success")
	equal(panel.status:GetText(), "Macro limit reached", "a 0 create did not say the tab is full")

	sim:click(panel.CloseButton)
	sim:advance(0.05)
	sim:click(window.charactersButton)
	sim:advance(0.05)
	equal(panel.status:GetText(), "Choose a macro to copy.", "the old copy error stayed on the reopened panel")
end)

scenario("a Replace the client would cut leaves the macro and the panel as they were", function(sim)
	world.install(sim)
	sim:login()
	sim:input(function()
		sim.G.CreateMacro("Long", 134400, "/say old", false)
		sim.events.fire("UPDATE_MACROS")
	end)
	local incoming = string.rep("x", 256)
	sim.G.MacroAssistForeverDB.characters["Other-Forever"] = {
		name = "Other",
		realm = "Forever",
		general = { { name = "Long", body = incoming } },
		character = {},
	}
	local window = open(sim)
	sim:click(rowNamed(window, "Long"))
	sim:advance(0.05)
	sim:click(window.charactersButton)
	sim:advance(0.05)
	local panel = window.charactersPanel
	sim:click(copySourceRows(panel)[1])
	sim:advance(0.05)
	local replace = actionButton(panel, "Replace")
	sim:click(replace)
	sim:click(replace)
	sim:advance(0.1)
	check(panel:IsShown(), "a refused Replace closed the panel")
	equal(panel.status:GetText(), "The macro was not replaced.", "a refused Replace does not say so")
	equal(
		select(3, sim.G.GetMacroInfo(sim.G.GetMacroIndexByName("Long"))),
		"/say old",
		"a refused Replace changed the macro"
	)
end)

scenario("the header and rows show action bar slots and their keys", function(sim)
	world.install(sim)
	local account = sim.G.Constants.MacroConsts.MAX_ACCOUNT_MACROS
	local arcane = account + 1
	local trap = account + 5
	-- The client reports each macro's first spell as the slot's ID with subType "spell", so the slot's macro comes
	-- from the name the button shows, not from that ID.
	sim.actionSlots[61] = arcane
	sim.actionSlots[62] = arcane
	sim.actionSlots[1] = 1
	local keys = { MULTIACTIONBAR1BUTTON1 = "SHIFT-1", ACTIONBUTTON1 = "BUTTON4" }
	sim.G.GetBindingKey = function(binding)
		return keys[binding]
	end
	sim.G.GetBindingText = function(key)
		if key == "BUTTON4" then
			return "Button 4"
		end
		if key == "SHIFT-1" then
			return "Shift-1"
		end
		return key
	end
	sim:login()
	local window = open(sim)
	equal(
		window.header.meta:GetText(),
		"General macro, slot 1 (Button 4)",
		"the header names the general macro's slot and key"
	)
	check(
		rowNamed(window, "General One").Summary:GetText():find("Not on a bar", 1, true) == nil,
		"a macro on a bar is not marked as on none"
	)

	characterTab(sim, window)
	equal(
		window.header.meta:GetText(),
		"Character macro, slot 61 (Shift-1), slot 62",
		"the header names every slot and the key that presses it"
	)
	check(
		rowNamed(window, "Trap").Summary:GetText():find("Not on a bar", 1, true) ~= nil,
		"a macro on no bar is marked in the list"
	)

	-- The bottom-left bar loses its first button, its second is rebound and a macro moves onto another bar.
	sim.actionSlots[61] = nil
	keys.MULTIACTIONBAR1BUTTON2 = "CTRL-2"
	sim.actionSlots[37] = trap
	sim:input(function()
		sim.events.fire("ACTIONBAR_SLOT_CHANGED", 61)
	end)
	equal(
		window.header.meta:GetText(),
		"Character macro, slot 62 (CTRL-2)",
		"an action bar change rebuilds the slots while the window shows"
	)
	check(
		rowNamed(window, "Arcane").Summary:GetText():find("Not on a bar", 1, true) == nil,
		"the row keeps a macro that is still on a bar unmarked"
	)
	check(
		rowNamed(window, "Trap").Summary:GetText():find("Not on a bar", 1, true) == nil,
		"the row clears the mark when the macro moves onto a bar"
	)
	check(
		rowNamed(window, "Pet").Summary:GetText():find("Not on a bar", 1, true) ~= nil,
		"a macro on no bar stays marked"
	)
end)

scenario("the search box filters the list by name and summary", function(sim)
	local window = openNamed(sim)
	characterTab(sim, window)
	equal(window.searchBox.Instructions:GetText(), "Search macros", "the search box has no instructions")
	local width, height = window:GetWidth(), window:GetHeight()

	sim:input(function()
		window.searchBox:SetText("fd")
	end)
	sim:advance(0.05)
	equal(#rows(window), 1, "a name search did not narrow the list")
	equal(rows(window)[1].Name:GetText(), "FD", "the name search kept the wrong macro")

	sim:input(function()
		window.searchBox:SetText("FREEZING")
	end)
	sim:advance(0.05)
	equal(#rows(window), 1, "a summary search was not case-insensitive")
	equal(rows(window)[1].Name:GetText(), "Trap", "the summary search missed a macro")

	sim:input(function()
		window.searchBox:SetText("no such macro")
	end)
	sim:advance(0.05)
	equal(#rows(window), 0, "a search with no match still listed rows")
	check(window.empty:IsShown(), "a search with no match left the list blank")
	equal(window.empty:GetText(), "No macros match your search.", "a search with no match showed the wrong message")

	sim:input(function()
		window.searchBox:SetText("")
	end)
	sim:advance(0.05)
	equal(#rows(window), 5, "clearing the search did not restore the list")
	check(not window.empty:IsShown(), "clearing the search left the empty message shown")

	sim:click(window.Tabs[1])
	sim:advance(0.1)
	equal(window:GetWidth(), width, "switching tabs changed the window width")
	equal(window:GetHeight(), height, "switching tabs changed the window height")
	clickWindowClose(sim, window)
	sim:advance(0.2)
end)

scenario("the caret is one measured line, follows the cursor and shows only while focused", function(sim)
	local window = openNamed(sim)
	characterTab(sim, window)
	local editor = window.editor
	equal(editor.lineHeight, 19, "the editor's measured line is not the 14-unit font plus its 5-unit spacing")
	setText(sim, window, "#showtooltip\n/cast [@mouseover,harm,nodead][] Arcane Shot", false)
	sim:input(function()
		editor:Focus()
	end)
	sim:advance(0.1)
	check(editor.caret:IsShown(), "the editor shows no caret while it has focus")
	equal(editor.caret:GetWidth(), 1, "the caret is not one unit wide")
	equal(editor.caret:GetHeight(), editor.lineHeight, "the caret is not one line tall")
	sim:input(function()
		reportCursor(editor, 3)
	end)
	sim:advance(0.05)
	check(editor.caret:IsShown(), "moving the cursor hid the caret")
	local before = editor.caret:GetLeft()
	sim:input(function()
		reportCursor(editor, #editor:GetText())
	end)
	sim:advance(0.05)
	check(editor.caret:GetLeft() > before, "the caret did not follow the cursor")
	sim:input(function()
		editor:ClearFocus()
	end)
	check(not editor.caret:IsShown(), "the caret stayed after the editor lost focus")
	clickWindowClose(sim, window)
	sim:advance(0.2)
end)

scenario("the editor shows every character of the reported long macro", function(sim)
	world.install(sim)
	sim.widgets.methods.FontString.CalculateScreenAreaFromCharacterSpan = function()
		return nil
	end
	local cast =
		"/cast [mod:ctrl] Tremor Totem; [mod:alt] Grounding Totem; [mod:shift] Stoneclaw Totem; Earthbind Totem"
	sim:login()
	local window = open(sim)
	characterTab(sim, window)
	setText(sim, window, "#showtooltip\n" .. cast, false)

	local editor = window.editor
	check(#editor.rows > 2, "the long cast line did not wrap")
	local wrapped = {}
	for index = 2, #editor.rows do
		local row = editor.rows[index]
		equal(row.line, 2, "the continuation belongs to the cast line")
		check(editor.lineFonts[index]:IsShown(), "the wrapped row is not drawn")
		check(editor.textMeasure.width(row.text) <= editor.wrapWidth, "the wrapped row is wider than its FontString")
		wrapped[#wrapped + 1] = row.text
	end
	equal(table.concat(wrapped), cast, "the visible rows cover the entire cast line")
end)

scenario("a 255-character macro fits the code surface without scrolling", function(sim)
	local window = openNamed(sim)
	characterTab(sim, window)
	local body = string.rep("/cast Freezing Trap\n", 12) .. "/cast Wing Clip"
	equal(#body, 255, "the fixture is a 255-character macro")
	setText(sim, window, body, true)
	check(
		window.editor.contentHeight <= window.editorSurface:GetHeight(),
		"the code surface is shorter than the macro's measured rows"
	)
	equal(#rows(window), 5, "the long macro changed the list")
end)

scenario("a click right of a line's end keeps the cursor on that line", function(sim)
	local window = openNamed(sim)
	local editor = window.editor
	setText(sim, window, "/cast A\n/cast B\n/cast C", false)
	sim:input(function()
		-- The EditBox's own click handling put the cursor at the start of line 3; the pointer is on line 2, to
		-- the right of its last character. Releasing must put the cursor at the end of line 2, before its newline.
		local top = editor.edit:GetTop()
		local left = editor.edit:GetLeft()
		local scale = editor.edit:GetEffectiveScale()
		local row = editor.rows[2]
		sim.mouseX = (left + 500) * scale
		sim.mouseY = (top - row.y - editor.lineHeight / 2) * scale
		local down = editor.edit:GetScript("OnMouseDown")
		down(editor.edit, "LeftButton")
		local up = editor.edit:GetScript("OnMouseUp")
		up(editor.edit, "LeftButton")
	end)
	local cursor
	sim:input(function()
		cursor = editor.edit:GetCursorPosition()
	end)
	equal(cursor, 15, "the click moved the cursor past line 2's newline")
end)

scenario("Tab and Shift-Tab wrap the completion selection", function(sim)
	local window = openNamed(sim)
	characterTab(sim, window)
	local editor = window.editor
	local partial = "/"
	setText(sim, window, partial)
	sim:input(function()
		editor:RefreshCompletions()
	end)
	check(editor.popup:IsShown(), "completion did not open for a slash command")
	local count = #editor.completion.items
	check(count > 2, "cycling needs at least three suggestions to distinguish directions")
	equal(editor.completion.selected, 1, "initial completion selection")
	local tab = editor.edit:GetScript("OnTabPressed")

	check(tab(editor.edit), "Tab was not handled")
	equal(editor.completion.selected, 2, "Tab selected the next suggestion")
	sim.modifiers.shift = true
	check(tab(editor.edit), "Shift-Tab was not handled")
	equal(editor.completion.selected, 1, "Shift-Tab selected the previous suggestion")
	check(tab(editor.edit), "Shift-Tab was not handled at the first suggestion")
	equal(editor.completion.selected, count, "Shift-Tab wrapped to the last suggestion")
	sim.modifiers.shift = false
	check(tab(editor.edit), "Tab was not handled at the last suggestion")
	equal(editor.completion.selected, 1, "Tab wrapped to the first suggestion")
	equal(textOf(window), partial, "cycling preserved the macro text")
	check(editor.popup:IsShown(), "cycling closed the completion list")

	local second = editor.popup.rows[2]
	sim:hover(second)
	check(sim.G.GameTooltip:IsOwned(second), "pointing at a row did not describe it")
	sim:leave()
	editor:RefreshCompletions()
	sim:hover(second)
	check(not sim.G.GameTooltip:IsOwned(second), "a resting pointer took the tooltip from the selected row")
	sim:leave()
	check(
		sim.G.GameTooltip:IsOwned(editor.popup.rows[1]),
		"the list moving off the pointer hid the selected row's tooltip"
	)
	sim:hover(editor.popup.rows[1])
	sim:hover(second)
	check(sim.G.GameTooltip:IsOwned(second), "moving onto the row again did not describe it")
end)

scenario("Enter starts a new line after an exact completion", function(sim)
	local window = openNamed(sim)
	characterTab(sim, window)
	local editor = window.editor
	for _, text in ipairs({ "/cast Arcane Shot(Rank 4)", "/stopcasting", "#showtooltip" }) do
		setText(sim, window, text)
		editor:RefreshCompletions()
		pressEditorEnter(editor)
		equal(textOf(window), text .. "\n", "Enter after " .. text)
	end
end)

scenario("Enter leaves a completion behind when the caret moves to another line", function(sim)
	local window = openNamed(sim)
	characterTab(sim, window)
	local editor = window.editor
	local text = "/cast Arc\n/say ready"
	setText(sim, window, text)
	reportCursor(editor, #"/cast Arc")
	editor:RefreshCompletions()
	check(editor.popup:IsShown(), "the first line did not open completions")
	reportCursor(editor, #text)
	pressEditorEnter(editor)
	equal(textOf(window), text .. "\n", "Enter at the end of the second line")
	check(not editor.popup:IsShown(), "the first line's completion list remained visible")
end)

scenario("quick-fix hints track the completion list and Escape restores Tab", function(sim)
	local window = openNamed(sim)
	characterTab(sim, window)
	local editor = window.editor
	local tooltip = sim.G.GameTooltip
	local text = "/stopcastin"
	editor:Focus()
	setText(sim, window, text, true)
	local function hasTooltipHint()
		return tooltip:NumLines() >= 2 and tooltip:GetLeftLine(2):GetText() == "Tab: fix"
	end
	local function hasStatusHint()
		return editor.problem:GetText():find("Tab to fix", 1, true) ~= nil
	end
	check(hasStatusHint() and hasTooltipHint(), "closed completions did not show both fix hints")
	editor:RefreshCompletions()
	check(editor.popup:IsShown(), "the mistyped command did not open completions")
	reportCursor(editor, #text)
	check(not hasStatusHint(), "the status offered a Tab fix while Tab cycles completions")
	check(not hasTooltipHint(), "the tooltip offered a Tab fix while Tab cycles completions")
	local point, relativeTo, relativePoint = tooltip:GetPoint(1)
	equal(point, "BOTTOMLEFT", "the problem tooltip does not sit above the caret with completions open")
	equal(relativeTo, editor.caret, "the problem tooltip is not anchored to the caret with completions open")
	equal(relativePoint, "TOPLEFT", "the problem tooltip does not sit above the caret with completions open")
	check(editor.edit:GetScript("OnEscapePressed")(editor.edit), "Escape was not handled")
	check(not editor.popup:IsShown(), "Escape did not close the completion list")
	check(hasStatusHint() and hasTooltipHint(), "Escape did not restore both fix hints")
	equal(textOf(window), text, "Escape preserved the problem text")
	check(editor.edit:GetScript("OnTabPressed")(editor.edit), "Tab did not apply the fix after Escape")
	equal(textOf(window), "/stopcasting", "Tab fixed the command")
end)

scenario("completion, a problem and its fix", function(sim)
	local window = openNamed(sim)
	characterTab(sim, window)
	local editor = window.editor
	local original = textOf(window)
	setText(sim, window, "/cast Arc")
	sim:input(function()
		editor:RefreshCompletions()
	end)
	check(editor.popup:IsShown(), "completion did not open for /cast Arc")
	check(#editor.completion.items > 0, "completion returned no items")
	local down = editor.edit:GetScript("OnArrowPressed")
	check(down(editor.edit, "DOWN"), "Down did not move the completion selection")
	local enter = editor.edit:GetScript("OnEnterPressed")
	check(enter and enter(editor.edit), "Enter did not insert the highlighted completion")
	equal(textOf(window), "/cast Arcane Shot(Rank 4)", "Enter selected the ranked spell")
	check(not editor.popup:IsShown(), "the popup stayed open after insertion")
	equal(editor.edit:GetScript("OnEnterPressed"), nil, "the closed popup left Enter to the multiline edit box")

	setText(sim, window, "/cast Nope", true)
	check(#editor.diagnostics == 1, "an unknown spell was not reported")
	check(editor.diagnostics[1].code == "unknown-spell", "the wrong diagnostic was reported")
	local squiggle
	for _, frame in ipairs(editor.squiggles) do
		if frame:IsShown() then
			squiggle = frame
			break
		end
	end
	check(squiggle, "no squiggle was drawn")
	check(not squiggle:IsMouseEnabled(), "the squiggle still takes the mouse from the text")
	check(sim.G.GameTooltip:IsShown(), "moving the cursor into the problem shows no explanation")
	equal(sim.G.GameTooltip:GetAnchorType(), "ANCHOR_NONE", "the problem tooltip still follows the cursor")
	local point, relativeTo, relativePoint = sim.G.GameTooltip:GetPoint(1)
	equal(point, "BOTTOMLEFT", "the problem tooltip does not sit above the caret")
	equal(relativeTo, editor.caret, "the problem tooltip is not anchored to the caret")
	equal(relativePoint, "TOPLEFT", "the problem tooltip does not sit above the caret")
	editor:Focus()
	editor:ClearFocus()
	check(not sim.G.GameTooltip:IsShown(), "the problem tooltip stayed visible after the editor lost focus")
	editor:Focus()
	check(sim.G.GameTooltip:IsShown(), "the problem tooltip did not come back when the editor regained focus")
	check(
		editor.problem:GetText():find("Spell not in your spellbook", 1, true) ~= nil,
		"the status does not name the problem"
	)

	setText(sim, window, "/stopcastin", true)
	check(editor.diagnostics[1] and editor.diagnostics[1].fix, "the mistyped command has no fix")
	local fixSquiggle
	for _, frame in ipairs(editor.squiggles) do
		if frame:IsShown() then
			fixSquiggle = frame
			break
		end
	end
	check(fixSquiggle, "the mistyped command has no squiggle")
	sim:input(function()
		local edit = editor.edit
		local scale = edit:GetEffectiveScale()
		sim.mouseX = (edit:GetLeft() + editor.RowOffset(editor.rows[1], 4, editor.textMeasure)) * scale
		sim.mouseY = (fixSquiggle:GetBottom() + fixSquiggle:GetHeight() / 2) * scale
		edit:GetScript("OnMouseDown")(edit, "LeftButton")
		reportCursor(editor, 4)
		edit:GetScript("OnMouseUp")(edit, "LeftButton")
	end)
	equal(textOf(window), "/stopcastin", "clicking the underline only placed the caret")
	equal(editor.edit:GetCursorPosition(), 4, "the click placed the caret on the problem")
	check(not editor.popup:IsShown(), "the completion list was open before applying the fix")
	local fixTab = editor.edit:GetScript("OnTabPressed")
	check(fixTab(editor.edit), "Tab did not consume the fix")
	check(textOf(window) == "/stopcasting", "the fix did not replace the command")

	-- A spell inside a spellbook flyout is a spell the player knows; a slot the flyout marks unknown is not.
	setText(sim, window, "/cast Call Pet", true)
	equal(#editor.diagnostics, 0, "a spell inside a flyout was reported as not in the spellbook")

	setText(sim, window, "/cast Call", true)
	sim:input(function()
		editor:RefreshCompletions()
	end)
	local offered = false
	for _, item in ipairs(editor.completion.items) do
		if item.label == "Call Pet" then
			offered = true
			break
		end
	end
	check(offered, "completion did not offer a spell from a flyout")

	setText(sim, window, "/cast Feed Pet", true)
	check(
		#editor.diagnostics == 1 and editor.diagnostics[1].code == "unknown-spell",
		"a slot the flyout marks unknown was treated as known"
	)
	setText(sim, window, original, false)
end)

scenario("plain words offer checked recipes and Enter inserts one", function(sim)
	world.install(sim)
	sim.world.player.classFile = "HUNTER"
	sim.world.player.className = "Hunter"
	sim:login()
	local window = open(sim)
	characterTab(sim, window)
	local editor = window.editor

	setText(sim, window, "heal pet")
	sim:input(function()
		editor:RefreshCompletions()
	end)
	check(editor.popup:IsShown(), "plain words did not open the completion list")
	local recipe
	for _, item in ipairs(editor.completion.items) do
		if item.label == "Heal the pet" then
			recipe = item
			break
		end
	end
	check(recipe, "the Heal the pet recipe was not offered")
	equal(recipe.kind, "recipe", "a recipe has its own kind")
	equal(recipe.detail, "Recipe", "a recipe reads as a recipe")
	check(recipe.insert:find("Mend Pet", 1, true) ~= nil, "the recipe did not resolve its spell name")
	check(recipe.insert:find("%s", 1, true) == nil, "the recipe left its spell placeholder")

	local enter = editor.edit:GetScript("OnEnterPressed")
	check(enter and enter(editor.edit), "Enter did not insert the recipe")
	equal(textOf(window), recipe.insert, "the recipe did not replace the whole line")
	check(not editor.popup:IsShown(), "the popup stayed open after inserting a recipe")

	-- Another class's recipe is never offered, and a recipe whose spell this client does not know is skipped.
	setText(sim, window, "polymorph")
	sim:input(function()
		editor:RefreshCompletions()
	end)
	for _, item in ipairs(editor.completion.items) do
		check(item.kind ~= "recipe", "a Mage recipe was offered to a Hunter")
	end

	sim.world.player.classFile = "DEATHKNIGHT"
	sim.world.player.className = "Death Knight"
	sim:input(function()
		sim.events.fire("SPELLS_CHANGED")
	end)
	setText(sim, window, "death grip")
	sim:input(function()
		editor:RefreshCompletions()
	end)
	for _, item in ipairs(editor.completion.items) do
		check(item.kind ~= "recipe", "a recipe with an unknown spell was still offered")
	end
end)

scenario("the Recipes popup lists class recipes, greys unlearned spells and imports through the window", function(sim)
	world.install(sim)
	sim.world.player.classFile = "HUNTER"
	sim.world.player.className = "Hunter"
	sim:login()
	local window = open(sim)
	characterTab(sim, window)
	local panel = window.recipesPanel
	check(panel, "the window did not build the Recipes popup")
	check(not panel:IsShown(), "the Recipes popup is shown before it is asked for")

	sim:click(window.recipesButton)
	sim:advance(0.1)
	check(panel:IsShown(), "Recipes did not open the popup")
	equal(panel.heading:GetText(), "Hunter recipes", "the heading does not name the player's class")

	local function recipeRow(title)
		local found
		panel.scrollBox:ForEachFrame(function(row)
			if row:IsShown() and row.state and row.Title:GetText() == title then
				found = row
			end
		end)
		return found
	end

	equal(#panel.states, 8, "the list does not hold the three general and five Hunter recipes")
	local general, hunter = 0, 0
	for _, state in ipairs(panel.states) do
		if state.recipe.class == nil then
			general = general + 1
		else
			hunter = hunter + 1
			equal(state.recipe.class, "HUNTER", "another class's recipe was listed")
		end
	end
	equal(general, 3, "the general recipes are not listed")
	equal(hunter, 5, "the Hunter recipes are not listed")

	-- The last Hunter recipe is the unlearned one, so scroll it into view before reading its row.
	panel.scrollBox:ScrollToElementDataIndex(8)
	sim:advance(0.1)
	local trap = recipeRow("Trap your mouseover")
	check(trap, "the unlearned Hunter recipe is missing")
	check(not trap.state.available, "the unlearned recipe is available")
	equal(trap.Note:GetText(), "Learn at level 20", "the client's learn level is not shown")

	local pet = recipeRow("Send the pet")
	check(pet, "the pet recipe is missing")
	sim:click(pet)
	check(panel.selected == pet.state, "clicking a recipe did not select it")
	-- Every laid-out row is drawn by its own FontString; one string with a newline would draw only its first line.
	local texts = {}
	for _, row in ipairs(panel.previewRows) do
		if row:IsShown() then
			texts[#texts + 1] = row:GetText()
		end
	end
	local preview = table.concat(texts, "\n")
	check(preview:find("/petattack", 1, true) ~= nil, "the preview does not show the whole macro")
	check(preview:find("\n/petattack", 1, true) ~= nil, "a real macro line starts at the preview's left edge")
	equal(#texts * panel.lineHeight, panel.previewChild:GetHeight(), "the scroll child does not hold every preview row")
	check(panel.importButton:IsEnabled(), "Import is disabled for an available recipe")

	local before = select(2, sim.G.GetNumMacros())
	sim:click(panel.importButton)
	sim:advance(0.2)
	check(not panel:IsShown(), "Import left the Recipes popup open")
	check(window.picker:IsShown(), "Import did not open the icon picker")
	check(select(2, sim.G.GetNumMacros()) == before + 1, "Import did not create a character macro")
	-- The client inserts a new macro in name order, so the created index comes from the store, not from the count it
	-- started at: "New macro" sorts before the fixture's "Trap".
	local actual = sim.G.GetMacroIndexByName("New macro")
	check(actual ~= nil and actual ~= 0, "Import did not create the recipe macro")
	equal(
		select(3, sim.G.GetMacroInfo(actual)),
		"#showtooltip\n/petattack [@mouseover,harm,nodead][]",
		"Import did not write the recipe body"
	)

	-- Recipes returns from the picker and leaves the list where it was.
	sim:click(window.recipesButton)
	sim:advance(0.1)
	check(panel:IsShown(), "Recipes did not reopen")
	check(not window.picker:IsShown(), "Recipes left the picker open")

	-- Learning the spell turns the greyed row into a usable one on the client's SPELLS_CHANGED.
	sim.spellKnown[1499] = true
	sim:input(function()
		sim.events.fire("SPELLS_CHANGED")
	end)
	panel.scrollBox:ScrollToElementDataIndex(8)
	sim:advance(0.1)
	trap = recipeRow("Trap your mouseover")
	check(trap.state.available, "the learned recipe is still unavailable after SPELLS_CHANGED")
	equal(trap.Note:GetText(), "", "the learned recipe kept its level hint")
	sim:click(trap)
	check(panel.importButton:IsEnabled(), "Import is disabled after the spell is learned")

	-- Unknown spell information stays explicit and turns Import off.
	sim.spellNameHidden[1499] = true
	sim:input(function()
		sim.events.fire("SPELLS_CHANGED")
	end)
	panel.scrollBox:ScrollToElementDataIndex(8)
	sim:advance(0.1)
	trap = recipeRow("Trap your mouseover")
	check(not trap.state.available, "a recipe with no spell name is available")
	check(not panel.importButton:IsEnabled(), "Import is enabled without a rendered body")
	equal(
		panel.status:GetText(),
		"This recipe needs a spell this client does not know.",
		"the popup does not explain the unknown spell"
	)

	-- Combat leaves the list readable and Import off.
	sim.spellNameHidden[1499] = nil
	sim:input(function()
		sim.events.fire("SPELLS_CHANGED")
	end)
	sim:enterCombat()
	check(panel:IsShown(), "combat closed the Recipes popup")
	check(not panel.importButton:IsEnabled(), "Import is enabled in combat")
	equal(
		panel.status:GetText(),
		"A macro can't be created, changed or deleted in combat.",
		"combat does not explain why Import is off"
	)
	sim:leaveCombat()
	check(panel.importButton:IsEnabled(), "Import is still off after combat")
end)

scenario("a macro over the limit offers a shorter rewrite, previews it and applies it", function(sim)
	local window = openNamed(sim)
	characterTab(sim, window)
	local line = "/spell    [harm, nodead]   Arcane Shot; [harm] Arcane Shot"
	local long = table.concat({ line, line, line, line, line }, "\n")
	local expected = table.concat({
		"/cast [harm,nodead] Arcane Shot;[harm] Arcane Shot",
		"/cast [harm,nodead] Arcane Shot;[harm] Arcane Shot",
		"/cast [harm,nodead] Arcane Shot;[harm] Arcane Shot",
		"/cast [harm,nodead] Arcane Shot;[harm] Arcane Shot",
		"/cast [harm,nodead] Arcane Shot;[harm] Arcane Shot",
	}, "\n")
	check(#long > 255, "the sample macro is not over the limit")

	setText(sim, window, long, true)
	check(window.editor.shorten:IsShown(), "an over-limit macro does not offer Shorten")
	check(window.editor.shortenText == expected, "Shorten did not keep the lossless rewrite")

	sim:click(window.editor.shorten)
	sim:advance(0.1)
	local panel = window.shortenPanel
	check(panel:IsShown(), "Shorten did not open the preview")
	check(panel.diff:GetText():find("-" .. line, 1, true) ~= nil, "the preview does not show the old line")
	check(
		panel.diff:GetText():find("+/cast [harm,nodead] Arcane Shot;[harm] Arcane Shot", 1, true) ~= nil,
		"the preview does not show the new line"
	)
	check(panel.status:GetText():find("now 254/255", 1, true) ~= nil, "the preview does not count the new length")

	sim:click(panel.cancelButton)
	sim:advance(0.1)
	check(not panel:IsShown(), "Cancel left the preview open")
	equal(textOf(window), long, "Cancel changed the editor")

	sim:click(window.editor.shorten)
	sim:advance(0.1)
	sim:click(panel.applyButton)
	sim:advance(0.1)
	check(not panel:IsShown(), "Apply left the preview open")
	equal(textOf(window), expected, "Apply did not put the rewrite in the editor")
	check(not window.editor.shorten:IsShown(), "Shorten is still offered after the rewrite")
	check(window.saveButton:IsEnabled(), "the rewrite did not mark the macro dirty")

	sim:click(window.saveButton)
	sim:advance(0.1)
	equal(select(3, sim.G.GetMacroInfo(121)), expected, "Save did not keep the shortened macro")
end)

scenario("a body over the limit is refused and kept as a draft", function(sim)
	local window = openNamed(sim)
	characterTab(sim, window)
	local original = "#showtooltip\n/cast [@mouseover,harm,nodead][] Arcane Shot"
	local long = string.rep("/cast Arcane Shot\n", 16)
	check(#long > 255, "the sample body is not over the limit")

	setText(sim, window, long, true)
	check(window.saveButton:IsEnabled(), "Save is disabled with an over-limit edit")
	sim:click(window.saveButton)
	sim:advance(0.1)
	equal(select(3, sim.G.GetMacroInfo(121)), original, "Save wrote a body over the limit")
	check(
		window.editor.problem:GetText():find("Nothing was saved", 1, true) ~= nil,
		"the refused write is not in the status line"
	)
	check(window.saveButton:IsEnabled(), "Save stayed disabled after it refused the write")

	-- Switching tabs saves too, so the same refusal applies and the edit stays a draft on this macro.
	sim:click(window.Tabs[1])
	sim:advance(0.1)
	equal(select(3, sim.G.GetMacroInfo(121)), original, "switching tabs wrote a body over the limit")
	sim:click(window.Tabs[2])
	sim:advance(0.1)
	equal(textOf(window), long, "the refused edit did not come back as a draft")
	check(window.saveButton:IsEnabled(), "the draft is not marked dirty")
end)

scenario("Save, Cancel, New, Rename and Delete", function(sim)
	local window = openNamed(sim)
	characterTab(sim, window)

	setText(sim, window, "/cast Wing Clip", true)
	check(window.saveButton:IsEnabled(), "Save is disabled with unsaved edits")
	sim:click(window.saveButton)
	sim:advance(0.1)
	check(select(3, sim.G.GetMacroInfo(121)) == "/cast Wing Clip", "Save did not write the body")
	check(not window.saveButton:IsEnabled(), "Save stayed enabled after saving")

	setText(sim, window, "/cast Ignored", true)
	sim:click(window.cancelButton)
	sim:advance(0.1)
	check(textOf(window) == "/cast Wing Clip", "Cancel did not revert the editor")

	setText(sim, window, "/cast Hide Save", true)
	sim:hover(window.saveButton)
	check(sim.G.GameTooltip:IsOwned(window.saveButton), "hovering Save does not own the tooltip")
	equal(
		sim.G.GameTooltip:GetLeftLine(1):GetText(),
		"Saves your edits now. Closing the window also saves them out of combat.",
		"Save tooltip does not explain save-on-close"
	)
	sim:hover(window.cancelButton)
	check(sim.G.GameTooltip:IsOwned(window.cancelButton), "hovering Cancel does not own the tooltip")
	equal(
		sim.G.GameTooltip:GetLeftLine(1):GetText(),
		"Discards your unsaved edits. Closing the window or pressing Escape saves them instead.",
		"Cancel tooltip does not contrast Cancel with closing"
	)
	sim:hover(sim.G.MacroFrame.CloseButton)
	check(sim.G.GameTooltip:IsOwned(sim.G.MacroFrame.CloseButton), "hovering paired X does not own the tooltip")
	equal(
		sim.G.GameTooltip:GetLeftLine(1):GetText(),
		"Closes the window. Edits are saved out of combat; use Cancel to discard them.",
		"paired close tooltip does not state save-on-close"
	)
	clickWindowClose(sim, window)
	sim:advance(0.2)
	check(not sim.G.GameTooltip:IsShown(), "closing left the close button tooltip visible")
	check(select(3, sim.G.GetMacroInfo(121)) == "/cast Hide Save", "hiding the window did not save the edit")
	window = open(sim)
	characterTab(sim, window)
	check(textOf(window) == "/cast Hide Save", "the saved edit did not come back with the window")

	setText(sim, window, "/cast Escape Save", true)
	pressEscape(sim)
	check(select(3, sim.G.GetMacroInfo(121)) == "/cast Escape Save", "Escape did not save the edit")
	window = open(sim)
	characterTab(sim, window)
	check(textOf(window) == "/cast Escape Save", "the Escape-saved edit did not come back")
	sim:expectNoGamepadTaint(ADDON)

	local before = select(2, sim.G.GetNumMacros())
	sim:click(window.newButton)
	sim:advance(0.2)
	check(window.picker:IsShown(), "New did not open the icon picker")
	check(window.header.rename:GetText() == "Back to code", "Rename does not read Back to code while picking")
	typeName(sim, window, "Fresh")
	sim:click(window.saveButton)
	sim:advance(0.2)
	check(select(2, sim.G.GetNumMacros()) == before + 1, "New did not create a character macro")
	check(window.header.name:GetText() == "Fresh", "New did not select the created macro")
	check(select(1, sim.G.GetMacroInfo(sim.G.GetMacroIndexByName("Fresh"))) == "Fresh", "New did not name the macro")

	sim:click(window.header.rename)
	sim:advance(0.2)
	check(not window.picker:IsShown(), "Back to code did not close the picker")

	sim:click(window.header.rename)
	sim:advance(0.2)
	check(window.picker:IsShown(), "Rename did not open the picker")
	typeName(sim, window, "Renamed")
	sim:click(window.saveButton)
	sim:advance(0.2)
	check(window.header.name:GetText() == "Renamed", "Rename did not rename the macro")
	check(
		select(1, sim.G.GetMacroInfo(sim.G.GetMacroIndexByName("Renamed"))) == "Renamed",
		"the rename was not written"
	)

	sim:hover(window.deleteButton)
	check(sim.G.GameTooltip:IsOwned(window.deleteButton), "hovering Delete does not own the tooltip")
	sim:click(window.deleteButton)
	sim:advance(0.05)
	check(window.deleteButton:GetText() == "Confirm", "the first Delete click did not ask for a second")
	check(
		sim.G.GameTooltip:GetLeftLine(1):GetText() == "Click again to delete",
		"the owned Delete tooltip still says the macro goes on the first click"
	)
	sim:click(window.deleteButton)
	sim:advance(0.2)
	check(select(2, sim.G.GetNumMacros()) == before, "the second Delete click did not delete the macro")
	check(not window.picker:IsShown(), "the picker is open after deleting")
end)

scenario("renaming across another macro keeps Save on the renamed macro", function(sim)
	world.install(sim)
	sim:login()
	sim:input(function()
		sim.G.CreateMacro("Zulu", 134400, "/cast Zulu", true)
		sim.events.fire("UPDATE_MACROS")
	end)
	local window = open(sim)
	characterTab(sim, window)
	sim:click(rowNamed(window, "Zulu"))
	sim:advance(0.05)

	-- Zulu sorts last; Aaa sorts first, so the client moves the macro and returns the new index.
	sim:click(window.header.rename)
	sim:advance(0.1)
	typeName(sim, window, "Aaa")
	sim:click(window.saveButton)
	sim:advance(0.1)
	equal(window.header.name:GetText(), "Aaa", "the header left the renamed macro")
	equal(textOf(window), "/cast Zulu", "the editor left the renamed macro")

	setText(sim, window, "/cast Aaa Two", true)
	sim:click(window.saveButton)
	sim:advance(0.1)
	equal(
		select(3, sim.G.GetMacroInfo(sim.G.GetMacroIndexByName("Aaa"))),
		"/cast Aaa Two",
		"Save did not write the renamed macro"
	)
	equal(
		select(3, sim.G.GetMacroInfo(sim.G.GetMacroIndexByName("Trap"))),
		"/cast Freezing Trap",
		"Save overwrote the macro that moved into the old index"
	)
	equal(window.header.name:GetText(), "Aaa", "the header moved again after the second Save")

	-- An edit the client does not answer with a live index is a refused write, never a success on the old index.
	sim.G.EditMacro = function()
		return nil
	end
	setText(sim, window, "/cast Refused", true)
	sim:click(window.saveButton)
	sim:advance(0.1)
	equal(window.header.name:GetText(), "Aaa", "a refused edit moved the selection")
	equal(
		select(3, sim.G.GetMacroInfo(sim.G.GetMacroIndexByName("Aaa"))),
		"/cast Aaa Two",
		"a refused edit changed the macro"
	)
end)

scenario("clicking a row while a rename is pending keeps the clicked macro", function(sim)
	world.install(sim)
	sim:login()
	sim:input(function()
		sim.G.CreateMacro("Zulu", 134400, "/cast Zulu", true)
		sim.events.fire("UPDATE_MACROS")
	end)
	local window = open(sim)
	characterTab(sim, window)
	sim:click(rowNamed(window, "Zulu"))
	sim:advance(0.05)

	-- Rename Zulu to Aaa with an edited body, then click Trap without pressing Save. Leaving Zulu saves the edit and
	-- moves it from the end of the list to the front, so the clicked row's old index now points at Pet.
	setText(sim, window, "/cast Zulu Two", true)
	sim:click(window.header.rename)
	sim:advance(0.1)
	typeName(sim, window, "Aaa")
	sim:click(rowNamed(window, "Trap"))
	sim:advance(0.1)
	equal(window.header.name:GetText(), "Trap", "clicking a row selected the macro that moved into its index")
	equal(textOf(window), "/cast Freezing Trap", "the editor did not load the clicked macro")
	equal(
		select(3, sim.G.GetMacroInfo(sim.G.GetMacroIndexByName("Aaa"))),
		"/cast Zulu Two",
		"leaving the row did not save the pending rename"
	)
end)

scenario("Import checks pasted text, creates the macro and opens the picker", function(sim)
	local window = openNamed(sim)
	characterTab(sim, window)
	local panel = window.importPanel
	check(panel, "the window did not build the Import box")
	check(not panel:IsShown(), "the Import box is shown before it is asked for")

	sim:click(window.importButton)
	sim:advance(0.1)
	check(panel:IsShown(), "Import did not open the box")
	equal(panel.status:GetText(), "Paste a macro to import.", "an empty box says what to do")
	for _, line in ipairs({ panel.status, panel.length }) do
		check(line:GetTop() <= panel.inset:GetBottom(), "the status line sits over the pasted text")
	end
	check(not panel.importButton:IsEnabled(), "Import is enabled with nothing pasted")

	paste(sim, panel, "I like pets and healing")
	equal(panel.status:GetText(), "Not a macro: no line starts with / or #.", "prose is refused")
	check(not panel.importButton:IsEnabled(), "Import is enabled for prose")

	paste(sim, panel, "!MySlot:AAAABBBBCCCC")
	equal(panel.status:GetText(), "This is a MySlot export, not a macro.", "a MySlot export is named")
	check(not panel.importButton:IsEnabled(), "Import is enabled for a MySlot export")

	paste(sim, panel, string.rep("/cast Arcane Shot\n", 20))
	check(
		panel.status:GetText():find("the limit is 255", 1, true) ~= nil,
		"text over the limit does not show its problem before saving"
	)
	check(not panel.importButton:IsEnabled(), "Import is enabled over the limit")

	-- The counter measures the body the macro store will take, so Windows line endings cost nothing: 14 lines are
	-- 266 bytes on the clipboard but a 252-character macro.
	paste(sim, panel, string.rep("/cast Arcane Shot\r\n", 14))
	equal(panel.length:GetText(), "252/255", "the counter measures the normalized body")
	equal(panel.status:GetText(), "Ready to import.", "a body that fits after normalization is ready")
	check(panel.importButton:IsEnabled(), "Import is disabled for a body that fits after normalization")

	paste(sim, panel, "/cast Arcane Shot\n/startattack")
	equal(panel.status:GetText(), "Ready to import.", "a checked macro is ready")
	check(panel.importButton:IsEnabled(), "Import is disabled for a checked macro")
	equal(panel.length:GetText(), "30/255", "the box counts the pasted characters")

	local before = select(2, sim.G.GetNumMacros())
	sim:click(panel.importButton)
	sim:advance(0.2)
	check(not panel:IsShown(), "Import left the box open")
	check(window.picker:IsShown(), "Import did not open the picker for the name and icon")
	check(select(2, sim.G.GetNumMacros()) == before + 1, "Import did not create a character macro")
	local actual = sim.G.GetMacroIndexByName("New macro")
	equal(
		select(3, sim.G.GetMacroInfo(actual)),
		"/cast Arcane Shot\n/startattack",
		"Import did not keep the pasted body"
	)
	equal(window.header.nameEdit:GetText(), "New macro", "the picker did not start on a free name")

	typeName(sim, window, "Imported")
	sim:click(window.saveButton)
	sim:advance(0.2)
	equal(window.header.name:GetText(), "Imported", "the imported macro did not take the chosen name")
	equal(
		select(1, sim.G.GetMacroInfo(sim.G.GetMacroIndexByName("Imported"))),
		"Imported",
		"the chosen name was not written"
	)

	-- Cancel closes the box without writing anything.
	sim:click(window.importButton)
	sim:advance(0.1)
	paste(sim, panel, "/cast Wing Clip")
	sim:click(panel.cancelButton)
	sim:advance(0.1)
	check(not panel:IsShown(), "Cancel left the Import box open")
	equal(select(2, sim.G.GetNumMacros()), before + 1, "Cancel imported a macro")
end)

scenario("the icon picker previews, searches and keeps a pick through Save", function(sim)
	local window = openNamed(sim)
	characterTab(sim, window)
	sim:click(window.header.iconButton)
	sim:advance(0.2)
	check(window.picker:IsShown(), "clicking the header icon did not open the picker")
	check(not window.editorSurface:IsShown(), "the code surface stayed shown behind the picker")
	equal(window.header.rename:GetText(), "Back to code", "Rename does not become Back to code")

	-- From this macro starts with Automatic, then the icons of what the macro casts, in order.
	local fromMacro = window.picker.sections[1]
	equal(fromMacro.title, "From this macro", "the first section is not From this macro")
	equal(fromMacro.icons[1].icon, 134400, "Automatic is not the first icon")
	equal(fromMacro.icons[2].icon, 132204, "the first cast's icon is not second")

	-- Automatic names the action the client would run now, not a guess from the macro's first cast.
	window.picker:Pick(134400)
	sim:advance(0.1)
	check(
		window.picker.statusText:GetText():find("Arcane Shot", 1, true),
		"Automatic does not name the live #showtooltip action"
	)

	window.picker:Pick(132179)
	sim:advance(0.1)
	equal(window.header.icon:GetTexture(), 132179, "picking did not preview in the header")
	equal(selectedRow(window).Icon:GetTexture(), 132179, "picking did not preview in the list row")
	check(window.saveButton:IsEnabled(), "a picked icon does not enable Save")

	-- Escape leaves the picker and keeps the pick; Save writes it through the macro store.
	local escape = window.picker.searchBox:GetScript("OnEscapePressed")
	escape(window.picker.searchBox)
	sim:advance(0.1)
	check(not window.picker:IsShown(), "Escape did not leave the picker")
	check(window.editorSurface:IsShown(), "Escape did not bring the code surface back")
	equal(window.header.icon:GetTexture(), 132179, "Escape dropped the pending icon")
	sim:click(window.saveButton)
	sim:advance(0.1)
	equal(select(2, sim.G.GetMacroInfo(121)), 132179, "Save did not write the icon")

	-- Cancel restores the icon that was saved.
	sim:click(window.header.iconButton)
	sim:advance(0.2)
	window.picker:Pick(132212)
	sim:advance(0.1)
	sim:click(window.cancelButton)
	sim:advance(0.1)
	equal(window.header.icon:GetTexture(), 132179, "Cancel did not restore the saved icon")
	equal(select(2, sim.G.GetMacroInfo(121)), 132179, "Cancel wrote the pending icon")

	-- Search puts the player's own spells first, then every icon whose file name matches.
	sim:click(window.header.iconButton)
	sim:advance(0.2)
	window.picker.searchBox:SetText("pet")
	sim:advance(0.1)
	local spells, matches = unpack(window.picker.sections)
	equal(spells.title, "Your spells", "search does not start with Your spells")
	equal(spells.icons[1].label, "Mend Pet", "Mend Pet is not the first search result")
	equal(matches.title, "All icons", "search does not follow with All icons")
	check(#matches.note > 0, "the icon matches have no count")
	equal(matches.icons[1].icon, [[INTERFACE\ICONS\Ability_Hunter_Pet_Wolf]], "the file-name match is not listed")
	sim:click(window.header.rename)
	sim:advance(0.1)
	sim:click(window.cancelButton)
	sim:advance(0.1)
end)

scenario("a question mark macro keeps its stored icon through save, rename and restore", function(sim)
	local window = openNamed(sim)
	local original = "#showtooltip\n/castsequence Hunter's Mark, Arcane Shot"
	sim.G.EditMacro(121, nil, 134400, original)
	characterTab(sim, window)
	local function stored()
		return sim.G.C_Macro.GetSelectedMacroIcon(121)
	end
	check(select(2, sim.G.GetMacroInfo(121)) == world.SHOWN_ICON, "the client does not show the cast's icon")

	setText(sim, window, original .. "\n/petattack", true)
	sim:click(window.saveButton)
	sim:advance(0.1)
	equal(stored(), 134400, "saving the body fixed the shown icon to the macro")

	-- Opening the picker and leaving it picks nothing.
	sim:click(window.header.iconButton)
	sim:advance(0.2)
	sim:click(window.header.rename)
	sim:advance(0.1)
	check(not window.saveButton:IsEnabled(), "opening the picker alone offers a save")

	sim:click(window.header.rename)
	sim:advance(0.2)
	typeName(sim, window, "Aimed")
	sim:click(window.saveButton)
	sim:advance(0.2)
	equal(sim.G.GetMacroInfo(121), "Aimed", "the rename was not written")
	equal(stored(), 134400, "a rename fixed the shown icon to the macro")

	local snapshots = 0
	for _, record in pairs(sim.G.MacroAssistForeverDB.history) do
		for _, snapshot in ipairs(record.entries) do
			snapshots = snapshots + 1
			equal(snapshot.icon, 134400, "History kept the shown icon")
		end
	end
	check(snapshots > 0, "History has no snapshot of the saves")

	sim:click(window.historyButton)
	sim:advance(0.1)
	local entry = historyRows(window)[#historyRows(window)]
	check(entry, "History lists no snapshot of the saves")
	sim:click(entry)
	sim:advance(0.1)
	sim:click(window.history.restoreButton)
	sim:advance(0.1)
	equal(stored(), 134400, "Restore fixed the shown icon to the macro")
	sim:click(window.history.CloseButton)
	sim:advance(0.1)
end)

scenario("the picker's filter menu filters on the controller interface without blocked calls", function(sim)
	world.install(sim)
	sim:login()
	sim:setGamepad(true)
	local window = open(sim)
	sim:click(window.header.iconButton)
	sim:advance(0.2)
	sim:input(function()
		window.picker.dropdown:OnMouseDown_Intrinsic()
	end)
	sim:advance(0.2)
	local menu = sim.G.ForeverCoreContextMenu
	check(menu and menu:IsShown(), "the filter did not open the suite's menu")
	local choice
	for _, row in ipairs(menu.rows) do
		if row:IsShown() and row:GetText() == "Spellbook" then
			choice = row
		end
	end
	check(choice, "the menu does not offer Spellbook")
	sim:input(function()
		choice:GetScript("OnClick")(choice)
	end)
	sim:advance(0.2)
	equal(window.picker.show, "spellbook", "choosing Spellbook did not filter the picker")
	clickWindowClose(sim, window)
	sim:advance(0.2)
	sim:gamepadNavigate()
	sim:bindingSetChange()
	sim:expectNoGamepadTaint(ADDON)
end)

scenario("the picker lists the loose icons then the shipped client list", function(sim)
	world.install(sim)
	sim.G.GetLooseMacroIcons = function(into)
		into[#into + 1] = "loose_spell"
	end
	sim.G.GetLooseMacroItemIcons = function(into)
		into[#into + 1] = "loose_item"
	end
	-- The client's macro icon list is fixed per build, so the addon ships it instead of making the client build it,
	-- which freezes the game for seconds (#403).
	local called = {}
	for _, name in ipairs({ "GetMacroIcons", "GetMacroItemIcons" }) do
		sim.G[name] = function()
			called[#called + 1] = name
			error(name .. " builds the client's macro icon list for seconds (#403)")
		end
	end
	sim:login()
	local window = open(sim)
	sim:click(window.header.iconButton)
	sim:advance(0.2)
	equal(#called, 0, "the picker called " .. table.concat(called, ", "))
	local shipped = {}
	for line in io.lines("tools/data/icon_list.txt") do
		shipped[#shipped + 1] = tonumber(line)
	end
	local icons = window.picker.sections[#window.picker.sections].icons
	local function iconOf(entry)
		return type(entry) == "table" and entry.icon or entry
	end
	equal(#icons, 2 + #shipped, "the picker does not list the loose icons and the shipped list")
	equal(iconOf(icons[1]), [[INTERFACE\ICONS\loose_spell]], "the loose spell icon is not first")
	equal(iconOf(icons[2]), [[INTERFACE\ICONS\loose_item]], "the loose item icon is not second")
	for index, icon in ipairs(shipped) do
		equal(iconOf(icons[2 + index]), icon, "shipped icon " .. index .. " is not the client's")
	end
end)

scenario("history keeps a snapshot before a save and restores it", function(sim)
	local window = openNamed(sim)
	characterTab(sim, window)
	local original = "#showtooltip\n/cast [@mouseover,harm,nodead][] Arcane Shot"
	equal(textOf(window), original, "the Arcane macro starts as the fixture")

	sim:click(window.historyButton)
	sim:advance(0.1)
	check(window.history:IsShown(), "History did not open")
	equal(#historyRows(window), 0, "History lists a snapshot before any write")
	check(window.history.empty:IsShown(), "the empty History list has no message")
	sim:click(window.history.CloseButton)
	sim:advance(0.1)
	check(not window.history:IsShown(), "the History close button did not close it")

	setText(sim, window, "/cast Wing Clip", true)
	sim:click(window.saveButton)
	sim:advance(0.1)
	check(select(3, sim.G.GetMacroInfo(121)) == "/cast Wing Clip", "the save did not write the new body")

	sim:click(window.historyButton)
	sim:advance(0.1)
	local entry = historyEntry(window, "Line 1 changed")
	check(entry, "History does not describe the body the save replaced")
	equal(entry.Summary:GetText(), "Line 1 changed, -1 line", "History does not name the changed and removed line")
	check(entry.Time:GetText() ~= "", "the history entry shows no time")
	sim:click(entry)
	sim:advance(0.1)
	check(window.history.restoreButton:IsEnabled(), "Restore is not enabled for a selected snapshot")
	sim:click(window.history.restoreButton)
	sim:advance(0.1)
	equal(select(3, sim.G.GetMacroInfo(121)), original, "Restore did not write the snapshot body")
	equal(textOf(window), original, "the editor did not follow the restored body")
	sim:click(window.history.CloseButton)
	sim:advance(0.1)
end)

scenario("every identity surface shows the TOC's X-Forever-Icon", function(sim)
	world.install(sim)
	sim:login()
	local window = open(sim)
	local icon = sim.G.C_AddOns.GetAddOnMetadata(ADDON, "X-Forever-Icon")
	check(icon and icon ~= "", "the TOC declares no X-Forever-Icon")
	equal(window.PortraitContainer.portrait:GetTexture(), icon, "the macro window portrait is not the addon icon")

	sim:click(window.historyButton)
	sim:advance(0.1)
	equal(window.history.PortraitContainer.portrait:GetTexture(), icon, "the History portrait is not the addon icon")
	sim:click(window.history.CloseButton)
	sim:advance(0.1)
	clickWindowClose(sim, window)
	sim:advance(0.2)
end)

scenario("history rows say what changed against the newer text", function(sim)
	local window = openNamed(sim)
	characterTab(sim, window)

	-- One line changes and the line count stays the same.
	setText(sim, window, "#showtooltip\n/cast Wing Clip", true)
	sim:click(window.saveButton)
	sim:advance(0.1)
	sim:click(window.historyButton)
	sim:advance(0.1)
	local changed = historyEntry(window, "Line 2 changed")
	check(changed, "History does not name the line the save changed")
	equal(changed.Summary:GetText(), "Line 2 changed", "History uses another line description")
	sim:click(window.history.CloseButton)
	sim:advance(0.1)

	-- A line is added.
	setText(sim, window, "#showtooltip\n/cast Wing Clip\n/stopattack", true)
	sim:click(window.saveButton)
	sim:advance(0.1)
	sim:click(window.historyButton)
	sim:advance(0.1)
	local added = historyEntry(window, "+1 line")
	check(added, "History does not say the save added a line")
	equal(added.Summary:GetText(), "+1 line", "History uses another added-line description")
	sim:click(window.history.CloseButton)
	sim:advance(0.1)

	-- The rename is described against the live name.
	sim:click(window.header.rename)
	sim:advance(0.2)
	typeName(sim, window, "Arcane Shot")
	sim:click(window.saveButton)
	sim:advance(0.2)
	sim:click(window.historyButton)
	sim:advance(0.1)
	local renamed = historyEntry(window, "Renamed to Arcane Shot")
	check(renamed, "History does not say the macro was renamed")
	check(
		renamed.Summary:GetText():sub(1, #"Renamed to Arcane Shot") == "Renamed to Arcane Shot",
		"History uses another rename description"
	)
	sim:click(window.history.CloseButton)
	sim:advance(0.1)
end)

scenario("a deleted macro stays restorable from History", function(sim)
	local window = openNamed(sim)
	characterTab(sim, window)
	sim:click(rowNamed(window, "Trap"))
	sim:advance(0.1)
	equal(selectedRow(window).Name:GetText(), "Trap", "Trap is not selected")
	local before = select(2, sim.G.GetNumMacros())
	sim:click(window.deleteButton)
	sim:advance(0.05)
	sim:click(window.deleteButton)
	sim:advance(0.2)
	equal(select(2, sim.G.GetNumMacros()), before - 1, "Delete did not remove Trap")

	-- Open History from the other tab, so the restore has to bring its own tab and selection back with it.
	sim:click(window.Tabs[1])
	sim:advance(0.1)
	sim:click(window.historyButton)
	sim:advance(0.1)
	local deleted
	for _, row in ipairs(historyRows(window)) do
		if not row.Time:IsShown() and row.Summary:GetText() == "Deleted" then
			deleted = row
		end
	end
	check(deleted, "History has no Deleted section")
	local entry = historyEntry(window, "Trap: Freezing Trap")
	check(entry, "the deleted macro is not listed with its last body")
	sim:click(entry)
	sim:advance(0.1)
	sim:click(window.history.restoreButton)
	sim:advance(0.1)
	equal(select(2, sim.G.GetNumMacros()), before, "Restore did not recreate the deleted macro")
	check(select(1, sim.G.GetMacroInfo(sim.G.GetMacroIndexByName("Trap"))) == "Trap", "Restore created the wrong macro")
	check(window.Tabs[2].SelectedTexture:IsShown(), "Restore did not switch to the deleted macro's tab")
	equal(window.header.meta:GetText(), "Character macro, not on a bar", "the header still names the other tab")
	equal(selectedRow(window).Name:GetText(), "Trap", "Restore did not select the macro it brought back")
	sim:click(window.history.CloseButton)
	sim:advance(0.1)
	check(rowNamed(window, "Trap"), "the restored macro is not in the list")
end)

scenario("a refused history restore leaves the macro, draft and history alone", function(sim)
	local window = openNamed(sim)
	characterTab(sim, window)
	-- Fill the per-macro history to its limit, so a refused write must restore the evicted oldest snapshot too.
	for index = 1, 21 do
		setText(sim, window, "/cast Wing Clip " .. index, true)
		sim:click(window.saveButton)
		sim:advance(0.02)
	end
	local name = window.header.name:GetText()
	local record = sim.G.MacroAssistForeverDB.history[name]
	local entries = #record.entries
	local oldest = record.entries[entries]
	local live = select(3, sim.G.GetMacroInfo(sim.G.GetMacroIndexByName(name)))
	equal(entries, 20, "the history limit did not keep the full record")
	setText(sim, window, "/cast Draft", true)
	sim:click(window.historyButton)
	sim:advance(0.1)
	local entry = historyEntry(window, "Line 1 changed")
	check(entry, "History has no snapshot to restore")
	sim:click(entry)
	sim:advance(0.1)
	check(window.history.restoreButton:IsEnabled(), "Restore is not enabled for the chosen snapshot")

	sim.G.EditMacro = function()
		return nil
	end
	sim:click(window.history.restoreButton)
	sim:advance(0.1)
	equal(textOf(window), "/cast Draft", "a refused restore discarded the draft")
	check(window.saveButton:IsEnabled(), "a refused restore cleared the dirty state")
	equal(select(3, sim.G.GetMacroInfo(sim.G.GetMacroIndexByName(name))), live, "a refused restore changed the macro")
	local after = sim.G.MacroAssistForeverDB.history[name].entries
	equal(#after, entries, "a refused restore changed the history length")
	equal(after[#after], oldest, "a refused restore dropped the oldest history entry")
	equal(window.header.name:GetText(), name, "a refused restore moved the selection")
end)

scenario("history restore is off in combat", function(sim)
	local window = openNamed(sim)
	characterTab(sim, window)
	setText(sim, window, "/cast Wing Clip", true)
	sim:click(window.saveButton)
	sim:advance(0.1)
	sim:click(window.historyButton)
	sim:advance(0.1)
	local entry = historyEntry(window, "Line 1 changed")
	check(entry, "History has no snapshot to restore")
	sim:click(entry)
	sim:advance(0.1)
	check(window.history.restoreButton:IsEnabled(), "Restore is not enabled out of combat")

	sim:enterCombat()
	sim:advance(0.1)
	check(not window.history.restoreButton:IsEnabled(), "Restore is enabled in combat")
	check(window.history.combatText:IsShown(), "the History window does not say why Restore is off")
	check(
		window.history.combatText:GetText() == "Saving is disabled in combat.",
		"the History window uses another combat message"
	)
	sim:click(window.history.restoreButton)
	sim:advance(0.1)
	equal(select(3, sim.G.GetMacroInfo(121)), "/cast Wing Clip", "Restore wrote the macro in combat")

	sim:leaveCombat()
	sim:advance(0.1)
	check(window.history.restoreButton:IsEnabled(), "Restore did not come back after combat")
	sim:click(window.history.CloseButton)
	sim:advance(0.1)
end)

scenario("closing by our X and the editor's Escape, and reopening", function(sim)
	local window = openNamed(sim)
	clickWindowClose(sim, window)
	sim:advance(0.2)
	check(not window:IsShown(), "our close button did not hide our window")
	check(not sim.G.MacroFrame:IsShown(), "our close button did not close Blizzard's MacroFrame")
	check(sim.G.MacroFrame:GetAlpha() == 1, "MacroFrame stayed at alpha 0 after closing")
	sim:expectNoGamepadTaint(ADDON)

	window = open(sim)
	characterTab(sim, window)
	local editor = window.editor
	setText(sim, window, "/cast Arc")
	sim:input(function()
		editor:RefreshCompletions()
	end)
	local escape = editor.edit:GetScript("OnEscapePressed")
	check(escape(editor.edit), "Escape was not consumed by the popup")
	check(not editor.popup:IsShown(), "Escape did not close the completion popup")
	check(window:IsShown() and sim.G.MacroFrame:IsShown(), "the first Escape closed the window")
	editor.edit:SetFocus()
	escape(editor.edit)
	sim:advance(0.2)
	-- Hiding the paired panel from addon code would run the panel manager under our taint, so the editor only lets go.
	check(not editor.edit:HasFocus(), "the second Escape left the editor focused")
	check(window:IsShown() and sim.G.MacroFrame:IsShown(), "the editor's Escape closed the pair from addon code")
	sim:expectNoGamepadTaint(ADDON)

	window = open(sim)
	-- The client's own Escape path: CloseAllWindows closes the panel; our OnHide hook then hides our window.
	sim:input(function()
		sim.G.CloseAllWindows()
	end)
	sim:advance(0.2)
	check(not sim.G.MacroFrame:IsShown(), "Escape's CloseAllWindows path did not close MacroFrame")
	check(not window:IsShown(), "our window stayed open after CloseAllWindows")
end)

scenario("in combat the window stays open and refuses every write", function(sim)
	local window = openNamed(sim)
	characterTab(sim, window)
	local editor = window.editor
	setText(sim, window, "/cast Wing Clip", true)
	sim:enterCombat()
	sim:advance(0.1)
	check(not window.saveButton:IsEnabled(), "Save is enabled in combat")
	check(not window.newButton:IsEnabled(), "New is enabled in combat")
	check(not window.importButton:IsEnabled(), "Import is enabled in combat")
	check(not window.deleteButton:IsEnabled(), "Delete is enabled in combat")
	check(not window.header.rename:IsEnabled(), "Rename is enabled in combat")
	check(editor.problem:GetText():find("Saving is disabled in combat", 1, true) ~= nil, "the status does not say why")
	sim:click(window.saveButton)
	sim:click(window.deleteButton)
	sim:advance(0.1)
	local body = select(3, sim.G.GetMacroInfo(121))
	check(body == "#showtooltip\n/cast [@mouseover,harm,nodead][] Arcane Shot", "combat wrote the body")
	check(select(2, sim.G.GetNumMacros()) == 5, "combat deleted a macro")
	sim:expectNoErrors(ADDON)
	sim:leaveCombat()
	sim:advance(0.1)
	check(window.saveButton:IsEnabled(), "Save did not come back after combat")
	sim:click(window.saveButton)
	sim:advance(0.1)
	check(select(3, sim.G.GetMacroInfo(121)) == "/cast Wing Clip", "the edit was not saved after combat")
end)

scenario("gamepad login keeps the native Warrior Stances flyout with the macro world", function(sim)
	world.install(sim)
	sim:setGamepad(true)
	sim:login()
	local flyout = sim.flyouts[269]
	check(flyout and #flyout.slots > 0, "the simulator has no native Warrior Stances flyout")
	local name, _, count, known = sim.G.GetFlyoutInfo(269)
	equal(name, flyout.name, "installing the macro world dropped a native flyout's name")
	equal(count, #flyout.slots, "installing the macro world dropped a native flyout's slot count")
	local predictedKnown = false
	for _, spellID in ipairs(flyout.slots) do
		predictedKnown = predictedKnown or sim.world.knownSpells[spellID] == true
	end
	equal(known, predictedKnown, "installing the macro world changed a native flyout's known flag")
	local slotID, _, slotKnown = sim.G.GetFlyoutSlotInfo(269, 1)
	equal(slotID, flyout.slots[1], "installing the macro world dropped a native flyout's first slot")
	equal(
		slotKnown,
		sim.world.knownSpells[flyout.slots[1]] == true,
		"installing the macro world changed a native flyout slot's known flag"
	)
	sim:expectNoErrors(ADDON)
	sim:expectNoGamepadTaint(ADDON)
end)

scenario("the gamepad interface walks the window on and off", function(sim)
	world.install(sim)
	sim:login()
	sim:setGamepad(true)
	local window = open(sim)
	local manager = sim.G.GamepadMode.FrameControlsManager
	local panel = sim.G.MacroFrame
	local function tracksMacroFrame()
		for _, frame in ipairs(manager.shownFrames) do
			if frame == panel then
				return true
			end
		end
		return false
	end
	check(tracksMacroFrame(), "the gamepad manager did not register MacroFrame")
	sim:gamepadNavigate()
	characterTab(sim, window)
	sim:gamepadNavigate()
	sim:click(rowNamed(window, "Mark"))
	sim:advance(0.1)
	check(selectedRow(window).Name:GetText() == "Mark", "a row did not become selected with the gamepad")
	sim:click(window.newButton)
	sim:advance(0.2)
	sim:click(window.header.rename)
	clickWindowClose(sim, window)
	sim:advance(0.2)
	check(panelClosed(sim), "the gamepad close button did not close both frames")
	check(not tracksMacroFrame(), "the gamepad manager retained the closed MacroFrame")
	check(manager.focusedFrame ~= panel, "the gamepad manager still focuses the closed MacroFrame")
	sim:gamepadNavigate()
	sim:bindingSetChange()
	sim:expectNoGamepadTaint(ADDON)
	window = open(sim)
	sim:gamepadNavigate()
	sim:expectNoGamepadTaint(ADDON)
	sim:setGamepad(false)
	sim:click(window.Tabs[1])
	sim:advance(0.1)
	check(selectedRow(window).Name:GetText() == "General One", "the mouse path stopped working after the gamepad")
	clickWindowClose(sim, window)
	sim:advance(0.2)
end)

scenario("the window moves off the Spellbook and opens where it was dropped", function(sim)
	world.install(sim)
	sim:login()
	local window = open(sim)
	equal(select(2, window:GetPoint(1)), sim.G.MacroFrame, "the window first sits over the macro panel")
	check(window:IsMovable(), "the window cannot be dragged")
	-- StartMoving follows the cursor in the client; the drop is where the frame then sits.
	sim:input(function()
		window:GetScript("OnDragStart")(window)
		window:ClearAllPoints()
		window:SetPoint("TOPLEFT", sim.G.UIParent, "TOPLEFT", 500, -200)
		window:GetScript("OnDragStop")(window)
	end)
	local position = sim:savedState().MacroAssistForeverDB.position
	check(type(position) == "table", "the dropped place was not saved")
	equal(position.x, 500, "the saved left edge")
	equal(position.y, -200, "the saved top edge")
	clickWindowClose(sim, window)
	sim:advance(0.2)
	window = open(sim)
	local x, y = select(4, window:GetPoint(1))
	equal(x, 500, "reopening keeps the dropped left edge")
	equal(y, -200, "reopening keeps the dropped top edge")
	clickWindowClose(sim, window)
	sim:advance(0.2)
end)

scenario("a saved window place is used after a reload", function(sim)
	world.install(sim)
	sim:login({ savedVariables = { MacroAssistForeverDB = { history = {}, position = { x = 420, y = -150 } } } })
	local window = open(sim)
	local point, relative, relativePoint, x, y = window:GetPoint(1)
	equal(point, "TOPLEFT", "the window's anchor point")
	equal(relative, sim.G.UIParent, "the window hangs off UIParent")
	equal(relativePoint, "TOPLEFT", "the window's anchor on UIParent")
	equal(x, 420, "the saved left edge after a reload")
	equal(y, -150, "the saved top edge after a reload")
	clickWindowClose(sim, window)
	sim:advance(0.2)
end)

scenario("an old saved file still opens the window", function(sim)
	world.install(sim)
	sim:login({ savedVariables = "tests/sim/fixtures/old_saved.lua" })
	local window = open(sim)
	check(sim:savedState().MacroAssistForeverDB.showLineNumbers == false, "the old saved setting was lost")
	check(window:IsShown(), "the window did not open from the old save file")
	equal(window:GetWidth(), 860, "an old save file opens the window at its own width")
	equal(window:GetHeight(), 500, "an old save file opens the window at its own height")
	characterTab(sim, window)
	check(#rows(window) == 5, "the old save file broke the character list")
	equal(listNames(window), "Arcane,FD,Mark,Pet,Trap", "an old save file lists macros in the game's order")
	clickWindowClose(sim, window)
	sim:advance(0.2)
end)

-- The grip's left drag: the client sizes the window from its bottom-right corner while the button is down. The
-- simulator has no StartSizing, so the drag is the size the window is set to between the press and the release.
local function dragGrip(sim, window, width, height)
	local grip = window.resizeGrip
	sim:input(function()
		grip:GetScript("OnMouseDown")(grip, "LeftButton")
		window:SetSize(width, height)
		grip:GetScript("OnMouseUp")(grip, "LeftButton")
	end)
	sim:advance(0.1)
end

scenario("the grip resizes the window, keeps the size and resets it", function(sim)
	world.install(sim)
	sim:login()
	local window = open(sim)
	-- The client's StartSizing has no simulator counterpart; our frame's own stand-in records the corner it sizes from.
	local sizedFrom
	window.StartSizing = function(_, point)
		sizedFrom = point
	end
	check(window:IsResizable(), "the window cannot be resized")
	local grip = window.resizeGrip
	check(grip and grip:IsVisible(), "the window has no resize grip")
	-- Like the game windows' grip, it shows its art at rest, not only on hover.
	local idle = grip:GetNormalTexture()
	check(idle and idle:IsVisible(), "the grip has no art until it is hovered")
	equal(idle:GetAtlas(), "uitools-icon-window-resize-over", "the grip rests on the set's dark state")
	local listHeight, editorWidth = window.listInset:GetHeight(), window.editorSurface:GetWidth()
	sim:input(function()
		grip:GetScript("OnEnter")(grip)
	end)
	check(
		sim.G.GameTooltip:IsShown() and tostring(sim.G.GameTooltipTextLeft1:GetText()):find("Right-click", 1, true),
		"the grip's tooltip does not say how to reset the size"
	)
	sim:input(function()
		grip:GetScript("OnLeave")(grip)
	end)

	dragGrip(sim, window, 1000, 620)
	equal(sizedFrom, "BOTTOMRIGHT", "the grip sizes from the bottom-right corner")
	equal(window:GetWidth(), 1000, "the dragged width")
	equal(window:GetHeight(), 620, "the dragged height")
	local size = sim:savedState().MacroAssistForeverDB.size
	equal(size.width, 1000, "the saved width")
	equal(size.height, 620, "the saved height")
	equal(window.listInset:GetHeight(), listHeight + 120, "the list did not grow with the window")
	equal(window.listInset:GetWidth(), 250, "the list changed width")
	equal(window.editorSurface:GetWidth(), editorWidth + 140, "the editor did not grow with the window")
	check(window.saveButton:GetRight() < grip:GetLeft(), "Save runs under the grip")

	-- The bounds: never smaller than the window's own layout, never past the screen less a margin, and a drag stops
	-- at the screen's bottom edge, so the grip stays on screen.
	local minWidth, minHeight, maxWidth, maxHeight = window:GetResizeBounds()
	equal(minWidth, 860, "the smallest width")
	equal(minHeight, 500, "the smallest height")
	equal(maxWidth, math.min(1366 - 60, math.floor(1366 - window:GetLeft())), "the largest width")
	equal(maxHeight, math.floor(window:GetTop()), "the largest height stops at the screen's bottom edge")
	check(maxHeight < 768 - 60, "the window's top is not below the screen's top margin")

	clickWindowClose(sim, window)
	sim:advance(0.2)
	window = open(sim)
	equal(window:GetWidth(), 1000, "reopening kept the width")
	equal(window:GetHeight(), 620, "reopening kept the height")

	sim:click(grip, "RightButton")
	equal(window:GetWidth(), 860, "a right-click did not reset the width")
	equal(window:GetHeight(), 500, "a right-click did not reset the height")
	equal(next(sim:savedState().MacroAssistForeverDB.size), nil, "the reset left a saved size")
	clickWindowClose(sim, window)
	sim:advance(0.2)
end)

scenario("a saved size is used after a reload and clamped to the screen", function(sim)
	world.install(sim)
	sim:login({ savedVariables = { MacroAssistForeverDB = { history = {}, size = { width = 1100, height = 640 } } } })
	local window = open(sim)
	equal(window:GetWidth(), 1100, "the saved width after a reload")
	equal(window:GetHeight(), 640, "the saved height after a reload")
	clickWindowClose(sim, window)
	sim:advance(0.2)
end)

scenario("an oversized or malformed saved size opens a window that fits", function(sim)
	world.install(sim)
	sim:login({ savedVariables = { MacroAssistForeverDB = { history = {}, size = { width = 5000, height = "tall" } } } })
	local window = open(sim)
	equal(window:GetWidth(), 1366 - 60, "an oversized width is clamped to the screen")
	equal(window:GetHeight(), 500, "a malformed height reads as the window's own")
	clickWindowClose(sim, window)
	sim:advance(0.2)
end)

-- The suite's context menu's row with this text, after a right-click opened it.
local function menuRow(sim, text)
	local menu = sim.G.ForeverCoreContextMenu
	check(menu and menu:IsShown(), "no menu is open")
	for _, row in ipairs(menu.rows) do
		if row:IsShown() and row:GetText() == text then
			return row
		end
	end
	error(("the menu has no %q entry"):format(text), 2)
end

local function choose(sim, text)
	local row = menuRow(sim, text)
	check(row:IsEnabled(), ("the menu's %q entry is disabled"):format(text))
	sim:input(function()
		row:GetScript("OnClick")(row)
	end)
	sim:advance(0.1)
end

local function rowMenu(sim, window, name)
	local row = rowNamed(window, name)
	check(row, ("the list does not show %s"):format(name))
	sim:click(row, "RightButton")
	sim:advance(0.1)
end

scenario("the row menu moves, hides, shows hidden and resets the list's order", function(sim)
	world.install(sim)
	sim:login()
	local window = open(sim)
	characterTab(sim, window)
	equal(listNames(window), "Arcane,FD,Mark,Pet,Trap", "the list starts in the game's order")
	local selected = selectedRow(window).Name:GetText()

	rowMenu(sim, window, "Trap")
	equal(selectedRow(window).Name:GetText(), selected, "a right-click changed the selection")
	check(not menuRow(sim, "Move down"):IsEnabled(), "the last macro offers Move down")
	choose(sim, "Move to top")
	equal(listNames(window), "Trap,Arcane,FD,Mark,Pet", "Move to top")
	rowMenu(sim, window, "Arcane")
	choose(sim, "Move down")
	equal(listNames(window), "Trap,FD,Arcane,Mark,Pet", "Move down")
	rowMenu(sim, window, "Arcane")
	choose(sim, "Move up")
	equal(listNames(window), "Trap,Arcane,FD,Mark,Pet", "Move up")
	rowMenu(sim, window, "Trap")
	choose(sim, "Move to bottom")
	equal(listNames(window), "Arcane,FD,Mark,Pet,Trap", "Move to bottom")
	rowMenu(sim, window, "Pet")
	choose(sim, "Move to top")

	-- Hiding the selected macro moves the editor to a macro the list shows.
	sim:click(rowNamed(window, "Mark"))
	rowMenu(sim, window, "Mark")
	choose(sim, "Hide")
	equal(listNames(window), "Pet,Arcane,FD,Trap", "Hide left the macro in the list")
	equal(window.header.name:GetText(), "Pet", "the editor stayed on the hidden macro")
	equal(selectedRow(window).Name:GetText(), "Pet", "the first shown macro is selected")
	-- A rename keeps the macro's place.
	sim:click(window.header.rename)
	sim:advance(0.1)
	typeName(sim, window, "Wolf")
	sim:click(window.saveButton)
	sim:advance(0.1)
	equal(listNames(window), "Wolf,Arcane,FD,Trap", "a rename lost the macro's place")

	rowMenu(sim, window, "Arcane")
	choose(sim, "Show hidden macros")
	equal(listNames(window), "Wolf,Arcane,FD,Mark,Trap", "Show hidden macros did not list the hidden one")
	local mark = rowNamed(window, "Mark")
	equal(mark:GetAlpha(), 0.5, "the hidden macro is not dimmed")
	check(mark.Summary:GetText():find("^Hidden") ~= nil, "the hidden macro's row does not say it is hidden")
	rowMenu(sim, window, "Mark")
	choose(sim, "Unhide")
	equal(rowNamed(window, "Mark"):GetAlpha(), 1, "the unhidden macro is still dimmed")
	rowMenu(sim, window, "Mark")
	choose(sim, "Show hidden macros")
	equal(listNames(window), "Wolf,Arcane,FD,Mark,Trap", "the unhidden macro is not back in its place")

	-- The General tab keeps its own order.
	sim:click(window.Tabs[1])
	sim:advance(0.1)
	equal(listNames(window), "General One,General Two", "the character tab's order reached the General tab")
	characterTab(sim, window)
	rowMenu(sim, window, "FD")
	choose(sim, "Reset order")
	equal(listNames(window), "Arcane,FD,Mark,Trap,Wolf", "Reset order did not put back the game's order")

	-- Moving and hiding write no macro, so they work in combat.
	sim:enterCombat()
	rowMenu(sim, window, "Wolf")
	choose(sim, "Move to top")
	equal(listNames(window), "Wolf,Arcane,FD,Mark,Trap", "a move in combat")
	rowMenu(sim, window, "Wolf")
	choose(sim, "Hide")
	equal(listNames(window), "Arcane,FD,Mark,Trap", "a hide in combat")
	sim:expectNoErrors(ADDON)
	sim:leaveCombat()
	clickWindowClose(sim, window)
	sim:advance(0.2)
	window = open(sim)
	equal(listNames(window), "Arcane,FD,Mark,Trap", "reopening lost the order and hidden set")
	clickWindowClose(sim, window)
	sim:advance(0.2)
end)

scenario("a tab with every macro hidden says how to show them", function(sim)
	world.install(sim)
	sim:login()
	local window = open(sim)
	for _, name in ipairs({ "General One", "General Two" }) do
		rowMenu(sim, window, name)
		choose(sim, "Hide")
	end
	equal(#rows(window), 0, "a hidden macro is still listed")
	check(window.empty:IsShown(), "the empty list says nothing")
	check(window.empty:GetText():find("Right-click", 1, true) ~= nil, "the empty list does not say how to show them")
	equal(window.header.name:GetText(), "No macro selected", "the editor stayed on a hidden macro")
	equal(textOf(window), "", "the editor still shows a hidden macro's text")
	sim:input(function()
		window.listInset:GetScript("OnMouseUp")(window.listInset, "RightButton")
	end)
	sim:advance(0.1)
	choose(sim, "Show hidden macros")
	equal(listNames(window), "General One,General Two", "the list's own menu did not show hidden macros")
	clickWindowClose(sim, window)
	sim:advance(0.2)
end)

scenario("/macroassist and the addon compartment toggle the window in combat and on the gamepad", function(sim)
	world.install(sim)
	sim:login()
	-- The packed addon carries ForeverCore, whose /fcore the client then credits to this addon's folder.
	local expected = ForeverCore.embedded() and { "/fcore", "/macroassist" } or { "/macroassist" }
	equal(table.concat(sim:slashCommands(ADDON), " "), table.concat(expected, " "), "the addon's slash commands")
	check(sim.G.SLASH_MACROASSISTFOREVER2 == nil, "the client's /ma is not registered by the addon")
	check(not sim.G[PLAYER], "the macro window was built at login")

	local function isWindowShown()
		local window = sim.G[PLAYER]
		return window and window:IsShown()
	end
	local function isOpen()
		return isWindowShown() and sim.G.MacroFrame ~= nil and sim.G.MacroFrame:IsShown()
	end
	local function isClosed()
		return sim.G.MacroFrame and not sim.G.MacroFrame:IsShown() and not isWindowShown()
	end

	-- A cold /macroassist builds our window by itself and never loads Blizzard_MacroUI, so nothing that addon defines
	-- is tainted. The X and the editor's own Escape both close it while it stands alone; the game's Escape is not ours
	-- to register.
	sim:slash("/macroassist")
	check(isWindowShown(), "a cold /macroassist did not open our window")
	check(sim.G.MacroFrame == nil, "a cold /macroassist created Blizzard's MacroFrame")
	check(sim.loader.loaded.Blizzard_MacroUI == nil, "a cold /macroassist loaded Blizzard_MacroUI")
	local standalone = sim.G[PLAYER]
	sim:click(standalone.CloseButton)
	sim:advance(0.2)
	check(not isWindowShown(), "our X did not close the standalone window")
	sim:slash("/macroassist")
	check(isWindowShown(), "a second cold /macroassist did not reopen our window")
	local standaloneEscape = standalone.editor.edit:GetScript("OnEscapePressed")
	check(standaloneEscape(standalone.editor.edit), "the editor's Escape was not consumed")
	sim:advance(0.2)
	check(not isWindowShown(), "the editor's Escape did not close the standalone window")
	check(not sim.G.GameMenuFrame or not sim.G.GameMenuFrame:IsShown(), "the editor's Escape opened the game menu")
	check(sim.loader.loaded.Blizzard_MacroUI == nil, "the editor's Escape loaded Blizzard_MacroUI")

	-- /macro (ShowMacroFrame, the function its slash handler calls) loads Blizzard_MacroUI; our window re-anchors
	-- over the panel and stays above it.
	sim:input(function()
		sim.G.ShowMacroFrame()
	end)
	sim:advance(0.2)
	check(isOpen(), "the game's own macro path did not open Blizzard's panel")
	check(sim.loader.loaded.Blizzard_MacroUI ~= nil, "/macro did not load Blizzard_MacroUI")
	check(sim.G.MacroFrame:GetAlpha() == 0, "MacroFrame is not drawn at alpha 0 under our window")
	check(sim.G[PLAYER]:GetFrameLevel() > sim.G.MacroFrame:GetFrameLevel(), "our window is not above MacroFrame")
	sim:input(function()
		sim.G.CloseAllWindows()
	end)
	sim:advance(0.2)
	check(isClosed(), "Escape's CloseAllWindows path did not close the pair")

	-- /macroassist opens the standalone window under the gamepad UI. Blizzard can still open its paired panel.
	sim:setGamepad(true)
	sim:slash("/macroassist")
	check(isWindowShown(), "/macroassist did not open our window with the gamepad")
	check(not sim.G.MacroFrame:IsShown(), "/macroassist opened Blizzard's panel with the gamepad")
	sim:gamepadNavigate()
	sim:input(function()
		sim.G.ShowMacroFrame() -- the game's own macro path, as its keybind calls it
	end)
	sim:advance(0.2)
	check(isOpen(), "the game's own macro path did not open Blizzard's panel")
	sim:slash("/macroassist")
	check(isOpen(), "/macroassist closed a gamepad-managed panel")
	local editor = sim.G[PLAYER].editor.edit
	editor:GetScript("OnEscapePressed")(editor)
	check(isOpen(), "the editor closed a gamepad-managed panel")
	sim:gamepadNavigate()
	sim:input(function()
		sim.G.CloseAllWindows()
	end)
	sim:advance(0.2)
	check(isClosed(), "the game's own Escape path did not close the macro window")
	sim:slash("/macroassist")
	check(isWindowShown(), "/macroassist did not open our window with the gamepad")
	sim:gamepadNavigate()
	sim:input(function()
		sim.G.MacroAssistForever_OnAddonCompartmentClick("MacroAssistForever")
	end)
	sim:advance(0.2)
	check(isClosed(), "the addon compartment did not close our window with the gamepad")
	sim:setGamepad(false)

	-- With Blizzard_MacroUI loaded and its panel hidden, /macroassist and the compartment still open our window by
	-- itself: ShowMacroFrame from addon code would run the panel manager under our taint.
	local function compartment()
		sim:input(function()
			sim.G.MacroAssistForever_OnAddonCompartmentClick("MacroAssistForever")
		end)
		sim:advance(0.2)
	end
	local function gameMacroPath()
		sim:input(function()
			sim.G.ShowMacroFrame()
		end)
		sim:advance(0.2)
		check(isOpen(), "the game's own macro path did not open Blizzard's panel")
	end
	sim:slash("/macroassist")
	check(isWindowShown(), "/macroassist did not open our window")
	check(not sim.G.MacroFrame:IsShown(), "/macroassist opened Blizzard's panel")
	sim:slash("/macroassist")
	check(isClosed(), "/macroassist did not close our window")
	compartment()
	check(isWindowShown(), "the addon compartment did not open our window")
	check(not sim.G.MacroFrame:IsShown(), "the addon compartment opened Blizzard's panel")
	compartment()
	check(isClosed(), "the addon compartment did not close our window")

	-- A pair the game opened closes only through Blizzard: a hide from addon code would taint the panel manager.
	gameMacroPath()
	sim:slash("/macroassist")
	check(isOpen(), "/macroassist closed the pair from addon code")
	compartment()
	check(isOpen(), "the addon compartment closed the pair from addon code")
	sim:input(function()
		sim.G.CloseAllWindows()
	end)
	sim:advance(0.2)
	check(isClosed(), "the game's own Escape path did not close the macro window")

	-- With no paired panel, combat still allows the standalone window to open and close.
	sim:enterCombat()
	sim:slash("/macroassist")
	check(isWindowShown(), "/macroassist did not open our window in combat")
	check(not sim.G.MacroFrame:IsShown(), "/macroassist opened Blizzard's panel in combat")
	sim:slash("/macroassist")
	check(isClosed(), "/macroassist did not close our window in combat")
	sim:slash("/macroassist")
	check(isWindowShown(), "/macroassist did not open our window in combat")
	local combatEscape = sim.G[PLAYER].editor.edit:GetScript("OnEscapePressed")
	check(combatEscape(sim.G[PLAYER].editor.edit), "the editor's Escape was not consumed in combat")
	sim:advance(0.2)
	check(isClosed(), "the editor's Escape did not close our window in combat")
	sim:slash("/macroassist")
	check(isWindowShown(), "/macroassist did not reopen our window in combat")
	sim:input(function()
		sim.G.MacroAssistForever_OnAddonCompartmentClick("MacroAssistForever")
	end)
	sim:advance(0.2)
	check(isClosed(), "the addon compartment did not close our window in combat")
	sim:leaveCombat()

	-- A pair opened before combat stays together: the panel manager refuses the hide until combat ends.
	gameMacroPath()
	sim:enterCombat()
	sim:slash("/macroassist")
	check(isOpen(), "/macroassist closed the pair in combat")
	sim:leaveCombat()
	sim:slash("/macroassist")
	check(isOpen(), "/macroassist closed the pair from addon code after combat")
	sim:input(function()
		sim.G.CloseAllWindows()
	end)
	sim:advance(0.2)
	check(isClosed(), "the game's own Escape path did not close the macro window after combat")

	gameMacroPath()
	sim:gamepadNavigate()
	sim:slash("/macroassist")
	check(isOpen(), "/macroassist closed the pair from addon code")
	pressEscape(sim)
	check(isClosed(), "the mouse path stopped working after the gamepad")
	sim:expectNoErrors(ADDON)
	sim:expectNoGamepadTaint(ADDON)
end)

for _, gamepad in ipairs({ false, true }) do
	local name = "Escape closes the window /macroassist opened, gamepad " .. (gamepad and "on" or "off")
	scenario(name, function(sim)
		world.install(sim)
		sim:login()
		sim:setGamepad(gamepad)
		local function openAlone()
			sim:slash("/macroassist")
			sim:advance(0.2)
			check(sim.G[PLAYER]:IsShown(), "/macroassist did not open our window")
			sim:pressEscape()
			check(not sim.G[PLAYER]:IsShown(), "Escape left the window open")
			check(not sim.G.GameMenuFrame:IsShown(), "Escape opened the game menu with the window up")
		end
		openAlone()
		check(sim.G.MacroFrame == nil, "/macroassist created Blizzard's MacroFrame")
		pressMacroCommand(sim)
		pressEscape(sim)
		openAlone()
		sim:expectNoErrors(ADDON)
		sim:expectNoGamepadTaint(ADDON)
	end)
end

scenario("/macro and /m open, close and reopen the window, and combat keeps it open", function(sim)
	world.install(sim)
	sim:login()

	-- /macro stays Blizzard's command (WFA-38): the addon hooks MacroFrame's OnShow instead of writing its handler.
	local handler = sim.taint.slotInfo(sim.G.SlashCmdList, "MACRO")
	check(handler == nil or handler.addon ~= ADDON, "the addon wrote Blizzard's /macro handler")

	-- /macro and /m run the same handler, which calls ShowMacroFrame.
	pressMacroCommand(sim)
	check(panelOpen(sim), "/m did not open the macro window")
	pressMacroCommand(sim)
	check(panelOpen(sim), "/m closed the pair from addon code")
	pressEscape(sim)
	check(panelClosed(sim), "Escape did not close the macro window")
	pressMacroCommand(sim)
	check(panelOpen(sim), "/m did not reopen the macro window")
	pressEscape(sim)
	check(panelClosed(sim), "Escape did not close the macro window again")

	-- In combat the panel manager refuses an addon's hide, so /m leaves the pair open and raises no error.
	pressMacroCommand(sim)
	check(panelOpen(sim), "/macro did not open the macro window before combat")
	sim:enterCombat()
	pressMacroCommand(sim)
	check(panelOpen(sim), "/m closed the macro window in combat")
	sim:expectNoErrors(ADDON)
	sim:leaveCombat()
	pressMacroCommand(sim)
	check(panelOpen(sim), "/m closed the pair from addon code after combat")
	pressEscape(sim)
	check(panelClosed(sim), "Escape did not close the macro window after combat")
	sim:expectNoErrors(ADDON)
	sim:expectNoGamepadTaint(ADDON)
end)

scenario("/macroassist then /m leaves the pair open for Blizzard to close", function(sim)
	world.install(sim)
	sim:login()
	pressMacroCommand(sim)
	pressMacroCommand(sim)
	sim:slash("/macroassist")
	check(panelOpen(sim), "/macroassist did not open the macro window")
	pressMacroCommand(sim)
	check(panelOpen(sim), "/m closed the window /macroassist opened from addon code")
	pressEscape(sim)
	check(panelClosed(sim), "Escape did not close the window /macroassist opened")
	sim:expectNoErrors(ADDON)
	sim:expectNoGamepadTaint(ADDON)
end)

scenario("the first /m after a cold /macroassist pairs the window and leaves it open", function(sim)
	world.install(sim)
	sim:login()
	sim:slash("/macroassist")
	check(sim.G[PLAYER] ~= nil and sim.G[PLAYER]:IsShown(), "/macroassist did not open our window")
	check(sim.G.MacroFrame == nil, "/macroassist created Blizzard's MacroFrame")
	check(sim.loader.loaded.Blizzard_MacroUI == nil, "/macroassist loaded Blizzard_MacroUI")

	pressMacroCommand(sim)
	check(panelOpen(sim), "/m closed the window /macroassist opened from addon code")
	pressEscape(sim)
	check(panelClosed(sim), "Escape did not close the window /macroassist opened")
	pressMacroCommand(sim)
	check(panelOpen(sim), "/m did not reopen the macro window")
	sim:expectNoErrors(ADDON)
	sim:expectNoGamepadTaint(ADDON)
end)

scenario("/m opens the window with the gamepad on and then leaves it open", function(sim)
	world.install(sim)
	sim:login()
	sim:setGamepad(true)
	pressMacroCommand(sim)
	check(panelOpen(sim), "/m did not open the macro window with the gamepad")
	pressMacroCommand(sim)
	check(panelOpen(sim), "/m closed the macro window with the gamepad")
	sim:gamepadNavigate()
	sim:expectNoGamepadTaint(ADDON)
	sim:setGamepad(false)
	pressMacroCommand(sim)
	check(panelOpen(sim), "/m closed the pair from addon code after the gamepad")
	pressEscape(sim)
	check(panelClosed(sim), "Escape did not close the macro window after the gamepad")
	sim:expectNoErrors(ADDON)
	sim:expectNoGamepadTaint(ADDON)
end)

scenario("/macroassist report opens ForeverCore's report with this addon's lines", function(sim)
	world.install(sim)
	sim:login()
	local ns
	for _, entry in ipairs(sim.loader.addons) do
		if entry.name == ADDON then
			ns = entry.ns
		end
	end
	check(ns and ns.core and ns.core.name == ADDON, "the addon did not register with ForeverCore")
	local text = ns.core.Report.Text(ns.ReportLines())
	check(text:find("Macros: 2 general, 5 character", 1, true) ~= nil, "the report misses the macro counts")
	check(text:find("History: 0 macros kept", 1, true) ~= nil, "the report misses the history")
	sim:slash("/macroassist report")
	local report = sim.G[ADDON .. "Report"]
	check(report ~= nil and report:IsShown(), "/macroassist report did not open the report window")
	sim:expectNoErrors(ADDON)
end)

-- Every surface, run here with the same ForeverCore as the scenarios above, so the packed addon walks them on its
-- embedded copy instead of the runner's default exercise, which loads the standalone checkout.
scenario("exercise: every surface and the addon's own widgets", function(sim)
	sim:exercise({ addons = { ADDON } })
end)

scenario("a macro panel loaded but never shown does not take our window off screen", function(sim)
	sim:login()
	sim:input(function()
		sim.G.C_AddOns.LoadAddOn("Blizzard_MacroUI")
	end)
	sim:advance(0.2)
	check(sim.G.MacroFrame ~= nil and not sim.G.MacroFrame:IsShown(), "Blizzard_MacroUI did not load hidden")
	sim:slash("/macroassist")
	local window = sim.G.MacroAssistForeverFrame
	check(window and window:IsShown(), "/macroassist did not open our window")
	local _, anchor = window:GetPoint(1)
	check(anchor == sim.G.UIParent, "the standalone window hangs from a panel the game has never placed")
	sim:input(function()
		sim.G.ShowMacroFrame()
	end)
	sim:advance(0.2)
	_, anchor = window:GetPoint(1)
	check(anchor == sim.G.MacroFrame, "the game's own macro path did not move our window over its panel")
end)

-- The everyday edit loop on both interfaces: pick a macro in the list, change it with a completion, Save, restore the
-- earlier text from History, and Import a pasted macro. Each flow has its own scenario above on the mouse interface;
-- this one walks them back to back with the controller on, so a change to any step's click path goes red there.
for _, gamepad in ipairs({ false, true }) do
	scenario("pick, complete, save, restore and import, gamepad " .. (gamepad and "on" or "off"), function(sim)
		world.install(sim)
		sim:login()
		sim:setGamepad(gamepad)
		local window = open(sim)
		sim:gamepadNavigate()
		characterTab(sim, window)
		local arcane = rowNamed(window, "Arcane")
		check(arcane, "the character tab does not list the Arcane macro")
		sim:click(arcane)
		sim:advance(0.1)
		equal(selectedRow(window).Name:GetText(), "Arcane", "the row the player pressed is not selected")
		local original = textOf(window)

		-- A completion, then Save: the macro store holds what the player sees.
		local editor = window.editor
		setText(sim, window, "/cast Arc", true)
		sim:input(function()
			editor:RefreshCompletions()
		end)
		check(editor.popup:IsShown(), "completion did not open for /cast Arc")
		check(editor.edit:GetScript("OnEnterPressed")(editor.edit), "Enter did not insert the completion")
		local saved = textOf(window)
		check(saved:find("^/cast Arcane Shot"), "the completion is not the spell the player typed: " .. saved)
		window.editor.onEdited()
		sim:click(window.saveButton)
		sim:advance(0.1)
		equal(select(3, sim.G.GetMacroInfo(121)), saved, "Save did not write what the editor shows")

		-- History keeps what Save replaced, and Restore puts it back.
		sim:click(window.historyButton)
		sim:advance(0.1)
		check(window.history:IsShown(), "History did not open")
		local entry = historyEntry(window, "Line 1 changed")
		check(entry, "History does not keep the text Save replaced")
		sim:click(entry)
		sim:advance(0.1)
		sim:click(window.history.restoreButton)
		sim:advance(0.1)
		equal(select(3, sim.G.GetMacroInfo(121)), original, "Restore did not write the earlier text")
		equal(textOf(window), original, "the editor did not follow the restored text")
		sim:click(window.history.CloseButton)
		sim:advance(0.1)

		-- Import takes pasted text and makes a new macro.
		local before = select(2, sim.G.GetNumMacros())
		sim:click(window.importButton)
		sim:advance(0.1)
		paste(sim, window.importPanel, "/cast Wing Clip")
		sim:click(window.importPanel.importButton)
		sim:advance(0.2)
		equal(select(2, sim.G.GetNumMacros()), before + 1, "Import did not create a macro")
		equal(
			select(3, sim.G.GetMacroInfo(sim.G.GetMacroIndexByName("New macro"))),
			"/cast Wing Clip",
			"Import did not keep the pasted text"
		)
		sim:gamepadNavigate()
		sim:expectNoErrors(ADDON)
		sim:expectNoGamepadTaint(ADDON)
	end)
end
