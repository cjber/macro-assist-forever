-- Closing the macro window (X or Escape) saves dirty edits out of combat to match Blizzard's MacroFrame, while
-- Cancel discards them. Save, Cancel and the close button carry hover tooltips stating that difference.
local checks = 0
local function equal(actual, expected, label)
	checks = checks + 1
	assert(actual == expected, ("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)))
end
local function yes(value, label)
	checks = checks + 1
	assert(value, label)
end

local function Widget(kind, template)
	local widget = {
		kind = kind,
		shown = true,
		scripts = {},
		hooks = {},
		motionWhileDisabled = false,
	}
	setmetatable(widget, {
		__index = function(object, key)
			local noop = function() end
			object[key] = noop
			return noop
		end,
	})
	function widget:Show()
		if not self.shown then
			self.shown = true
			if self.scripts.OnShow then
				self.scripts.OnShow(self)
			end
		end
	end
	function widget:Hide()
		if self.shown then
			self.shown = false
			if self.scripts.OnHide then
				self.scripts.OnHide(self)
			end
		end
	end
	function widget:IsShown()
		return self.shown
	end
	function widget:SetShown(flag)
		if flag then
			self:Show()
		else
			self:Hide()
		end
	end
	function widget:SetScript(event, fn)
		self.scripts[event] = fn
	end
	function widget:GetScript(event)
		return self.scripts[event]
	end
	function widget:HookScript(event, fn)
		self.hooks[event] = self.hooks[event] or {}
		table.insert(self.hooks[event], fn)
	end
	function widget:Fire(event, ...)
		if self.scripts[event] then
			self.scripts[event](self, ...)
		end
		for _, fn in ipairs(self.hooks[event] or {}) do
			fn(self, ...)
		end
	end
	function widget:SetMotionScriptsWhileDisabled(flag)
		self.motionWhileDisabled = flag == true
	end
	function widget.GetFrameLevel()
		return 10
	end
	function widget.CreateTexture()
		return Widget("Texture")
	end
	function widget.CreateFontString()
		return Widget("FontString")
	end
	function widget:SetText(text)
		self.text = text
	end
	function widget:GetText()
		return self.text or ""
	end
	if template == "ButtonFrameTemplate" then
		widget.TitleContainer = { TitleText = Widget("FontString") }
		widget.PortraitContainer = { portrait = Widget("Texture") }
		widget.Inset = Widget("Frame")
		widget.CloseButton = Widget("Button")
	elseif template == "LargeSideTabButtonTemplate" then
		widget.Icon = Widget("Texture")
	elseif template == "SearchBoxTemplate" then
		widget.Instructions = Widget("FontString")
	end
	return widget
end

local tooltip = { owner = nil, anchor = nil, text = nil, shown = false }
function tooltip:SetOwner(owner, anchor)
	self.owner = owner
	self.anchor = anchor
end
function tooltip:SetText(text)
	self.text = text
end
function tooltip:Show()
	self.shown = true
end
function tooltip:Hide()
	self.shown = false
	self.owner = nil
	self.text = nil
end
function tooltip:IsOwned(owner)
	return self.shown and self.owner == owner
end

local macros = {
	[1] = { name = "Arcane", icon = 134400, body = "/cast Arcane Shot" },
}
local inCombat = false
local editCalls = 0
local editorText = ""

_G.UIParent = Widget("Frame")
_G.UISpecialFrames = {}
_G.NORMAL_FONT_COLOR = { r = 1, g = 0.82, b = 0 }
_G.GameTooltip = tooltip
_G.MacroAssistForeverDB = { history = {} }
_G.CreateFrame = function(kind, _, _, template)
	return Widget(kind, template)
end
_G.CreateScrollBoxListLinearView = function()
	return {
		SetElementExtent = function() end,
		SetElementExtentCalculator = function() end,
		SetElementInitializer = function() end,
	}
end
_G.CreateDataProvider = function()
	local items = {}
	return {
		Insert = function(_, item)
			items[#items + 1] = item
		end,
		Flush = function()
			items = {}
		end,
		GetSize = function()
			return #items
		end,
	}
end
_G.ScrollUtil = { InitScrollBoxListWithScrollBar = function() end }
_G.ScrollBoxConstants = { RetainScrollPosition = 1, AlignNearest = 1 }
_G.UnitName = function()
	return "Syrberus"
end
_G.SetPortraitTexture = function() end
_G.ForeverCore = {
	CharacterKey = function()
		return "Syrberus-1"
	end,
}
_G.GetNumMacros = function()
	return #macros, 0
end
_G.GetMacroInfo = function(index)
	local macro = macros[index]
	if macro then
		return macro.name, macro.icon, macro.body
	end
end
_G.EditMacro = function(index, name, icon, body)
	editCalls = editCalls + 1
	macros[index] = {
		name = name or macros[index].name,
		icon = icon or macros[index].icon,
		body = body ~= nil and body or macros[index].body,
	}
	return index
end
_G.C_Macro = {
	GetSelectedMacroIcon = function(index)
		return macros[index] and macros[index].icon
	end,
}
_G.InCombatLockdown = function()
	return inCombat
end

local ns = {
	Icon = "Interface/Icons/INV_Misc_Note_01",
	Readable = function(value)
		return value
	end,
	ExplainSummary = function()
		return ""
	end,
	ExplainCases = function()
		return {}
	end,
	Context = { Rebuild = function() end },
	Icons = {
		Same = function(a, b)
			return a == b
		end,
	},
	Editor = {
		Create = function()
			local edit = Widget("EditBox")
			return {
				edit = edit,
				SetText = function(_, text)
					editorText = text or ""
				end,
				GetText = function()
					return editorText
				end,
				RefreshAll = function() end,
				SetCombat = function() end,
				ClearFocus = function() end,
				HideCompletion = function() end,
				Notice = function() end,
			}
		end,
	},
	IconPicker = {
		Create = function()
			return { Close = function() end }
		end,
	},
	HistoryPanel = {
		Create = function()
			local panel = Widget("Frame")
			panel:Hide()
			return panel
		end,
	},
	ImportPanel = {
		Create = function()
			local panel = Widget("Frame")
			panel:Hide()
			return panel
		end,
		SetCombat = function() end,
		Close = function() end,
	},
	RecipesPanel = {
		Create = function()
			local panel = Widget("Frame")
			panel:Hide()
			return panel
		end,
		SetState = function() end,
		Close = function() end,
	},
	ShortenPanel = {
		Create = function()
			local panel = Widget("Frame")
			panel:Hide()
			return panel
		end,
		Close = function() end,
	},
}

local function load(path)
	local chunk = assert(loadfile(path))
	chunk("MacroAssistForever", ns)
end
load("Locales/enUS.lua")
load("Core/Length.lua")
load("Core/History.lua")
load("Core/CharacterMacros.lua")
load("Core/MacroOrder.lua")
ns.CharacterMacros.CaptureCurrent = function()
	return "Syrberus-Forever"
end
load("UI/MacroWindow.lua")

local L = ns.L
local Window = ns.MacroWindow.Create()
local frame = Window.frame
frame:Show()

-- Tooltips on Save, Cancel and standalone CloseButton.
yes(frame.saveButton.motionWhileDisabled, "Save enables tooltips while disabled")
yes(frame.cancelButton.motionWhileDisabled, "Cancel enables tooltips while disabled")

frame.saveButton:Fire("OnEnter")
yes(tooltip:IsOwned(frame.saveButton), "hovering Save owns GameTooltip")
equal(tooltip.text, L["Saves your edits now. Closing the window also saves them out of combat."], "Save tooltip text")
frame.saveButton:Fire("OnLeave")
yes(not tooltip.shown, "leaving Save hides GameTooltip")

frame.cancelButton:Fire("OnEnter")
yes(tooltip:IsOwned(frame.cancelButton), "hovering Cancel owns GameTooltip")
equal(
	tooltip.text,
	L["Discards your unsaved edits. Closing the window or pressing Escape saves them instead."],
	"Cancel tooltip text"
)
frame.cancelButton:Fire("OnLeave")
yes(not tooltip.shown, "leaving Cancel hides GameTooltip")

frame.CloseButton:Fire("OnEnter")
yes(tooltip:IsOwned(frame.CloseButton), "hovering standalone CloseButton owns GameTooltip")
equal(
	tooltip.text,
	L["Closes the window. Edits are saved out of combat; use Cancel to discard them."],
	"standalone CloseButton tooltip text"
)
frame.CloseButton:Fire("OnLeave")
yes(not tooltip.shown, "leaving standalone CloseButton hides GameTooltip")

-- Paired Blizzard close button hook shows the tooltip only while our window is shown.
local blizzardClose = Widget("Button")
Window.HookCloseTooltip(blizzardClose)
blizzardClose:Fire("OnEnter")
yes(tooltip:IsOwned(blizzardClose), "hovering hooked MacroFrame.CloseButton owns GameTooltip")
equal(
	tooltip.text,
	L["Closes the window. Edits are saved out of combat; use Cancel to discard them."],
	"paired CloseButton tooltip text"
)
blizzardClose:Fire("OnLeave")
yes(not tooltip.shown, "leaving paired CloseButton hides GameTooltip")

-- Cancel discards unsaved edits and restores the stored body without writing.
editorText = "/cast Discarded"
Window:OnTextEdited()
yes(Window.dirty, "editing marks the window dirty")
local writesBeforeCancel = editCalls
Window:Cancel()
equal(editCalls, writesBeforeCancel, "Cancel must not write to the macro store")
equal(macros[1].body, "/cast Arcane Shot", "Cancel leaves stored macro unchanged")
equal(editorText, "/cast Arcane Shot", "Cancel restores stored body in the editor")
yes(not Window.dirty, "Cancel clears dirty state")

-- Escape on the standalone window hides it and saves dirty edits (matching Blizzard_MacroUI).
editorText = "/cast Saved On Escape"
Window:OnTextEdited()
frame.CloseButton:Fire("OnEnter")
yes(tooltip.shown, "CloseButton tooltip shown before closing")
frame.editor.onEscape()
yes(not frame:IsShown(), "standalone Escape hides the window")
yes(not tooltip.shown, "closing hides any open CloseButton tooltip")
equal(macros[1].body, "/cast Saved On Escape", "Escape saves dirty edits out of combat")
yes(not Window.dirty, "saving on hide clears dirty state")

-- Hooked MacroFrame.CloseButton does not show our tooltip while our window is hidden.
blizzardClose:Fire("OnEnter")
yes(not tooltip.shown, "paired CloseButton tooltip stays hidden when our window is hidden")

-- Closing in combat does not overwrite the stored macro.
frame:Show()
inCombat = true
editorText = "/cast Combat Draft"
Window:OnTextEdited()
local writesBeforeCombatHide = editCalls
frame:Hide()
equal(editCalls, writesBeforeCombatHide, "hiding in combat must not write to the macro store")
equal(macros[1].body, "/cast Saved On Escape", "combat hide leaves stored macro unchanged")

print(("save_on_hide: %d checks"):format(checks))
