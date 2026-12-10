-- Dragging a macro row out of the list hands the macro to the cursor with PickupMacro. The game protects that call in
-- combat, where it raises the client's "interface action failed" error, so a drag started in combat picks up nothing.
-- Out of combat the drag still picks up the row's macro.
local checks = 0
local function equal(actual, expected, label)
	checks = checks + 1
	assert(actual == expected, ("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)))
end
local function yes(value, label)
	checks = checks + 1
	assert(value, label)
end

local function Widget(kind)
	local widget = { kind = kind, scripts = {} }
	setmetatable(widget, {
		__index = function(object, key)
			local noop = function() end
			object[key] = noop
			return noop
		end,
	})
	function widget:SetScript(event, fn)
		self.scripts[event] = fn
	end
	function widget:GetScript(event)
		return self.scripts[event]
	end
	return widget
end

local inCombat = false
local picked = {}

_G.NORMAL_FONT_COLOR = { r = 1, g = 0.82, b = 0 }
_G.InCombatLockdown = function()
	return inCombat
end
_G.PickupMacro = function(index)
	picked[#picked + 1] = index
end

local ns = {}
local function load(path)
	local chunk = assert(loadfile(path))
	chunk("MacroAssistForever", ns)
end
load("Locales/enUS.lua")
load("Core/CharacterMacros.lua")
load("UI/MacroWindow.lua")

local Window = assert(ns.MacroWindow, "the macro window is not published")

local function NewRow(index)
	local row = Widget("Button")
	row.Icon = Widget("Texture")
	row.Name = Widget("FontString")
	row.Summary = Widget("FontString")
	row.Selected = Widget("Texture")
	row.SelectedBar = Widget("Texture")
	row.IconFrame = Widget("Texture")
	row.Highlight = Widget("Texture")
	Window:InitializeRow(row, { index = index, name = "Trap", icon = 134400, summary = "/cast Freezing Trap" })
	return row
end

-- Out of combat a drag hands the row's macro to the cursor.
local trap = NewRow(7)
equal(trap.macroIndex, 7, "the row kept its macro index")
local drag = trap:GetScript("OnDragStart")
yes(drag ~= nil, "the row has no OnDragStart handler")
drag(trap)
equal(#picked, 1, "an out-of-combat drag did not pick up a macro")
equal(picked[1], 7, "an out-of-combat drag picked up the wrong macro index")

-- In combat the protected call is skipped, and the drag works again once combat ends.
inCombat = true
local stealth = NewRow(9)
stealth:GetScript("OnDragStart")(stealth)
equal(#picked, 1, "a combat drag called the protected PickupMacro")
inCombat = false
stealth:GetScript("OnDragStart")(stealth)
equal(#picked, 2, "the drag stayed blocked after combat ended")
equal(picked[2], 9, "the drag after combat picked up the wrong macro index")

print(("macro_drag: %d checks"):format(checks))
