-- Delete's bookkeeping when the client refreshes macros inside DeleteMacro. UPDATE_MACROS can clear the selection
-- before Delete returns, so the index it deletes must be captured first and still clear that macro's draft.
local checks = 0
local function equal(actual, expected, label)
	checks = checks + 1
	assert(actual == expected, ("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)))
end
local function yes(value, label)
	checks = checks + 1
	assert(value, label)
end

local ns = {}
local function load(path)
	local chunk = assert(loadfile(path))
	chunk("MacroAssistForever", ns)
end
load("Locales/enUS.lua")
load("Core/CharacterMacros.lua")
load("Core/MacroOrder.lua")
load("UI/MacroWindow.lua")

local Window = assert(ns.MacroWindow, "the macro window is not published")
local macros = {
	[121] = { name = "Last", icon = 134400, body = "/cast Arcane Shot" },
}
local drafts = { [121] = "/cast Wings Clip" }
local snapshots = {}
ns.History = {
	Snapshot = function(_, macro)
		snapshots[#snapshots + 1] = macro
	end,
}

_G.MacroAssistForeverDB = {}
_G.ForeverCore = {
	CharacterKey = function()
		return "Hunter-1"
	end,
}
_G.GetNumMacros = function()
	local count = 0
	for _ in pairs(macros) do
		count = count + 1
	end
	return 0, count
end
-- The client shows a question mark macro with its cast's icon; only the selected icon is the stored one.
_G.GetMacroInfo = function(index)
	local macro = macros[index]
	if macro then
		return macro.name, 132218, macro.body
	end
end
_G.C_Macro = {
	GetSelectedMacroIcon = function(index)
		return macros[index] and macros[index].icon
	end,
}
_G.InCombatLockdown = function()
	return false
end
local window
local deleted
_G.DeleteMacro = function(index)
	deleted = index
	macros[index] = nil
	-- The window's UPDATE_MACROS handler runs synchronously here: the tab is now empty, so it clears the selection.
	window.selected = nil
end

window = setmetatable({
	selected = 121,
	base = 120,
	drafts = drafts,
	deleteArmed = true,
	dirty = true,
	pendingName = "Last",
	pendingIcon = 132204,
	picking = false,
	-- The player moved "Other" (122) above "Last", so the deleted macro is second in the list the player sees.
	shown = { { macro = { index = 122 } }, { macro = { index = 121 } } },
}, { __index = Window })
function window.Now(_)
	return 1
end
function window.TabForIndex(_, index)
	return index > 120 and 2 or 1
end
function window.RefreshList(_) end

Window.Delete(window)

equal(deleted, 121, "Delete wrote the wrong macro index")
equal(window.selected, nil, "Delete left a selection after the tab emptied")
equal(drafts[121], nil, "Delete left the deleted macro's draft")
equal(window.desiredPosition, 2, "Delete did not keep the deleted macro's place in the list the player sees")
equal(window.deleteArmed, false, "Delete stayed armed")
equal(#snapshots, 1, "Delete did not snapshot the macro before removing it")
equal(snapshots[1].icon, 134400, "Delete kept the shown icon instead of the stored one")
yes(next(drafts) == nil, "a draft survived the delete")

print(("delete: %d checks"):format(checks))
