-- luacheck: read globals scenario ADDON
-- CI discovers this walk on Retail. An explicit Forever run uses the same steps as a control.
local flavor = os.getenv("FOREVER_SIM_FLAVOR") or "retail"
local core = dofile("tests/forever_core.lua")
local world = dofile("tests/sim/macro_world.lua")

-- SpellName and SpellMisc, build 12.1.7.71586. Keep the Forever ranks out of this book.
local hunter = {
	spells = {
		{ name = "Arcane Shot", id = 185358, icon = 132218 },
		{ name = "Mend Pet", id = 136, icon = 132179 },
		{ name = "Revive Pet", id = 982, icon = 132163 },
		{ name = "Feign Death", id = 5384, icon = 132293 },
		{ name = "Hunter's Mark", id = 257284, icon = 236188 },
		{ name = "Freezing Trap", id = 187650, icon = 135834 },
	},
	unlearned = {},
	flyouts = {},
}

local function visibleRow(box, matches)
	local result
	box:ForEachFrame(function(row)
		if row:IsShown() and matches(row) then
			result = row
		end
	end)
	return assert(result, "no matching visible row")
end

local function walk(sim)
	local G = sim.G
	local retail = sim.flavor == "retail"
	world.install(sim, retail and hunter or nil)
	local lists = {}
	if retail then
		G.GetMacroIcons = function(files)
			lists[#lists + 1] = "spells"
			files[#files + 1] = 132218
		end
		G.GetMacroItemIcons = function(files)
			lists[#lists + 1] = "items"
			files[#files + 1] = 134400
		end
	end
	sim:login()
	local limits = G.Constants.MacroConsts
	assert(limits.MAX_ACCOUNT_MACROS == 120 and limits.MAX_CHARACTER_MACROS == 30)
	local ns
	for _, addon in ipairs(sim.loader.addons) do
		if addon.name == ADDON then
			ns = addon.ns
		end
	end
	assert(ns and ns.core and (ns.isRetail == true) == retail, "wrong client data")
	assert((ns.ConditionAliases.spec.forever == false) ~= retail)
	assert((ns.ConditionAliases.talent == nil) == retail)
	assert(ns.CommandAliases.cast.kind == "secure")
	assert(ns.MacroLimit == 255)
	local function click(button)
		sim:click(button)
		sim:advance(0.2)
	end
	local function typeIn(edit, text)
		sim:input(function()
			edit:SetText("")
			edit:Insert(text)
		end)
		sim:advance(0.1)
	end
	sim:slash("/macroassist")
	local window = assert(G.MacroAssistForeverFrame)
	assert(window:IsShown() and not G.MacroFrame)
	click(window.CloseButton)
	assert(not window:IsShown())
	sim:input(function()
		G.MacroAssistForever_OnAddonCompartmentClick(ADDON)
	end)
	assert(window:IsShown() and not G.MacroFrame)
	sim:pressEscape()
	assert(not window:IsShown())

	-- Blizzard's /m and /macro handler calls ShowMacroFrame. The simulator has no chat parser.
	for _, alias in ipairs({ "/m", "/macro" }) do
		assert(G.SLASH_MACRO1 == alias or G.SLASH_MACRO2 == alias or G.SLASH_MACRO3 == alias)
		sim:input(function()
			G.ShowMacroFrame()
		end)
		sim:advance(0.3)
		assert(window:IsShown() and G.MacroFrame:IsShown() and G.MacroFrame:GetAlpha() == 0)
		if alias == "/m" then
			sim:enterCombat()
			assert(window:IsShown() and not window.saveButton:IsEnabled())
			sim:leaveCombat()
			sim:input(function()
				G.CloseAllWindows()
			end)
			sim:advance(0.2)
			assert(not window:IsShown() and not G.MacroFrame:IsShown())
		end
	end

	click(window.Tabs[2])
	typeIn(window.searchBox, "Arcane")
	click(visibleRow(window.scrollBox, function(row)
		return row.Name:GetText() == "Arcane"
	end))
	typeIn(window.searchBox, "")
	local index = limits.MAX_ACCOUNT_MACROS + 1
	local function stored()
		return select(3, G.GetMacroInfo(index))
	end
	local editor = window.editor
	local original = stored()
	assert(editor:GetText() == original)
	sim:input(function()
		editor.edit:SetText("/cast Arc")
		editor.edit:SetCursorPosition(9)
		editor:RefreshAll()
		editor:RefreshCompletions()
	end)
	assert(editor.popup:IsShown())
	assert(editor.edit:GetScript("OnEnterPressed")(editor.edit))
	window.editor.onEdited()
	click(window.saveButton)
	assert(stored() == editor:GetText() and stored():find("^/cast Arcane Shot"))
	click(window.historyButton)
	click(visibleRow(window.history.scrollBox, function(row)
		return row.Time:IsShown() and row.Summary:GetText():find("Line 1 changed", 1, true)
	end))
	click(window.history.restoreButton)
	assert(stored() == original and editor:GetText() == original)
	click(window.history.CloseButton)

	local before = select(2, G.GetNumMacros())
	click(window.newButton)
	assert(window.picker:IsShown())
	typeIn(window.header.nameEdit, "Fresh")
	click(window.saveButton)
	assert(select(2, G.GetNumMacros()) == before + 1 and G.GetMacroIndexByName("Fresh") > index)
	click(window.header.rename)
	click(window.header.rename)
	typeIn(window.header.nameEdit, "Renamed")
	click(window.saveButton)
	assert(G.GetMacroIndexByName("Renamed") > index and G.GetMacroIndexByName("Fresh") == 0)
	if retail then
		assert(table.concat(lists, ",") == "spells,items", "picker must cache both Retail lists")
	end
	click(window.deleteButton)
	assert(window.deleteButton:GetText() == "Confirm")
	click(window.deleteButton)
	assert(select(2, G.GetNumMacros()) == before and G.GetMacroIndexByName("Renamed") == 0)
	click(window.importButton)
	typeIn(window.importPanel.edit, "/cast Mend Pet")
	click(window.importPanel.importButton)
	assert(select(3, G.GetMacroInfo(G.GetMacroIndexByName("New macro"))) == "/cast Mend Pet")
	if window.picker:IsShown() then
		click(window.header.rename)
	end
	click(window.Tabs[1])
	G.MacroAssistForeverDB.characters["Other-Realm"] = {
		name = "Other",
		realm = "Realm",
		general = { { name = "Copy", body = "/cast Revive Pet" } },
		character = {},
	}
	click(window.charactersButton)
	local panel = window.charactersPanel
	click(visibleRow(panel.sourceScroll, function()
		return true
	end))
	for _, child in ipairs({ panel:GetChildren() }) do
		if child.GetText and child:GetText() == "Keep both" then
			click(child)
			break
		end
	end
	local copied = G.GetMacroIndexByName("Copy")
	assert(copied > 0 and copied <= limits.MAX_ACCOUNT_MACROS)
	assert(select(3, G.GetMacroInfo(copied)) == "/cast Revive Pet")
	if retail then
		-- Under a top-level panel, or in our window's own strata, Retail draws the button beneath our window.
		assert(not G.MacroFrame:IsToplevel(), "Blizzard's panel still pins its close button under our window")
		assert(G.MacroFrame.CloseButton:GetFrameStrata() == "DIALOG", "the close button shares our window's strata")
	end
	click(G.MacroFrame.CloseButton)
	assert(not G.MacroFrame:IsShown() and not window:IsShown())
	sim:expectNoErrors(ADDON)
	sim:expectNoGamepadTaint(ADDON)
end

scenario(flavor .. " macro window, all core flows", { flavor = flavor, addons = core.addons() }, walk)
