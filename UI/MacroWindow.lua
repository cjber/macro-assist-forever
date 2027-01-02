local _, ns = ...

if ns.broken then
	return
end

-- Our macro window. Blizzard's MacroFrame still opens and closes through every path the game has; its OnShow and
-- OnHide hooks show and hide this frame, with MacroFrame drawn at alpha 0 underneath. While MacroFrame is hidden the
-- window stands on its own at the panel manager's left-panel spot. Nothing here calls a
-- Lua method on MacroFrame, writes one of its fields or hooks one of its methods: the only contact is the engine's
-- own reads and calls (shown, alpha, frame level, points) and the HookScripts attached from Core/Core.lua.

local L = ns.L

local WINDOW_WIDTH = 860
local WINDOW_HEIGHT = 500
local INSET_LEFT = 10
local INSET_RIGHT = -10
local LIST_LEFT = INSET_LEFT
local LIST_TOP = -60
local LIST_WIDTH = 250
-- LargeSideTabButtonTemplate's art hangs off the window's right edge, as the game's spellbook, Professions,
-- Collections and Housing windows anchor theirs: the tab's TOPLEFT on the frame's TOPRIGHT at x 0 (the spellbook
-- reaches -2), then each later tab below the last.
local SIDE_TAB_X = 0
local SIDE_TAB_TOP = 60
local SIDE_TAB_GAP = 2
local HEADER_TOP = -30
local HEADER_HEIGHT = 34
local GAP = 8
local COLUMN_GAP = 12
local STATUS_HEIGHT = 22
local STATUS_INSET = 3
local BOTTOM_OFFSET = 42
local BUTTON_HEIGHT = 24
local BUTTON_WIDTH = 90
local DELETE_WIDTH = 90
local HISTORY_WIDTH = 90
local IMPORT_WIDTH = 90
local RECIPES_WIDTH = 90
local CHARACTERS_WIDTH = 90
local FOOTER_GAP = 6
local RENAME_WIDTH = 110
local RENAME_HEIGHT = 22
local SEARCH_LEFT = 60
local SEARCH_TOP = -32
local SEARCH_WIDTH = 146
local SEARCH_HEIGHT = 20
local COUNT_WIDTH = 46
local EXPLAIN_INSET = 3
local EXPLAIN_BOTTOM = 4
local EXPLAIN_TITLE_TOP = 8
local EXPLAIN_ROW_TOP = 26
local EXPLAIN_ROW_HEIGHT = 22
local EXPLAIN_KEY_GAP = 52
local EXPLAIN_ROWS = 5
local INSET_PADDING = 6
local SCROLL_RIGHT_PADDING = 4
local HEADER_ICON = 28
local HEADER_ICON_FRAME = 34
local ROW_HEIGHT = 38
local SCROLL_GAP = 4
local SCROLL_WIDTH = 18
-- Where Blizzard's panel manager puts a left-area panel, from UIParent's TOPLEFT
-- (Blizzard_UIParentPanelManager/Shared/UIPanelLayoutFrame.lua: LEFT_OFFSET and TOP_OFFSET).
local LEFT_PANEL_X = 16
local LEFT_PANEL_Y = -116
-- The resize grip in the bottom-right corner: the client's square window-resize atlas at twice its 8 units, inside the
-- frame's border, taking the mouse 4 units past its art on every side so it is easy to catch. Save moves left to
-- clear it. The window never grows past the screen less this margin, so its title bar, grip and side tabs stay in
-- reach.
local GRIP = { size = 16, inset = 7, reach = 4, screenMargin = 60 }
GRIP.footerRight = -(GRIP.inset + GRIP.size + GRIP.reach + FOOTER_GAP)
-- A hidden macro's row when the list shows hidden macros.
local HIDDEN_ALPHA = 0.5

local WHITE_ICON_FRAME = "Interface\\Common\\WhiteIconFrame"
local MUTED = { 0.55, 0.55, 0.55 }
local ROW_MUTED = { 0.6, 0.6, 0.6 }
-- The copy dialog: the native ButtonFrameTemplate over the macro window, its guidance line, the scrollable list of
-- other characters' macros, and a scrollable inset that shows every changed line of the selected copy. The inset
-- scrolls because a 255-character body can wrap far past the panel, and the old fixed status line hid the incoming
-- line entirely. One table keeps these constants from pushing Create past Lua 5.1's 60-upvalue limit.
local COPY = {
	width = 440,
	height = 360,
	inset = 10,
	statusTop = 62,
	statusHeight = 28,
	sourceTop = 100,
	sourceBottom = 200,
	scrollRight = 36,
	diffTop = 170,
	diffBottom = 48,
	buttonWidth = 180,
	buttonHeight = 26,
	buttonBottom = 14,
	diffInset = 3,
	scrollWidth = 18,
	scrollGap = 4,
	textInset = 2,
	rowPadding = 2,
	red = { 1, 0.25, 0.25 },
	green = { 0.2, 1, 0.6 },
	gold = { 1, 0.82, 0.2 },
}
COPY.textWidth = COPY.width
	- COPY.inset * 2
	- COPY.diffInset * 2
	- (COPY.scrollWidth + COPY.scrollGap)
	- COPY.textInset * 2
-- Icon art carries a baked-in border. The client's item buttons crop 8% off every edge, so every spell or item
-- icon we draw does the same and its frame never shows a second border inside ours.
local ICON_TEXCOORD = { 0.08, 0.92, 0.08, 0.92 }
ns.ICON_TEXCOORD = ICON_TEXCOORD

-- Blizzard's MacroUI reads the slot limits as Constants.MacroConsts.MAX_* on this build; the client no longer
-- defines the old MAX_ACCOUNT_MACROS and MAX_CHARACTER_MACROS globals.
local MACRO_CONSTS = Constants and Constants.MacroConsts
local MAX_ACCOUNT = MACRO_CONSTS and MACRO_CONSTS.MAX_ACCOUNT_MACROS or 120
local MAX_CHARACTER = MACRO_CONSTS and MACRO_CONSTS.MAX_CHARACTER_MACROS or 30
-- GetActionInfo reads an action slot, and the client's bars use the first 180 of them: MultiBar7 is page 15, whose
-- last slot is 15 * 12.
local ACTION_SLOTS = 180

---@class MacroAssistTab : Button
---@field Icon Texture
---@field SelectedTexture Texture
---@field tooltipText string
---@field SetChecked fun(self: MacroAssistTab, checked: boolean)
---@field SetFillToInterior fun(self: MacroAssistTab, fillToInterior: boolean, extent?: number)

---@class MacroAssistHeader : Frame
---@field iconButton Button
---@field icon Texture
---@field name FontString
---@field nameEdit EditBox
---@field meta FontString
---@field rename Button

---@class MacroAssistSearchBox : EditBox
---@field Instructions FontString

---@class MacroAssistRow : Button
---@field macroIndex integer
---@field Icon Texture
---@field IconFrame Texture
---@field Name FontString
---@field Summary FontString
---@field Selected Texture
---@field SelectedBar Texture
---@field Highlight Texture

---@class MacroAssistScrollBox : Frame
---@field SetDataProvider fun(self: MacroAssistScrollBox, provider: any, scrollContext?: any)
---@field ForEachFrame fun(self: MacroAssistScrollBox, callback: fun(row: MacroAssistRow))
---@field ScrollToElementDataIndex fun(self: MacroAssistScrollBox, index: integer, alignment?: any)
---@field GetDerivedScrollOffset fun(self: MacroAssistScrollBox): number
---@field ScrollToOffset fun(self: MacroAssistScrollBox, offset: number, noInterpolation?: boolean)
---@field ScrollToBegin fun(self: MacroAssistScrollBox, noInterpolation?: boolean)

---@class MacroAssistExplainRow
---@field chip Texture
---@field key FontString
---@field text FontString

---@class MacroAssistExplainPanel : Frame
---@field rule Texture
---@field title FontString
---@field rows MacroAssistExplainRow[]

---@class MacroAssistTitleContainer : Frame
---@field TitleText FontString

---@class MacroAssistPortraitContainer : Frame
---@field portrait Texture

---@class MacroAssistCharacterScroll : Frame, ScrollBoxListMixin

---@class MacroAssistDiffRow : Frame
---@field Text FontString

---@class MacroAssistFrame : Frame
---@field TitleContainer MacroAssistTitleContainer
---@field PortraitContainer MacroAssistPortraitContainer
---@field Inset Frame
---@field CloseButton Button
---@field header MacroAssistHeader
---@field searchBox MacroAssistSearchBox
---@field count FontString
---@field listInset Frame
---@field resizeGrip Button
---@field charactersButton Button
---@field charactersPanel Frame
---@field currentCharacter? string
---@field refreshCharacterSources fun()
---@field refreshCharacterPreview fun()
---@field closeCharacters fun()
---@field updateCharacters fun()
---@field editorSurface Frame
---@field statusBar Frame
---@field explainPanel MacroAssistExplainPanel
---@field editor MacroAssistEditor
---@field picker MacroAssistIconPicker
---@field history MacroAssistHistoryFrame
---@field scrollBox MacroAssistScrollBox
---@field scrollBar Frame
---@field empty FontString
---@field deleteButton Button
---@field historyButton Button
---@field importButton Button
---@field recipesButton Button
---@field newButton Button
---@field saveButton Button
---@field cancelButton Button
---@field Tabs MacroAssistTab[]
---@field importPanel MacroAssistImportPanel
---@field recipesPanel MacroAssistRecipesPanel
---@field shortenPanel MacroAssistShortenPanel

---@class MacroAssistWindow
---@field frame MacroAssistFrame
---@field tab integer
---@field dirty boolean
---@field drafts table<integer, string>
---@field filter string
---@field scrollOffsets table<integer, number>
---@field deleteArmed boolean
---@field selected integer?
---@field historySelected table?
---@field combat boolean
---@field picking boolean
---@field pendingName string?
---@field pendingIcon any
---@field count integer?
---@field base integer?
---@field maximum integer?
---@field desiredPosition integer? the list position to select on the next refresh
---@field shown MacroAssistOrderEntry[]? the list as last drawn, in the player's order
---@field showHidden boolean? whether the list shows hidden macros, for this session
---@field unnamedOrder MacroAssistOrderRecord? the character tab's order before the client names the character
local Window = {}
ns.MacroWindow = Window

-- Closes the standalone window. A paired Blizzard panel is never hidden from here: HideUIPanel from addon code runs
-- the panel manager's gamepad binding teardown under our taint (ADDON_ACTION_FORBIDDEN
-- SetPreferredGamepadInteractTarget).
-- The player closes the pair through Blizzard's own close button or Escape, which reach the panel manager untainted.
-- Returns whether the window closed.
---@return boolean
function Window.ClosePanel()
	if MacroFrame and MacroFrame:IsShown() then
		return false
	end
	if Window.frame then
		Window.frame:Hide()
	end
	return true
end

---@param tab MacroAssistTab
---@param selected boolean
local function SelectTabArt(tab, selected)
	-- LargeSideTabButtonTemplate's own checked art: the gold ring around the selected tab's icon.
	tab:SetChecked(selected)
end

---@param button Button
---@param text string
local function ShowButtonTooltip(button, text)
	GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
	GameTooltip:SetText(text, 1, 1, 1, 1, true)
	GameTooltip:Show()
end

---@param button Button?
local function HideButtonTooltip(button)
	if button and GameTooltip:IsOwned(button) then
		GameTooltip:Hide()
	end
end

---@param button Button
---@param text string
local function BindTooltip(button, text)
	button:SetScript("OnEnter", function(target)
		ShowButtonTooltip(target, text)
	end)
	button:SetScript("OnLeave", HideButtonTooltip)
end

-- Delete's tooltip reads the armed state. Arming happens on a click while the pointer already rests on the button, so
-- UpdateButtons repaints an owned tooltip through here instead of leaving the unarmed text until the pointer returns.
---@param button Button
local function ShowDeleteTooltip(button)
	ShowButtonTooltip(button, Window.deleteArmed and L["Click again to delete"] or L["Deletes this macro"])
end

---@param frame Frame
---@return MacroAssistHeader
local function BuildHeader(frame)
	local header = CreateFrame("Frame", nil, frame) --[[@as MacroAssistHeader]]
	header:SetHeight(HEADER_HEIGHT)
	local button = CreateFrame("Button", nil, header)
	button:SetSize(HEADER_ICON_FRAME, HEADER_ICON_FRAME)
	button:SetPoint("TOPLEFT", header, "TOPLEFT", 0, 0)
	button:RegisterForDrag("LeftButton")
	header.iconButton = button
	local border = button:CreateTexture(nil, "ARTWORK")
	border:SetAllPoints(button)
	-- art-ok: a square icon frame on the square icon button
	border:SetTexture(WHITE_ICON_FRAME)
	border:SetVertexColor(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, 1)
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetSize(HEADER_ICON, HEADER_ICON)
	icon:SetPoint("CENTER", button, "CENTER", 0, 0)
	icon:SetTexCoord(ICON_TEXCOORD[1], ICON_TEXCOORD[2], ICON_TEXCOORD[3], ICON_TEXCOORD[4])
	header.icon = icon
	local name = header:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	name:SetPoint("TOPLEFT", button, "TOPRIGHT", 8, -1)
	name:SetPoint("RIGHT", header, "RIGHT", -RENAME_WIDTH - GAP, 0)
	name:SetJustifyH("LEFT")
	name:SetWordWrap(false)
	header.name = name
	-- In picker mode the same line is the macro's name field, so Rename keeps renaming in place.
	local nameEdit = CreateFrame("EditBox", nil, header)
	nameEdit:SetPoint("TOPLEFT", button, "TOPRIGHT", 8, 0)
	nameEdit:SetPoint("RIGHT", header, "RIGHT", -RENAME_WIDTH - GAP, 0)
	nameEdit:SetHeight(20)
	nameEdit:SetFontObject("GameFontNormalLarge")
	nameEdit:SetAutoFocus(false)
	nameEdit:SetMaxLetters(16)
	nameEdit:SetTextInsets(0, 0, 0, 0)
	nameEdit:SetJustifyH("LEFT")
	nameEdit:SetTextColor(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b)
	nameEdit:Hide()
	header.nameEdit = nameEdit
	local meta = header:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	meta:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -3)
	meta:SetPoint("RIGHT", header, "RIGHT", -RENAME_WIDTH - GAP, 0)
	meta:SetJustifyH("LEFT")
	meta:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
	header.meta = meta
	local rename = CreateFrame("Button", nil, header, "SharedButtonSmallTemplate")
	rename:SetSize(RENAME_WIDTH, RENAME_HEIGHT)
	rename:SetPoint("RIGHT", header, "RIGHT", 0, 0)
	rename:SetText(L["Rename"])
	header.rename = rename
	button:SetScript("OnDragStart", function()
		-- PickupMacro is protected in combat, as for the list rows.
		if Window.selected and not InCombatLockdown() then
			PickupMacro(Window.selected)
		end
	end)
	button:SetScript("OnClick", function()
		Window:TogglePicker()
	end)
	BindTooltip(button, L["Drag to your action bars"])
	return header
end

-- The "What it does" panel at the bottom of the code surface. It is a plain frame over the surface, with one row per
-- click and modifier branch; the window fills it from ns.ExplainCases whenever the editor's text changes.
---@param parent Frame
---@return MacroAssistExplainPanel
local function BuildExplainPanel(parent)
	local panel = CreateFrame("Frame", nil, parent) --[[@as MacroAssistExplainPanel]]
	panel:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", EXPLAIN_INSET, EXPLAIN_BOTTOM)
	panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -EXPLAIN_INSET, EXPLAIN_BOTTOM)
	panel:SetHeight(1)
	panel:SetFrameLevel(parent:GetFrameLevel() + 6)
	local background = panel:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints(panel)
	background:SetColorTexture(0.035, 0.035, 0.04, 0.98)
	panel.rule = panel:CreateTexture(nil, "BORDER")
	panel.rule:SetColorTexture(1, 1, 1, 0.08)
	panel.rule:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
	panel.rule:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, 0)
	panel.rule:SetHeight(1)
	panel.title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	panel.title:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -EXPLAIN_TITLE_TOP)
	panel.title:SetText(L["What it does"])
	panel.rows = {}
	for index = 1, EXPLAIN_ROWS do
		local chip = panel:CreateTexture(nil, "ARTWORK")
		chip:SetColorTexture(1, 1, 1, 0.08)
		local key = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		key:SetJustifyH("CENTER")
		key:SetWordWrap(false)
		local text = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		text:SetJustifyH("LEFT")
		text:SetWordWrap(false)
		text:SetTextColor(0.8, 0.8, 0.8)
		panel.rows[index] = { chip = chip, key = key, text = text }
	end
	panel:Hide()
	return panel
end

-- Where the window sits: the place the player last dropped it, kept in the saved variables from UIParent's TOPLEFT,
-- else over Blizzard's MacroFrame while it is open, else where the panel manager puts a left-area panel. A loaded
-- MacroFrame has no position until the panel manager first shows it, so a window hung from it then is off screen. The
-- default covers the Spellbook and Character pane, so the player can drag the window by its frame (the title bar or
-- any edge; rows and the editor keep their own drags). MacroFrame itself is never moved.
---@param frame Frame
local function Place(frame)
	local db = type(MacroAssistForeverDB) == "table" and MacroAssistForeverDB or nil
	local saved = db and type(db.position) == "table" and db.position or nil
	frame:ClearAllPoints()
	if saved and type(saved.x) == "number" and type(saved.y) == "number" then
		frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", saved.x, saved.y)
	elseif MacroFrame and MacroFrame:IsShown() then
		frame:SetPoint("TOPLEFT", MacroFrame, "TOPLEFT", 0, 0)
	else
		frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", LEFT_PANEL_X, LEFT_PANEL_Y)
	end
end

-- The window's resize limits: never smaller than its own layout, never larger than the screen less a margin. Given
-- the placed window, a drag also stops at the screen's right and bottom edges, so the grip never leaves the screen
-- and the drop keeps the top-left where Place puts it.
---@param frame Frame?
---@return number minWidth
---@return number minHeight
---@return number maxWidth
---@return number maxHeight
local function SizeBounds(frame)
	local screenWidth = UIParent:GetWidth() or WINDOW_WIDTH
	local width = math.floor(screenWidth - GRIP.screenMargin)
	local height = math.floor((UIParent:GetHeight() or WINDOW_HEIGHT) - GRIP.screenMargin)
	local left, top = frame and frame:GetLeft(), frame and frame:GetTop()
	if left and top then
		width = math.min(width, math.floor(screenWidth - left))
		height = math.min(height, math.floor(top))
	end
	return WINDOW_WIDTH, WINDOW_HEIGHT, math.max(WINDOW_WIDTH, width), math.max(WINDOW_HEIGHT, height)
end

-- The size the player last left the window at, kept in the saved variables and clamped to the bounds, so a smaller
-- screen or a larger UI scale never opens it past the edge. A missing or malformed size is the window's own.
---@param frame Frame
local function Resize(frame)
	local minWidth, minHeight, maxWidth, maxHeight = SizeBounds()
	frame:SetResizeBounds(minWidth, minHeight, maxWidth, maxHeight)
	local db = type(MacroAssistForeverDB) == "table" and MacroAssistForeverDB or nil
	local saved = db and type(db.size) == "table" and db.size or {}
	local width = type(saved.width) == "number" and saved.width or WINDOW_WIDTH
	local height = type(saved.height) == "number" and saved.height or WINDOW_HEIGHT
	frame:SetSize(math.min(maxWidth, math.max(minWidth, width)), math.min(maxHeight, math.max(minHeight, height)))
end

-- The grip in the bottom-right corner. A left drag sizes the window from that corner and the drop is saved; a
-- right-click goes back to the window's own size. Everything inside is anchored on both sides, so it follows.
---@param frame Frame
---@return Button
local function BuildGrip(frame)
	local grip = CreateFrame("Button", nil, frame)
	grip:SetSize(GRIP.size, GRIP.size)
	grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -GRIP.inset, GRIP.inset)
	grip:SetHitRectInsets(-GRIP.reach, -GRIP.reach, -GRIP.reach, -GRIP.reach)
	-- The set's plain state is a dark navy triangle that vanishes on the frame, so the grip rests on its light-edged
	-- state and hovering adds the same art on top, as the game's chat grip brightens on hover.
	-- art-ok: the square 8x8 atlas filling the square button at twice its size
	grip:SetNormalAtlas("uitools-icon-window-resize-over")
	-- art-ok: the same square art, drawn additively over the rest state
	grip:SetHighlightAtlas("uitools-icon-window-resize-over", "ADD")
	-- art-ok: the same set's square pressed state, as above
	grip:SetPushedAtlas("uitools-icon-window-resize-down")
	grip:RegisterForClicks("RightButtonUp")
	grip:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" then
			frame:SetResizeBounds(SizeBounds(frame))
			frame:StartSizing("BOTTOMRIGHT", true)
		end
	end)
	grip:SetScript("OnMouseUp", function(_, button)
		if button ~= "LeftButton" then
			return
		end
		frame:StopMovingOrSizing()
		local width, height = frame:GetSize()
		if type(MacroAssistForeverDB) == "table" and width and height then
			MacroAssistForeverDB.size = { width = math.floor(width + 0.5), height = math.floor(height + 0.5) }
		end
		-- Sizing from the bottom-right corner leaves the top-left where it was; anchor it back where Place keeps it.
		Place(frame)
	end)
	grip:SetScript("OnClick", function()
		if type(MacroAssistForeverDB) == "table" then
			MacroAssistForeverDB.size = {}
		end
		Resize(frame)
		Place(frame)
	end)
	grip:SetScript("OnEnter", function(target)
		ShowButtonTooltip(
			target,
			L["Drag to resize the window. Its size is kept for next time. Right-click to go back to the normal size."]
		)
	end)
	grip:SetScript("OnLeave", HideButtonTooltip)
	return grip
end

---@return table
function Window.Create()
	if Window.frame then
		return Window
	end
	local template = "ButtonFrameTemplate"
	local frame = CreateFrame("Frame", "MacroAssistForeverFrame", UIParent, template) --[[@as MacroAssistFrame]]
	frame:Hide()
	Window.frame = frame
	-- Escape closes it when it stands alone; over Blizzard's panel, the panel's own close has already hidden it.
	table.insert(UISpecialFrames, "MacroAssistForeverFrame")
	frame:SetResizable(true)
	Resize(frame)
	frame:SetFrameStrata("HIGH")
	Place(frame)
	frame:SetFrameLevel(10)
	frame:EnableMouse(true)
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function(self)
		self:StartMoving()
	end)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local left, top = self:GetLeft(), self:GetTop()
		local parentTop = UIParent:GetTop()
		if not (left and top and parentTop) then
			return
		end
		if type(MacroAssistForeverDB) == "table" then
			MacroAssistForeverDB.position = { x = left - (UIParent:GetLeft() or 0), y = top - parentTop }
		end
		Place(self)
	end)
	frame.TitleContainer.TitleText:SetText(L["Macros"])
	-- art-ok: the addon's square icon file in the template's round portrait, as Blizzard's portraits take one
	frame.PortraitContainer.portrait:SetTexture(ns.Icon)
	frame.Inset:Hide()
	frame.resizeGrip = BuildGrip(frame)
	frame.CloseButton:SetScript("OnClick", function()
		Window.ClosePanel()
	end)
	BindTooltip(frame.CloseButton, L["Closes the window. Edits are saved out of combat; use Cancel to discard them."])

	local name = ns.Readable(UnitName("player")) or L["General"] -- multi-value: ns.Readable drops the realm
	---@type MacroAssistTab[]
	local tabs = {}
	for index = 1, 2 do
		-- A Button, so the gamepad's SmartNavigation scan never reads a Frame's mouse scripts; the template owns
		-- the square side-tab art, its mask and the checked ring. The tabs hang off the window's right edge, as
		-- the spellbook's and Professions' do, so the list and editor keep the whole window width.
		local tab = CreateFrame("Button", nil, frame, "LargeSideTabButtonTemplate") --[[@as MacroAssistTab]]
		tab:SetID(index)
		if index == 1 then
			tab:SetPoint("TOPLEFT", frame, "TOPRIGHT", SIDE_TAB_X, -SIDE_TAB_TOP)
			-- art-ok: a square icon in the square LargeSideTabButtonTemplate sizes for it
			tab.Icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
			tab.tooltipText = L["General"]
		else
			tab:SetPoint("TOP", tabs[1], "BOTTOM", 0, -SIDE_TAB_GAP)
			tab.tooltipText = L["%s's Macros"]:format(name)
		end
		tab:SetFillToInterior(true)
		tab:SetScript("OnClick", function()
			Window:SelectTab(index)
		end)
		tabs[index] = tab
	end
	frame.Tabs = tabs
	Window:UpdatePortrait()

	local searchBox = CreateFrame("EditBox", nil, frame, "SearchBoxTemplate") --[[@as MacroAssistSearchBox]]
	searchBox:SetSize(SEARCH_WIDTH, SEARCH_HEIGHT)
	searchBox:SetPoint("TOPLEFT", frame, "TOPLEFT", LIST_LEFT + SEARCH_LEFT, SEARCH_TOP)
	searchBox.Instructions:SetText(L["Search macros"])
	searchBox:HookScript("OnTextChanged", function(edit)
		Window:SetFilter(edit:GetText() or "")
	end)
	frame.searchBox = searchBox

	-- The count sits at the list column's right edge, right of the search box, as "9/30".
	local count = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	count:SetPoint("RIGHT", frame, "TOPLEFT", LIST_LEFT + LIST_WIDTH, SEARCH_TOP - SEARCH_HEIGHT / 2)
	count:SetSize(COUNT_WIDTH, SEARCH_HEIGHT)
	count:SetJustifyH("RIGHT")
	count:SetWordWrap(false)
	count:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
	frame.count = count

	-- The list keeps its width and grows with the window's height, down to the footer.
	local listInset = CreateFrame("Frame", nil, frame, "InsetFrameTemplate")
	listInset:SetPoint("TOPLEFT", frame, "TOPLEFT", LIST_LEFT, LIST_TOP)
	listInset:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", LIST_LEFT, BOTTOM_OFFSET)
	listInset:SetWidth(LIST_WIDTH)
	-- A right-click on the list's empty space opens the list's menu, so hidden macros can be shown even when every
	-- row is hidden. A left drag there still moves the window, as it did before the list took the mouse.
	listInset:EnableMouse(true)
	listInset:SetScript("OnMouseUp", function(_, button)
		if button == "RightButton" then
			Window:OpenListMenu(listInset)
		end
	end)
	listInset:RegisterForDrag("LeftButton")
	listInset:SetScript("OnDragStart", function()
		frame:GetScript("OnDragStart")(frame)
	end)
	listInset:SetScript("OnDragStop", function()
		frame:GetScript("OnDragStop")(frame)
	end)
	frame.listInset = listInset

	local scrollBox = CreateFrame("Frame", nil, listInset, "WowScrollBoxList") --[[@as MacroAssistScrollBox]]
	scrollBox:SetPoint("TOPLEFT", listInset, "TOPLEFT", INSET_PADDING, -INSET_PADDING)
	scrollBox:SetPoint(
		"BOTTOMRIGHT",
		listInset,
		"BOTTOMRIGHT",
		-(SCROLL_WIDTH + SCROLL_GAP + SCROLL_RIGHT_PADDING),
		INSET_PADDING
	)
	local scrollBar = CreateFrame("EventFrame", nil, listInset, "MinimalScrollBar")
	scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", SCROLL_GAP, 0)
	scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", SCROLL_GAP, 0)
	local view = CreateScrollBoxListLinearView()
	view:SetElementExtent(ROW_HEIGHT)
	view:SetElementInitializer("MacroAssistRowTemplate", function(row, data)
		---@cast row MacroAssistRow
		Window:InitializeRow(row, data)
	end)
	ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox --[[@as ScrollBoxListMixin]], scrollBar, view)
	frame.scrollBox = scrollBox
	frame.scrollBar = scrollBar
	local empty = listInset:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	empty:SetPoint("LEFT", listInset, "LEFT", 12, 0)
	empty:SetPoint("RIGHT", listInset, "RIGHT", -12, 0)
	empty:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
	empty:Hide()
	frame.empty = empty

	local header = BuildHeader(frame)
	header:SetPoint("TOPLEFT", frame, "TOPLEFT", LIST_LEFT + LIST_WIDTH + COLUMN_GAP, HEADER_TOP)
	header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", INSET_RIGHT, HEADER_TOP)
	frame.header = header

	local editorSurface = CreateFrame("Frame", nil, frame, "MacroAssistInsetTemplate") --[[@as Frame]]
	editorSurface:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -GAP)
	editorSurface:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", INSET_RIGHT, BOTTOM_OFFSET + STATUS_HEIGHT)
	frame.editorSurface = editorSurface

	local statusBar = CreateFrame("Frame", nil, frame)
	statusBar:SetPoint("TOPLEFT", editorSurface, "BOTTOMLEFT", STATUS_INSET, 0)
	statusBar:SetPoint("TOPRIGHT", editorSurface, "BOTTOMRIGHT", -STATUS_INSET, 0)
	statusBar:SetHeight(STATUS_HEIGHT)
	statusBar:EnableMouse(false)
	frame.statusBar = statusBar

	local new = CreateFrame("Button", nil, frame, "SharedButtonSmallTemplate")
	new:SetSize(BUTTON_WIDTH, BUTTON_HEIGHT)
	new:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", LIST_LEFT, 8)
	new:SetText(L["New"])
	local delete = CreateFrame("Button", nil, frame, "SharedButtonSmallTemplate")
	delete:SetSize(DELETE_WIDTH, BUTTON_HEIGHT)
	delete:SetPoint("LEFT", new, "RIGHT", FOOTER_GAP, 0)
	delete:SetText(L["Delete"])
	delete:SetScript("OnEnter", function(button)
		ShowDeleteTooltip(button)
	end)
	delete:SetScript("OnLeave", HideButtonTooltip)
	local history = CreateFrame("Button", nil, frame, "SharedButtonSmallTemplate")
	history:SetSize(HISTORY_WIDTH, BUTTON_HEIGHT)
	history:SetPoint("LEFT", delete, "RIGHT", FOOTER_GAP, 0)
	history:SetText(L["History"])
	local import = CreateFrame("Button", nil, frame, "SharedButtonSmallTemplate")
	import:SetSize(IMPORT_WIDTH, BUTTON_HEIGHT)
	import:SetPoint("LEFT", history, "RIGHT", FOOTER_GAP, 0)
	import:SetText(L["Import"])
	local recipes = CreateFrame("Button", nil, frame, "SharedButtonSmallTemplate")
	recipes:SetSize(RECIPES_WIDTH, BUTTON_HEIGHT)
	recipes:SetPoint("LEFT", import, "RIGHT", FOOTER_GAP, 0)
	recipes:SetText(L["Recipes"])
	local characters = CreateFrame("Button", nil, frame, "SharedButtonSmallTemplate")
	characters:SetSize(CHARACTERS_WIDTH, BUTTON_HEIGHT)
	characters:SetPoint("LEFT", recipes, "RIGHT", FOOTER_GAP, 0)
	characters:SetText(L["Characters"])
	local save = CreateFrame("Button", nil, frame, "SharedButtonSmallTemplate")
	save:SetSize(BUTTON_WIDTH, BUTTON_HEIGHT)
	save:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", GRIP.footerRight, 8)
	save:SetText(L["Save"])
	save:SetMotionScriptsWhileDisabled(true)
	BindTooltip(save, L["Saves your edits now. Closing the window also saves them out of combat."])
	local cancel = CreateFrame("Button", nil, frame, "SharedButtonSmallTemplate")
	cancel:SetSize(BUTTON_WIDTH, BUTTON_HEIGHT)
	cancel:SetPoint("RIGHT", save, "LEFT", -FOOTER_GAP, 0)
	cancel:SetText(L["Cancel"])
	cancel:SetMotionScriptsWhileDisabled(true)
	BindTooltip(cancel, L["Discards your unsaved edits. Closing the window or pressing Escape saves them instead."])

	frame.deleteButton = delete
	frame.historyButton = history
	frame.importButton = import
	frame.charactersButton = characters
	frame.recipesButton = recipes
	frame.newButton = new
	frame.saveButton = save
	frame.cancelButton = cancel

	Window.tab = 1
	Window.dirty = false
	Window.drafts = {}
	Window.filter = ""
	Window.scrollOffsets = {}
	Window.deleteArmed = false
	Window.selected = nil
	Window.historySelected = nil
	Window.combat = false
	Window.picking = false
	Window.pendingName = nil
	Window.pendingIcon = nil
	Window.slots = {}

	frame.explainPanel = BuildExplainPanel(editorSurface)
	frame.editor = ns.Editor.Create(editorSurface, statusBar)
	frame.history = ns.HistoryPanel.Create(frame)
	frame.importPanel = ns.ImportPanel.Create(frame, function(body)
		Window:ImportMacro(body)
	end)
	frame.recipesPanel = ns.RecipesPanel.Create(frame, function(body)
		Window:ImportMacro(body)
	end)
	frame.shortenPanel = ns.ShortenPanel.Create(frame, function(text)
		Window:ApplyShorten(text)
	end)
	local characterPanel = CreateFrame("Frame", nil, frame, "ButtonFrameTemplate")
	characterPanel:Hide()
	characterPanel:SetPoint("TOPLEFT", frame, "TOPLEFT", 70, -70)
	characterPanel:SetSize(COPY.width, COPY.height)
	characterPanel:SetFrameLevel(frame:GetFrameLevel() + 20)
	characterPanel:SetFrameStrata("DIALOG")
	characterPanel:SetToplevel(true)
	characterPanel:EnableMouse(true)
	characterPanel.TitleContainer.TitleText:SetText(L["Copy from another character"])
	-- art-ok: the addon's square icon file in the template's round portrait, as Blizzard's portraits take one
	characterPanel.PortraitContainer.portrait:SetTexture(ns.Icon)
	characterPanel.Inset:Hide()
	local selectedSource
	local selectedTarget
	local replaceArmed = false
	local currentCharacter = frame.currentCharacter
	local function destinationFor(scope)
		local current = currentCharacter or ns.CharacterMacros.CaptureCurrent(MacroAssistForeverDB)
		-- Nil only before the client names the character, when no snapshot of this character exists yet.
		local record = current and MacroAssistForeverDB.characters[current]
		if not record then
			return {}
		end
		record[scope] = record[scope] or {}
		return record[scope]
	end
	local function FindDestination(scope, targetName)
		local account, characterCount = GetNumMacros()
		account, characterCount = account or 0, characterCount or 0
		local first = scope == "character" and (MAX_ACCOUNT + 1) or 1
		local last = scope == "character" and (MAX_ACCOUNT + characterCount) or account
		for index = first, last do
			if GetMacroInfo(index) == targetName then
				return index
			end
		end
	end

	local status = characterPanel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	status:SetPoint("TOPLEFT", 14, -COPY.statusTop)
	status:SetPoint("TOPRIGHT", characterPanel, "TOPRIGHT", -14, -COPY.statusTop)
	status:SetHeight(COPY.statusHeight)
	status:SetJustifyH("LEFT")
	status:SetJustifyV("TOP")
	status:SetWordWrap(true)
	characterPanel.status = status

	local sourceScroll = CreateFrame("Frame", nil, characterPanel, "WowScrollBoxList") --[[@as MacroAssistCharacterScroll]]
	sourceScroll:SetPoint("TOPLEFT", 14, -COPY.sourceTop)
	sourceScroll:SetPoint("BOTTOMRIGHT", -COPY.scrollRight, COPY.sourceBottom)
	local sourceBar = CreateFrame("EventFrame", nil, characterPanel, "MinimalScrollBar")
	sourceBar:SetPoint("TOPLEFT", sourceScroll, "TOPRIGHT", 6, 0)
	sourceBar:SetPoint("BOTTOMLEFT", sourceScroll, "BOTTOMRIGHT", 6, 0)
	local sourceView = CreateScrollBoxListLinearView()
	sourceView:SetElementExtent(30)
	local sourceProvider = CreateDataProvider() --[[@as DataProviderMixin]]
	characterPanel.sourceScroll = sourceScroll

	-- The copy's changed lines, one wrapped row each: the macro's name, then the old line in red and the incoming line
	-- in green. The inset scrolls, so a long body is read in full instead of being cut off at a fixed line count.
	local diffInset = CreateFrame("Frame", nil, characterPanel, "InsetFrameTemplate")
	diffInset:SetPoint("TOPLEFT", COPY.inset, -COPY.diffTop)
	diffInset:SetPoint("BOTTOMRIGHT", -COPY.inset, COPY.diffBottom)
	local diffScroll = CreateFrame("Frame", nil, diffInset, "WowScrollBoxList") --[[@as MacroAssistCharacterScroll]]
	diffScroll:SetPoint("TOPLEFT", COPY.diffInset, -COPY.diffInset)
	diffScroll:SetPoint("BOTTOMRIGHT", -(COPY.scrollWidth + COPY.scrollGap + COPY.diffInset), COPY.diffInset)
	local diffBar = CreateFrame("EventFrame", nil, diffInset, "MinimalScrollBar")
	diffBar:SetPoint("TOPLEFT", diffScroll, "TOPRIGHT", COPY.scrollGap, 0)
	diffBar:SetPoint("BOTTOMLEFT", diffScroll, "BOTTOMRIGHT", COPY.scrollGap, 0)
	local diffView = CreateScrollBoxListLinearView()
	diffView:SetElementExtentCalculator(function(_, data)
		return data.height
	end)
	diffView:SetElementInitializer("MacroAssistDiffRowTemplate", function(row, data)
		---@cast row MacroAssistDiffRow
		local colour = data.kind == "old" and COPY.red
			or data.kind == "new" and COPY.green
			or data.kind == "name" and COPY.gold
			or MUTED
		row.Text:SetFontObject("MacroAssistMono")
		row.Text:SetText((data.text or ""):gsub("|", "||"))
		row.Text:SetTextColor(colour[1], colour[2], colour[3])
	end)
	ScrollUtil.InitScrollBoxListWithScrollBar(diffScroll, diffBar, diffView)
	local diffProvider = CreateDataProvider() --[[@as DataProviderMixin]]
	characterPanel.diffScroll = diffScroll
	local measure = diffInset:CreateFontString(nil, "ARTWORK", "MacroAssistMono")
	measure:SetWidth(COPY.textWidth)
	measure:SetJustifyH("LEFT")
	measure:SetWordWrap(true)
	measure:Hide()
	local function DiffRowHeight(text)
		measure:SetText((text or ""):gsub("|", "||"))
		local height = measure:GetStringHeight()
		if type(height) ~= "number" or height <= 0 then
			return 19
		end
		return math.ceil(height) + COPY.rowPadding
	end
	local function ShowDiff(rows)
		diffProvider:Flush()
		for _, row in ipairs(rows or {}) do
			local prefix = row.kind == "old" and "- " or row.kind == "new" and "+ " or ""
			local text = prefix .. (row.text or "")
			diffProvider:Insert({ kind = row.kind, text = text, height = DiffRowHeight(text) })
		end
		diffScroll:SetDataProvider(diffProvider --[[@as DataProviderMixin]], ScrollBoxConstants.RetainScrollPosition)
	end

	local keep, replace
	local function setActionState()
		local usable = selectedSource ~= nil and not (Window.combat == true or InCombatLockdown())
		if keep and keep.SetEnabled then
			keep:SetEnabled(usable)
		end
		if replace and replace.SetEnabled then
			replace:SetEnabled(usable)
		end
		-- A confirmed Replace never survives combat: the macro it would write may have changed while the panel waited.
		if replaceArmed and not usable then
			replaceArmed = false
			replace:SetText(L["Replace"])
		end
	end

	-- The source selection freezes its destination scope, so a later click cannot replace a macro on another tab that
	-- the player never saw.
	local function PreviewSource(source, scope)
		selectedSource = source
		selectedTarget = scope
		replaceArmed = false
		replace:SetText(L["Replace"])
		status:SetText(L["Choose Keep both or Replace."])
		local destination = destinationFor(scope)
		local plan = ns.CharacterMacros.PlanMacro(source, destination, true)
		local existing
		for _, macro in ipairs(destination) do
			if plan.conflicts[1] and macro.name == plan.conflicts[1].name then
				existing = macro
				break
			end
		end
		ShowDiff(ns.CharacterMacros.Diff(source.macro, existing))
		setActionState()
	end
	local function SelectSource(source)
		PreviewSource(source, Window.tab == 2 and "character" or "general")
	end
	sourceView:SetElementInitializer("SharedButtonSmallTemplate", function(button, source)
		button:SetSize(390, 26)
		button:SetText(
			source.record.name
				.. " - "
				.. source.record.realm
				.. " • "
				.. source.scope
				.. " • "
				.. source.macro.name
		)
		button:SetScript("OnClick", function()
			SelectSource(source)
		end)
	end)
	ScrollUtil.InitScrollBoxListWithScrollBar(sourceScroll, sourceBar, sourceView)
	local function closeCharacters()
		characterPanel:Hide()
		selectedSource = nil
		selectedTarget = nil
		replaceArmed = false
		status:SetText("")
		ShowDiff({})
		if replace then
			replace:SetText(L["Replace"])
		end
		setActionState()
	end
	characterPanel.CloseButton:SetScript("OnClick", function()
		closeCharacters()
	end)
	local function refreshSources()
		selectedSource = nil
		selectedTarget = nil
		replaceArmed = false
		replace:SetText(L["Replace"])
		local current = currentCharacter or ns.CharacterMacros.CaptureCurrent(MacroAssistForeverDB)
		sourceProvider:Flush()
		for _, source in ipairs(ns.CharacterMacros.Macros(MacroAssistForeverDB, current)) do
			sourceProvider:Insert(source)
		end
		local hasSources = sourceProvider:GetSize() > 0
		status:SetText(hasSources and L["Choose a macro to copy."] or L["No other character macros available"])
		ShowDiff({})
		setActionState()
		sourceScroll:SetDataProvider(
			sourceProvider --[[@as DataProviderMixin]],
			ScrollBoxConstants.RetainScrollPosition
		)
	end
	local function copySelected(keepBoth, replaceConflicts)
		if not selectedSource or not selectedTarget or InCombatLockdown() then
			return
		end
		if not Window:SaveCurrent() then
			status:SetText(L["Save the macro before copying."])
			return
		end
		local scope = selectedTarget
		local destination = destinationFor(scope)
		local plan = ns.CharacterMacros.PlanMacro(selectedSource, destination, keepBoth)
		local created
		for _, macro in ipairs(plan.create) do
			-- The client keeps macro indexes in name order, so a new name is made unique in the whole store and the
			-- index CreateMacro returns is the one the editor selects, as New and Import already do.
			local copiedName = ns.CharacterMacros.UniqueName(macro.name, function(candidate)
				return Window.FindMacro(Window, candidate) ~= nil
			end)
			local actual = Window:WriteCreate(copiedName, macro.icon, macro.body, scope == "character")
			if not actual then
				status:SetText(L["Macro limit reached"])
				return
			end
			created = actual
		end
		local replaced = false
		if replaceConflicts then
			for _, macro in ipairs(plan.conflicts) do
				local index = FindDestination(scope, macro.name)
				if not index or not Window:WriteMacro(index, macro.name, macro.icon, macro.body) then
					status:SetText(L["The macro was not replaced."])
					return
				end
				if index == Window.selected then
					replaced = true
				end
			end
		end
		if created then
			-- A create can move the selected macro; select the created one before the next edit can land on it.
			Window.drafts[created] = nil
			Window.selected = created
			Window.dirty = false
			Window.pendingName = nil
			Window.pendingIcon = nil
			Window:LoadSelected()
		elseif replaced then
			-- Replace edited the selected macro's store but not the editor, and RefreshList has no reason to reload the
			-- same index. Take the live body before the next Save can write the text the player no longer sees.
			Window.drafts[Window.selected] = nil
			Window.dirty = false
			Window.pendingName = nil
			Window.pendingIcon = nil
			Window:LoadSelected()
		end
		closeCharacters()
		Window:RefreshList()
	end
	keep = CreateFrame("Button", nil, characterPanel, "SharedButtonSmallTemplate")
	keep:SetSize(COPY.buttonWidth, COPY.buttonHeight)
	keep:SetPoint("BOTTOMLEFT", 14, COPY.buttonBottom)
	keep:SetText(L["Keep both"])
	keep:SetScript("OnClick", function()
		copySelected(true, false)
	end)
	replace = CreateFrame("Button", nil, characterPanel, "SharedButtonSmallTemplate")
	replace:SetSize(COPY.buttonWidth, COPY.buttonHeight)
	replace:SetPoint("BOTTOMRIGHT", -14, COPY.buttonBottom)
	replace:SetText(L["Replace"])
	replace:SetScript("OnClick", function()
		if not replaceArmed then
			replaceArmed = true
			replace:SetText(L["Confirm"])
			status:SetText(L["Click again to replace"])
			return
		end
		copySelected(false, true)
	end)
	setActionState()
	characterPanel:Hide()
	frame.charactersPanel = characterPanel
	frame.refreshCharacterSources = refreshSources
	frame.refreshCharacterPreview = function()
		if characterPanel:IsShown() and selectedSource and selectedTarget then
			PreviewSource(selectedSource, selectedTarget)
		end
	end
	frame.closeCharacters = closeCharacters
	frame.updateCharacters = setActionState
	local lastWidth
	editorSurface:SetScript("OnSizeChanged", function(_, width)
		if width > 1 and width ~= lastWidth and frame:IsShown() then
			lastWidth = width
			frame.editor:RefreshAll()
		end
	end)
	frame.editor.onEdited = function()
		Window:OnTextEdited()
	end
	frame.editor.onExplain = function()
		Window:UpdateExplain()
	end
	frame.editor.onShorten = function()
		Window:OpenShorten()
	end
	frame.editor.onEscape = function()
		if not Window.ClosePanel() then
			frame.editor.edit:ClearFocus()
		end
	end
	frame.picker = ns.IconPicker.Create(frame, editorSurface, frame.editor)
	frame.picker.onPick = function(icon)
		Window:SetPendingIcon(icon)
	end
	frame.picker.onEscape = function()
		Window:LeavePicker()
	end
	header.nameEdit:SetScript("OnTextChanged", function(edit)
		Window:OnNameEdited(edit:GetText() or "")
	end)
	header.nameEdit:SetScript("OnEscapePressed", function()
		Window:LeavePicker()
	end)
	header.nameEdit:SetScript("OnEnterPressed", function(edit)
		edit:ClearFocus()
	end)

	header.rename:SetScript("OnClick", function()
		if Window.picking then
			Window:LeavePicker()
		else
			Window:OpenPicker(true)
		end
	end)
	delete:SetScript("OnClick", function()
		Window:Delete()
	end)
	history:SetScript("OnClick", function()
		Window:OpenHistory()
	end)
	import:SetScript("OnClick", function()
		Window:OpenImport()
	end)
	characters:SetScript("OnClick", function()
		Window:SaveCurrent()
		if Window.picking then
			Window:LeavePicker()
		end
		Window:CloseRecipes()
		if frame.importPanel and frame.importPanel:IsShown() then
			ns.ImportPanel.Close(frame.importPanel)
		end
		if frame.shortenPanel and frame.shortenPanel:IsShown() then
			ns.ShortenPanel.Close(frame.shortenPanel)
		end
		if frame.history and frame.history:IsShown() then
			frame.history:Hide()
		end
		currentCharacter = frame.currentCharacter
		refreshSources()
		characterPanel:Show()
	end)
	recipes:SetScript("OnClick", function()
		Window:OpenRecipes()
	end)
	new:SetScript("OnClick", function()
		Window:New()
	end)
	save:SetScript("OnClick", function()
		Window:Save()
	end)
	cancel:SetScript("OnClick", function()
		Window:Cancel()
	end)

	frame:SetScript("OnEvent", function(_, event, ...)
		Window:OnEvent(event, ...)
	end)
	frame:SetScript("OnShow", function()
		Window:OnShow()
	end)
	frame:SetScript("OnHide", function()
		Window:OnHide()
	end)

	SelectTabArt(tabs[1], true)
	SelectTabArt(tabs[2], false)
	Window:RefreshList()
	Window:UpdateExplain()
	return Window
end

-- While paired, put Blizzard's close button over ours without changing its parent or click handler.
-- A player click reaches the panel manager in Blizzard's context, so it can remove gamepad bindings immediately.
function Window.AttachToMacroFrame()
	local frame = Window.frame
	if not frame or not MacroFrame then
		return
	end
	Place(frame)
	frame:SetFrameStrata("HIGH")
	frame:SetFrameLevel(MacroFrame:GetFrameLevel() + 10)
	local close = MacroFrame.CloseButton
	close:ClearAllPoints()
	close:SetPoint("CENTER", frame.CloseButton, "CENTER")
	close:SetIgnoreParentAlpha(true)
	-- The client sorts a top-level window's children by that window's own raise order, not their frame level, so the
	-- button needs a strata above ours; Core takes the top-level flag off Blizzard's panel so the strata counts.
	close:SetFrameStrata("DIALOG")
	close:SetFrameLevel(frame.CloseButton:GetFrameLevel() + 1)
end

-- Blizzard's close button stands in for ours while paired, so Core hooks its hover here without touching its click
-- handler or writing any field on it (WFA-38).
---@param button Button?
function Window.HookCloseTooltip(button)
	if not button or type(button.HookScript) ~= "function" then
		return
	end
	button:HookScript("OnEnter", function(target)
		if Window.frame and Window.frame:IsShown() then
			ShowButtonTooltip(
				target,
				L["Closes the window. Edits are saved out of combat; use Cancel to discard them."]
			)
		end
	end)
	button:HookScript("OnLeave", HideButtonTooltip)
end

-- The character tab is the player's own portrait, drawn by the client into the tab's square icon; UNIT_PORTRAIT_UPDATE
-- redraws it when the portrait changes (a haircut, a barbershop visit) and every show starts from the current one.
function Window:UpdatePortrait()
	local tabs = self.frame and self.frame.Tabs
	local tab = tabs and tabs[2]
	if not tab then
		return
	end
	SetPortraitTexture(tab.Icon, "player")
	tab:SetFillToInterior(true)
end

---@param row MacroAssistRow
---@param data table
function Window:InitializeRow(row, data)
	row.macroIndex = data.index
	-- art-ok: a square macro icon in the square icon slot
	row.Icon:SetTexture(data.icon)
	row.Icon:SetTexCoord(ICON_TEXCOORD[1], ICON_TEXCOORD[2], ICON_TEXCOORD[3], ICON_TEXCOORD[4])
	row.Name:SetText(data.name or "")
	local summary = data.summary or ""
	local slots = self.slots and self.slots[data.index]
	if not slots or #slots == 0 then
		summary = summary ~= "" and L["%s • Not on a bar"]:format(summary) or L["Not on a bar"]
	end
	if data.hidden then
		summary = L["Hidden • %s"]:format(summary)
	end
	row.Summary:SetText(summary)
	row.Summary:SetTextColor(ROW_MUTED[1], ROW_MUTED[2], ROW_MUTED[3])
	row:SetAlpha(data.hidden and HIDDEN_ALPHA or 1)
	local selected = data.index == self.selected
	row.Selected:SetShown(selected)
	row.SelectedBar:SetShown(selected)
	row.IconFrame:SetVertexColor(
		selected and NORMAL_FONT_COLOR.r or 0.45,
		selected and NORMAL_FONT_COLOR.g or 0.45,
		selected and NORMAL_FONT_COLOR.b or 0.45
	)
	if selected then
		row.Name:SetTextColor(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b)
	else
		row.Name:SetTextColor(1, 1, 1)
	end
	row.Highlight:Hide()
	row:RegisterForDrag("LeftButton")
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row:SetScript("OnClick", function(_, button)
		if button == "RightButton" then
			Window:OpenRowMenu(row, data.key, data.name, data.hidden)
		else
			Window:SelectMacro(row.macroIndex)
		end
	end)
	row:SetScript("OnDragStart", function()
		-- PickupMacro is protected: in combat the game blocks the call and reports an action failed.
		if InCombatLockdown() then
			return
		end
		PickupMacro(row.macroIndex)
	end)
	row:SetScript("OnEnter", function()
		row.Highlight:Show()
	end)
	row:SetScript("OnLeave", function()
		row.Highlight:Hide()
	end)
end

---@param index integer
function Window:SelectTab(index)
	if index == self.tab then
		return
	end
	-- The copy dialog's diff and its armed Replace belong to the tab that was open when the source was picked. Close
	-- it here so a tab switch cannot confirm a write against a macro the player never saw.
	if self.frame and self.frame.closeCharacters then
		self.frame.closeCharacters()
	end
	if self.picking then
		self:LeavePicker()
	end
	local scrollBox = self.frame and self.frame.scrollBox
	if scrollBox and scrollBox.GetDerivedScrollOffset then
		local offset = scrollBox:GetDerivedScrollOffset()
		if type(offset) == "number" then
			self.scrollOffsets[self.tab] = offset
		end
	end
	self:LeaveSelected()
	self.tab = index
	self.deleteArmed = false
	for tabIndex, tab in ipairs(self.frame.Tabs) do
		SelectTabArt(tab, tabIndex == index)
	end
	self:RefreshList(self.scrollOffsets[index])
end

-- The search box filters on the name and the summary as the player types, without regard to case. The match is a
-- plain substring, so a space in the box matches the space between two summary words.
---@param text string
function Window:SetFilter(text)
	local filter = type(text) == "string" and text or ""
	if filter == self.filter then
		return
	end
	self.filter = filter
	self:RefreshList()
end

---@return integer base
---@return integer count
---@return integer maximum
function Window:TabBounds()
	local numAccount, numCharacter = GetNumMacros()
	numAccount, numCharacter = numAccount or 0, numCharacter or 0
	if self.tab == 1 then
		return 0, numAccount, MAX_ACCOUNT
	end
	return MAX_ACCOUNT, numCharacter, MAX_CHARACTER
end

-- One tab's macros in the client's order, each with its live index, as Core/MacroOrder.lua reads them.
---@param tab integer
---@return { name: string, index: integer }[]
function Window.TabMacros(_, tab)
	local numAccount, numCharacter = GetNumMacros()
	local base = tab == 1 and 0 or MAX_ACCOUNT
	local count = (tab == 1 and numAccount or numCharacter) or 0
	local macros = {}
	for index = 1, count do
		macros[index] = { name = GetMacroInfo(base + index) or "", index = base + index }
	end
	return macros
end

-- The tab's saved order and hidden set: the General tab's is shared, a character tab's belongs to this character.
---@param tab integer
---@return MacroAssistOrderRecord
function Window:OrderRecord(tab)
	local characterKey = ForeverCore.CharacterKey()
	if tab == 2 and (type(characterKey) ~= "string" or characterKey == "") then
		-- The client has not named the character yet: keep one unsaved record for the session, so a move or hide
		-- from the menu lands in the record the list reads.
		self.unnamedOrder = self.unnamedOrder or ns.MacroOrder.Record({}, 2, nil)
		return self.unnamedOrder
	end
	return ns.MacroOrder.Record(MacroAssistForeverDB, tab, characterKey)
end

-- Shows the macro at a live index again if the player hid it, for a flow that selects it on purpose.
---@param index integer
function Window:Unhide(index)
	local tab = self:TabForIndex(index)
	local base = tab == 1 and 0 or MAX_ACCOUNT
	local key = ns.MacroOrder.Keys(self:TabMacros(tab))[index - base]
	if key then
		ns.MacroOrder.SetHidden(self:OrderRecord(tab), key, false)
	end
end

-- Carries the tab's order and hidden set across a write that added, removed or renamed one macro, given the tab's
-- macros from before it and the positions it changed.
---@param tab integer
---@param before table[]
---@param removed integer?
---@param added integer?
function Window:FollowOrder(tab, before, removed, added)
	ns.MacroOrder.Follow(self:OrderRecord(tab), before, self:TabMacros(tab), removed, added)
end

---@param description ForeverMenuDescription
---@param text string
local function MenuTooltip(description, text)
	description:SetTooltip(function(tooltip)
		tooltip:AddLine(text, 1, 1, 1, true)
	end)
end

-- The entries every list menu ends with: show or leave out hidden macros, and put the tab back in the game's order.
---@param root ForeverMenuDescription
function Window.AddListEntries(_, root)
	MenuTooltip(
		root:CreateCheckbox(L["Show hidden macros"], function()
			return Window.showHidden == true
		end, function()
			Window.showHidden = not Window.showHidden
			Window:RefreshList()
		end),
		L["Lists hidden macros too, dimmed, so you can unhide them."]
	)
	MenuTooltip(
		root:CreateButton(L["Reset order"], function()
			ns.MacroOrder.Reset(Window:OrderRecord(Window.tab))
			Window:RefreshList()
		end),
		L["Puts this tab's macros back in the game's order. Hidden macros stay hidden."]
	)
end

-- The list's own menu, from a right-click on its empty space.
---@param owner Region
function Window.OpenListMenu(_, owner)
	ForeverCore.ContextMenu(owner, function(_, root)
		Window:AddListEntries(root)
	end)
end

-- A row's menu: move the macro in this list, hide or unhide it, then the list's own entries. Moving and hiding only
-- change our saved order, never the macro store, so they work in combat too.
---@param row Frame
---@param key string
---@param name string
---@param hidden boolean?
function Window:OpenRowMenu(row, key, name, hidden)
	local tab = self.tab
	ForeverCore.ContextMenu(row, function(_, root)
		local record = Window:OrderRecord(tab)
		local macros = Window:TabMacros(tab)
		local canUp, canDown = ns.MacroOrder.CanMove(macros, record, key, Window.showHidden)
		root:CreateTitle(name)
		for _, move in ipairs({
			{ L["Move to top"], "top", canUp },
			{ L["Move up"], "up", canUp },
			{ L["Move down"], "down", canDown },
			{ L["Move to bottom"], "bottom", canDown },
		}) do
			root:CreateButton(move[1], function()
				ns.MacroOrder.Move(record, Window:TabMacros(tab), key, move[2], Window.showHidden)
				Window:RefreshList()
			end):SetEnabled(move[3])
		end
		root:CreateDivider()
		if hidden then
			MenuTooltip(
				root:CreateButton(L["Unhide"], function()
					ns.MacroOrder.SetHidden(record, key, false)
					Window:RefreshList()
				end),
				L["Shows this macro in the list again."]
			)
		else
			MenuTooltip(
				root:CreateButton(L["Hide"], function()
					ns.MacroOrder.SetHidden(record, key, true)
					Window:RefreshList()
				end),
				L["Hides this macro from this list only. It still works on your action bars and key bindings."]
			)
		end
		root:CreateDivider()
		Window:AddListEntries(root)
	end)
end

---@param keepScrollOffset number? the scroll offset to restore after a tab switch
function Window:RefreshList(keepScrollOffset)
	if not self.frame then
		return
	end
	local base, count, maximum = self:TabBounds()
	self.count = count
	self.base = base
	self.maximum = maximum
	-- The list draws in the player's order with hidden macros left out (Core/MacroOrder.lua), so the position kept
	-- across a refresh is the macro's place in that list. A selected macro the list does not show, such as one just
	-- hidden, gives way to the first macro it does.
	local record = self:OrderRecord(self.tab)
	local shown = ns.MacroOrder.Display(self:TabMacros(self.tab), record, self.showHidden)
	local position = self.desiredPosition
	if not position then
		for index, entry in ipairs(shown) do
			if entry.macro.index == self.selected then
				position = index
				break
			end
		end
	end
	position = position and math.max(1, math.min(position, #shown)) or 1
	self.desiredPosition = nil
	if not shown[position] or shown[position].macro.index ~= self.selected then
		-- Leaving the selection can save a rename, which moves every index after it, so read the list again after.
		self:LeaveSelected()
		shown = ns.MacroOrder.Display(self:TabMacros(self.tab), record, self.showHidden)
		position = math.max(1, math.min(position, #shown))
	end
	self.shown = shown
	if #shown == 0 then
		self.deleteArmed = false
		self.selected = nil
		self.dirty = false
		self.pendingName = nil
		self.pendingIcon = nil
		if self.picking then
			self:LeavePicker()
		end
		self.frame.editor:SetText("")
	else
		local newSelected = shown[position].macro.index
		if newSelected ~= self.selected then
			self.selected = newSelected
			self:LoadSelected()
		end
	end

	local needle = (self.filter or ""):lower()
	local selectedRow
	local provider = CreateDataProvider() --[[@as DataProviderMixin]]
	-- A summary is a pure function of the body, and a refresh (UPDATE_MACROS, a tab switch, a filter)
	-- otherwise re-parses every macro the player has. Each refresh keeps only the summaries of the
	-- bodies it listed, so edits and deleted macros do not pile up.
	local previous, summaries = self.summaryCache or {}, {}
	for _, entry in ipairs(shown) do
		local actual = entry.macro.index
		local name, icon, body = GetMacroInfo(actual)
		local bodyText = body or ""
		local summary = name and (summaries[bodyText] or previous[bodyText]) or nil
		if summary == nil then
			summary = name and ns.ExplainSummary(bodyText) or ""
		end
		if name then
			summaries[bodyText] = summary
		end
		if actual == self.selected and self.pendingIcon ~= nil then
			icon = self.pendingIcon
		end
		if name and (needle == "" or name:lower():find(needle, 1, true) or summary:lower():find(needle, 1, true)) then
			provider:Insert({
				index = actual,
				key = entry.key,
				hidden = entry.hidden,
				name = name,
				icon = icon,
				summary = summary,
			})
			if actual == self.selected then
				selectedRow = provider:GetSize()
			end
		end
	end
	self.summaryCache = summaries
	self.frame.scrollBox:SetDataProvider(provider, ScrollBoxConstants.RetainScrollPosition)
	self.frame.empty:SetText(
		count == 0 and L["No macros yet. Press New to make one."]
			or #shown == 0 and L["Every macro on this tab is hidden. Right-click the list to show them."]
			or L["No macros match your search."]
	)
	self.frame.empty:SetShown(provider:GetSize() == 0)
	if self.frame.scrollBox.ForEachFrame then
		self.frame.scrollBox:ForEachFrame(function(row)
			---@cast row MacroAssistRow
			local selected = row.macroIndex == self.selected
			row.Selected:SetShown(selected)
			row.SelectedBar:SetShown(selected)
			row.IconFrame:SetVertexColor(
				selected and NORMAL_FONT_COLOR.r or 0.45,
				selected and NORMAL_FONT_COLOR.g or 0.45,
				selected and NORMAL_FONT_COLOR.b or 0.45
			)
			if selected then
				row.Name:SetTextColor(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b)
			else
				row.Name:SetTextColor(1, 1, 1)
			end
		end)
	end
	if keepScrollOffset ~= nil and self.frame.scrollBox.ScrollToOffset then
		self.frame.scrollBox:ScrollToOffset(keepScrollOffset, true)
	elseif selectedRow and self.frame.scrollBox.ScrollToElementDataIndex then
		self.frame.scrollBox:ScrollToElementDataIndex(selectedRow, ScrollBoxConstants.AlignNearest)
	elseif needle ~= "" and self.frame.scrollBox.ScrollToBegin then
		self.frame.scrollBox:ScrollToBegin(true)
	end
	self:UpdateHeader()
	self:UpdateButtons()
	self:RefreshHistory()
end

function Window:LoadSelected()
	self.pendingName = nil
	self.pendingIcon = nil
	if not self.selected then
		self.dirty = false
		self.frame.editor:SetText("")
		return
	end
	local draft = self.drafts[self.selected]
	if draft then
		self.dirty = true
		self.frame.editor:SetText(draft)
	else
		local _, _, body = GetMacroInfo(self.selected)
		self.dirty = false
		self.frame.editor:SetText(body or "")
	end
	self.deleteArmed = false
	self:UpdateHeader()
	self:UpdateButtons()
end

function Window:LeaveSelected()
	if not self.selected then
		return
	end
	if self.dirty then
		if InCombatLockdown() then
			self.drafts[self.selected] = self.frame.editor:GetText()
		elseif not self:SaveCurrent() then
			-- The write was refused, so the edit stays a draft instead of disappearing with the selection.
			self.drafts[self.selected] = self.frame.editor:GetText()
		end
	end
end

-- The clock a snapshot's time is stamped with: the client's server clock, so the History list's times match the
-- player's.
---@param _ MacroAssistWindow
---@return number
function Window.Now(_)
	if type(GetServerTime) == "function" then
		return GetServerTime()
	end
	return 0
end

---@param _ MacroAssistWindow
---@param index integer
---@return integer tab
function Window.TabForIndex(_, index)
	return index > MAX_ACCOUNT and 2 or 1
end

-- Every macro write goes through here, so a snapshot always lands in SavedVariables before the store changes. A
-- rename moves the macro's whole history to the new name, so it is not lost when the name changes.
---@param index integer
---@param name string?
---@param icon any
---@param body string?
---@return boolean
---@return integer? actualIndex
function Window:WriteMacro(index, name, icon, body)
	if InCombatLockdown() then
		return false
	end
	-- The client stores at most 255 characters and silently cuts a longer body, so a write it would truncate is
	-- refused here and the editor says why. An edit of the name or icon alone passes no body and is unaffected.
	if type(body) == "string" and ns.Length(body) > ns.MacroLimit then
		if self.frame and self.frame.editor then
			self.frame.editor:Notice(
				L["Macro is %d characters; the limit is %d. Nothing was saved."]:format(ns.Length(body), ns.MacroLimit)
			)
		end
		return false
	end
	local oldName, oldIcon, oldBody = ns.StoredMacro(index)
	local snapshot
	local previousRecord
	if oldName then
		-- The pre-write record, so a refused edit puts back its metadata and entries exactly, including an oldest
		-- entry the snapshot's limit evicted.
		local record = MacroAssistForeverDB.history and MacroAssistForeverDB.history[oldName]
		if record then
			previousRecord = {}
			for field, value in pairs(record) do
				previousRecord[field] = value
			end
			previousRecord.entries = {}
			for entryIndex, entry in ipairs(record.entries or {}) do
				previousRecord.entries[entryIndex] = entry
			end
		end
		snapshot = ns.History.Snapshot(MacroAssistForeverDB, {
			name = oldName,
			icon = oldIcon,
			body = oldBody,
			tab = self:TabForIndex(index),
		}, self:Now())
	end
	-- The client keeps macros in name order, so EditMacro returns the macro's new index after a rename. The caller
	-- gets both the write result and the live index, because keeping the old one leaves Save pointing at whichever
	-- macro moved into it. A result with no live index is a refused write, not a success on the old index, and the
	-- snapshot taken before it is rolled back so a refusal leaves no history entry.
	local tab = self:TabForIndex(index)
	-- A rename moves the macro in the client's order; the tab's macros from before it let the list order follow.
	local before = name and oldName and name ~= oldName and self:TabMacros(tab) or nil
	local actual = EditMacro(index, name, icon, body)
	if type(actual) ~= "number" or actual <= 0 then
		if oldName and snapshot then
			MacroAssistForeverDB.history[oldName] = previousRecord
		end
		return false
	end
	if before then
		ns.History.Rename(MacroAssistForeverDB, oldName, name)
		local base = tab == 1 and 0 or MAX_ACCOUNT
		self:FollowOrder(tab, before, index - base, actual - base)
	end
	return true, actual
end

-- A new macro's starting state is snapshotted before the create; a create the client refuses leaves no record.
---@param name string
---@param icon any
---@param body string?
---@param character boolean
---@return integer?
function Window:WriteCreate(name, icon, body, character)
	if InCombatLockdown() then
		return nil
	end
	local db = MacroAssistForeverDB
	local snapshot = ns.History.Snapshot(db, {
		name = name,
		icon = icon,
		body = body or "",
		tab = character and 2 or 1,
	}, self:Now())
	local tab = character and 2 or 1
	local before = self:TabMacros(tab)
	local actual = CreateMacro(name, icon, body, character)
	-- A full list may refuse with nil or 0 depending on the client; 0 is truthy in Lua, so both mean no macro.
	if type(actual) ~= "number" or actual <= 0 then
		ns.History.Remove(db, name, snapshot)
		return nil
	end
	self:FollowOrder(tab, before, nil, actual - (character and MAX_ACCOUNT or 0))
	return actual
end

-- A delete writes too, and its snapshot is the macro's last live state, so the Deleted section can restore it.
---@param index integer
---@return boolean
function Window:WriteDelete(index)
	if InCombatLockdown() then
		return false
	end
	local name, icon, body = ns.StoredMacro(index)
	if name then
		ns.History.Snapshot(MacroAssistForeverDB, {
			name = name,
			icon = icon,
			body = body,
			tab = self:TabForIndex(index),
		}, self:Now())
	end
	local tab = self:TabForIndex(index)
	local before = self:TabMacros(tab)
	DeleteMacro(index)
	self:FollowOrder(tab, before, index - (tab == 1 and 0 or MAX_ACCOUNT), nil)
	return true
end

function Window:SaveCurrent()
	if not self.selected then
		return true
	end
	local pending = self:HasPending()
	if not self.dirty and not pending then
		return true
	end
	local name, icon, body = ns.StoredMacro(self.selected)
	if pending then
		name = self:PendingName() or name
		icon = self.pendingIcon or icon
	end
	local ok, actual = self:WriteMacro(self.selected, name, icon, self.dirty and self.frame.editor:GetText() or body)
	if not ok then
		return false
	end
	if actual and actual ~= self.selected then
		-- A rename across another macro's name moved the selected macro. Follow the live index so this editor and
		-- the next Save stay on the macro the player renamed, not on its old neighbour.
		self.drafts[self.selected] = nil
		self.selected = actual
	end
	self.drafts[self.selected] = nil
	self.dirty = false
	self.pendingName = nil
	self.pendingIcon = nil
	self:UpdateHeader()
	self:UpdateButtons()
	return true
end

---@param actual integer
function Window:SelectMacro(actual)
	if actual == self.selected then
		return
	end
	if self.picking then
		self:LeavePicker()
	end
	local wasSelected = self.selected
	self:LeaveSelected()
	local nowSelected = self.selected
	-- Leaving the old selection can save a rename, and the client then moves that macro to its alphabetical index.
	-- The clicked row's index was read before that move, so shift the target by exactly the interval the selected
	-- macro crossed: the rows it passed move one place toward the old index.
	if wasSelected and nowSelected and wasSelected ~= nowSelected then
		if wasSelected < actual and actual <= nowSelected then
			actual = actual - 1
		elseif nowSelected <= actual and actual < wasSelected then
			actual = actual + 1
		end
	end
	self.selected = actual
	self:LoadSelected()
	self:RefreshList()
end

-- The macro index a slot holds. A macro whose text starts with a spell the client knows reports that spell's ID with
-- subType "spell" (ActionButton.lua:1028-1033 and AssistedCombatManager.lua:203-213 both read it as a spell ID), so the
-- ID is not the macro. What the client shows on a macro action button is the macro's name (ActionButton.lua:615-616),
-- and GetMacroIndexByName turns that name back into the index GetMacroInfo uses. Only a macro with no recognised spell
-- reports its index as the ID, so the ID is used only when the subType does not say it is a spell.
---@param slot integer
---@param id any
---@param subType any
---@return integer?
local function MacroIndexFor(slot, id, subType)
	if type(GetActionText) == "function" and type(GetMacroIndexByName) == "function" then
		local textOk, text = pcall(GetActionText, slot)
		if textOk and type(text) == "string" and text ~= "" then
			local indexOk, index = pcall(GetMacroIndexByName, text)
			if indexOk and type(index) == "number" and index > 0 then
				return index
			end
		end
	end
	if subType ~= "spell" and type(id) == "number" and id > 0 then
		return id
	end
	return nil
end

-- Which action slots hold which macro, rebuilt from the client when a bar, binding or macro changes. A slot's macro
-- comes from the name the client shows, never from GetActionInfo's ID when that ID is a spell. A slot with no Blizzard
-- binding is still shown by its number, without a key.
function Window:RebuildBars()
	local slots = {}
	if type(GetActionInfo) ~= "function" then
		self.slots = slots
		return
	end
	for slot = 1, ACTION_SLOTS do
		local ok, kind, id, subType = pcall(GetActionInfo, slot)
		if ok and kind == "macro" then
			local index = MacroIndexFor(slot, id, subType)
			if index then
				local binding = ns.Bars.Binding(slot)
				local key
				if binding and type(GetBindingKey) == "function" then
					local keyOk, bound = pcall(GetBindingKey, binding)
					if keyOk and type(bound) == "string" and bound ~= "" then
						key = bound
						if type(GetBindingText) == "function" then
							local textOk, text = pcall(GetBindingText, bound, "KEY_")
							if textOk and type(text) == "string" and text ~= "" then
								key = text
							end
						end
					end
				end
				local list = slots[index] or {}
				list[#list + 1] = { slot = slot, key = key }
				slots[index] = list
			end
		end
	end
	self.slots = slots
end

-- The header's second line: the tab, then every slot the selected macro sits in and the key that presses it.
---@param index integer
---@return string
function Window:BarText(index)
	local tab = self.tab == 1 and L["General macro"] or L["Character macro"]
	local list = self.slots and self.slots[index]
	if not list or #list == 0 then
		return L["%s, not on a bar"]:format(tab)
	end
	local text = tab
	for _, entry in ipairs(list) do
		if entry.key then
			text = L["%s, slot %d (%s)"]:format(text, entry.slot, entry.key)
		else
			text = L["%s, slot %d"]:format(text, entry.slot)
		end
	end
	return text
end

function Window:UpdateHeader()
	local frame = self.frame
	local header = frame.header
	frame.count:SetText(L["%d/%d"]:format(self.count or 0, self.maximum or 0))
	header.rename:SetText(self.picking and L["Back to code"] or L["Rename"])
	if not self.selected then
		-- art-ok: clears the square header icon
		header.icon:SetTexture(nil)
		header.name:SetText(L["No macro selected"])
		header.nameEdit:Hide()
		header.name:Show()
		header.meta:SetText("")
		return
	end
	local name, icon = GetMacroInfo(self.selected)
	if self.pendingIcon ~= nil then
		icon = self.pendingIcon
	end
	local shownName = self.pendingName or name or L["No macro selected"]
	-- art-ok: a square macro icon in the square header slot
	header.icon:SetTexture(icon)
	header.name:SetText(shownName)
	header.meta:SetText(self:BarText(self.selected))
	if self.picking then
		header.name:Hide()
		header.nameEdit:Show()
		if header.nameEdit:GetText() ~= shownName then
			header.nameEdit:SetText(shownName)
		end
	else
		header.nameEdit:Hide()
		header.name:Show()
	end
end

-- The macro's name as it will be saved: the client forbids a quote in a macro name, as the old picker did.
---@return string?
function Window:PendingName()
	local name = self.pendingName
	if type(name) ~= "string" then
		return nil
	end
	return (name:gsub('"', ""))
end

---@return boolean
function Window:HasPending()
	if not self.selected then
		return false
	end
	local name, icon = ns.StoredMacro(self.selected)
	if name and self:PendingName() and self:PendingName() ~= name then
		return true
	end
	return self.pendingIcon ~= nil and not ns.Icons.Same(self.pendingIcon, icon)
end

---@param icon any
function Window:SetPendingIcon(icon)
	if not self.selected then
		return
	end
	self.pendingIcon = icon
	-- art-ok: a square macro icon in the square header slot
	self.frame.header.icon:SetTexture(icon)
	self.frame.picker:SetSelected(icon)
	self.frame.scrollBox:ForEachFrame(function(row)
		---@cast row MacroAssistRow
		if row.macroIndex == self.selected then
			-- art-ok: a square macro icon in the square icon slot
			row.Icon:SetTexture(icon)
		end
	end)
	self:UpdateButtons()
end

---@param text string
function Window:OnNameEdited(text)
	self.pendingName = type(text) == "string" and text or ""
	self:UpdateButtons()
end

function Window:OpenPicker(focusName)
	if not self.selected or InCombatLockdown() then
		return
	end
	local name, icon = ns.StoredMacro(self.selected)
	if not name then
		return
	end
	self:CloseRecipes()
	if self.pendingName == nil then
		self.pendingName = name
	end
	self.picking = true
	local className = UnitClass("player")
	self.frame.picker:Open(self.pendingIcon or icon, self.frame.editor:GetText(), className)
	self.frame.editorSurface:Hide()
	-- The picker has its own status strip over the same row; the editor's text and counter would show through it.
	self.frame.statusBar:Hide()
	self:UpdateHeader()
	self:UpdateButtons()
	if focusName then
		self.frame.header.nameEdit:SetFocus()
		self.frame.header.nameEdit:HighlightText()
	end
end

-- Back to code and Escape leave the picker but keep the pending name and icon, as an edited body is kept.
function Window:LeavePicker()
	if not self.picking then
		return
	end
	self.picking = false
	self.frame.picker:Close()
	self.frame.editorSurface:Show()
	self.frame.statusBar:Show()
	self.frame.editor:Focus()
	self:UpdateHeader()
	self:UpdateButtons()
end

function Window:TogglePicker()
	if self.picking then
		self:LeavePicker()
	else
		self:OpenPicker()
	end
end

-- Whether a spell the macro names takes a target: a spell with a range does, one without (Call Pet, an Aspect) does
-- not. nil for a name the client does not know as a spell, such as an item, so the panel keeps its target phrase.
---@param name string
---@return boolean?
local function SpellTakesTarget(name)
	if not (C_Spell and C_Spell.GetSpellInfo and C_Spell.SpellHasRange) or not C_Spell.GetSpellInfo(name) then
		return nil
	end
	return C_Spell.SpellHasRange(name) == true
end

-- Fill the "What it does" panel from the current text. No cases means no panel at all, never an empty one. The panel
-- is anchored to the bottom of the code surface, which keeps the full height of the right column.
function Window:UpdateExplain()
	local frame = self.frame
	if not frame or not frame.explainPanel or not frame.editor then
		return
	end
	local panel = frame.explainPanel
	local cases = ns.ExplainCases(frame.editor:GetText(), SpellTakesTarget)
	if #cases == 0 then
		panel:Hide()
		return
	end
	panel:SetHeight(EXPLAIN_ROW_TOP + #cases * EXPLAIN_ROW_HEIGHT + EXPLAIN_TITLE_TOP)
	for index, row in ipairs(panel.rows) do
		local case = cases[index]
		if case then
			row.chip:Show()
			row.key:Show()
			row.text:Show()
			row.key:SetText(case.key)
			local keyWidth = row.key:GetStringWidth() + 12
			local y = -(EXPLAIN_ROW_TOP + (index - 1) * EXPLAIN_ROW_HEIGHT)
			row.chip:ClearAllPoints()
			row.chip:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, y)
			row.chip:SetSize(keyWidth, 16)
			row.key:ClearAllPoints()
			row.key:SetPoint("LEFT", row.chip, "LEFT", 0, 0)
			row.key:SetWidth(keyWidth)
			row.text:ClearAllPoints()
			row.text:SetPoint("LEFT", row.chip, "LEFT", EXPLAIN_KEY_GAP, 0)
			row.text:SetPoint("RIGHT", panel, "RIGHT", -10, 0)
			row.text:SetText(case.text)
		else
			row.chip:Hide()
			row.key:Hide()
			row.text:Hide()
		end
	end
	panel:Show()
end

function Window:UpdateButtons()
	if not self.frame then
		return
	end
	local combat = self.combat == true
	local hasMacro = self.selected ~= nil
	local pending = self:HasPending()
	local changed = self.dirty or pending
	self.frame.deleteButton:SetEnabled(hasMacro and not combat)
	self.frame.deleteButton:SetText(self.deleteArmed and L["Confirm"] or L["Delete"])
	if GameTooltip:IsOwned(self.frame.deleteButton) then
		ShowDeleteTooltip(self.frame.deleteButton)
	end
	self.frame.historyButton:SetEnabled(true)
	self.frame.importButton:SetEnabled((self.count or 0) < (self.maximum or 0) and not combat)
	self.frame.newButton:SetEnabled((self.count or 0) < (self.maximum or 0) and not combat)
	self.frame.saveButton:SetEnabled(changed and not combat)
	self.frame.cancelButton:SetEnabled(changed)
	self.frame.header.rename:SetEnabled(hasMacro and not combat)
	self.frame.header.rename:SetText(self.picking and L["Back to code"] or L["Rename"])
	if self.frame.updateCharacters then
		self.frame.updateCharacters()
	end
	if self.frame.history:IsShown() then
		self.frame.history:UpdateButtons()
	end
	if self.frame.importPanel then
		ns.ImportPanel.SetCombat(self.frame.importPanel, combat)
	end
	local full = self.count ~= nil and self.maximum ~= nil and self.count >= self.maximum
	if self.frame.recipesPanel then
		ns.RecipesPanel.SetState(self.frame.recipesPanel, combat, full)
	end
end

function Window:OnTextEdited()
	self.dirty = true
	self.deleteArmed = false
	self:UpdateButtons()
end

function Window:Save()
	if self:SaveCurrent() then
		self:RefreshList()
	end
end

function Window:Cancel()
	if self.drafts[self.selected] then
		self.drafts[self.selected] = nil
	end
	self.dirty = false
	self.deleteArmed = false
	self.pendingName = nil
	self.pendingIcon = nil
	if self.picking then
		self:LeavePicker()
	end
	self:LoadSelected()
	self:RefreshList()
	self:UpdateButtons()
end

function Window:Delete()
	local index = self.selected
	if not index or InCombatLockdown() then
		return
	end
	if not self.deleteArmed then
		self.deleteArmed = true
		self:UpdateButtons()
		return
	end
	if self.picking then
		self:LeavePicker()
	end
	-- DeleteMacro fires UPDATE_MACROS synchronously, and the handler may clear or move self.selected before this
	-- returns: the index captured above keeps the draft bookkeeping on the deleted macro.
	local oldPosition
	for position, entry in ipairs(self.shown or {}) do
		if entry.macro.index == index then
			oldPosition = position
		end
	end
	self:WriteDelete(index)
	self.drafts[index] = nil
	self.selected = nil
	self.dirty = false
	self.pendingName = nil
	self.pendingIcon = nil
	self.deleteArmed = false
	self.desiredPosition = oldPosition
	self:RefreshList()
end

-- The name New starts from, made unique against every macro on both tabs so the history key stays one macro.
---@return string
function Window.FreeName(_)
	local names = {}
	local account, character = GetNumMacros()
	account, character = account or 0, character or 0
	for index = 1, account do
		local name = GetMacroInfo(index)
		if name then
			names[name] = true
		end
	end
	for index = MAX_ACCOUNT + 1, MAX_ACCOUNT + character do
		local name = GetMacroInfo(index)
		if name then
			names[name] = true
		end
	end
	local base = L["New macro"]
	if not names[base] then
		return base
	end
	for suffix = 2, 999 do
		local candidate = base .. " " .. suffix
		if not names[candidate] then
			return candidate
		end
	end
	return base
end

function Window:New()
	if InCombatLockdown() then
		return
	end
	if not self:SaveCurrent() then
		return
	end
	if self.picking then
		self:LeavePicker()
	end
	self:CloseRecipes()
	local actual = self:WriteCreate(self:FreeName(), 134400, "", self.tab == 2)
	if not actual then
		return
	end
	self.drafts[actual] = nil
	self.selected = actual
	self.dirty = false
	self:LoadSelected()
	self:RefreshList()
	self:OpenPicker(true)
end

---@param _ MacroAssistWindow
---@param name string?
---@return integer?
function Window.FindMacro(_, name)
	if type(name) ~= "string" then
		return nil
	end
	local account, character = GetNumMacros()
	account, character = account or 0, character or 0
	for index = 1, account do
		if GetMacroInfo(index) == name then
			return index
		end
	end
	for index = MAX_ACCOUNT + 1, MAX_ACCOUNT + character do
		if GetMacroInfo(index) == name then
			return index
		end
	end
end

---@param _ MacroAssistWindow
---@return table<string, boolean>
function Window.LiveMacroNames(_)
	local live = {}
	local account, character = GetNumMacros()
	account, character = account or 0, character or 0
	for index = 1, account do
		local name = GetMacroInfo(index)
		if name then
			live[name] = true
		end
	end
	for index = MAX_ACCOUNT + 1, MAX_ACCOUNT + character do
		local name = GetMacroInfo(index)
		if name then
			live[name] = true
		end
	end
	return live
end

-- Recipes is a browse view: it reads the spellbook and never writes. Opening it closes the other popups so two
-- centered frames never sit on top of each other; Import still goes through Window:ImportMacro.
function Window:CloseRecipes()
	local frame = self.frame
	if frame and frame.recipesPanel and frame.recipesPanel:IsShown() then
		ns.RecipesPanel.Close(frame.recipesPanel)
	end
end

-- The Characters panel is this file's own, so the panels that open over the window close it the same way they close
-- each other, and it never stacks under one of them.
function Window:CloseCharacters()
	local frame = self.frame
	if frame and frame.closeCharacters then
		frame.closeCharacters()
	end
end

function Window:OpenRecipes()
	local frame = self.frame
	if not frame or not frame.recipesPanel then
		return
	end
	self:CloseCharacters()
	if self.picking then
		self:LeavePicker()
	end
	if frame.importPanel and frame.importPanel:IsShown() then
		ns.ImportPanel.Close(frame.importPanel)
	end
	if frame.shortenPanel and frame.shortenPanel:IsShown() then
		ns.ShortenPanel.Close(frame.shortenPanel)
	end
	if frame.history and frame.history:IsShown() then
		frame.history:Hide()
	end
	local full = self.count ~= nil and self.maximum ~= nil and self.count >= self.maximum
	ns.RecipesPanel.Open(frame.recipesPanel, self.combat == true, full)
end

-- The Import box only reads and checks pasted text. The macro itself is created through WriteCreate, with the same
-- snapshot and combat refusal as New, and then the icon picker opens for its name and icon.
function Window:OpenImport()
	local frame = self.frame
	if not frame or not frame.importPanel or InCombatLockdown() then
		return
	end
	if not self:SaveCurrent() then
		return
	end
	if self.picking then
		self:LeavePicker()
	end
	self:CloseRecipes()
	self:CloseCharacters()
	ns.ImportPanel.Open(frame.importPanel)
end

---@param body string
function Window:ImportMacro(body)
	if InCombatLockdown() then
		return
	end
	local classified = ns.Import.Classify(body)
	if classified.kind ~= "macro" or ns.Length(classified.body) > ns.MacroLimit then
		return
	end
	if not self:SaveCurrent() then
		return
	end
	if self.picking then
		self:LeavePicker()
	end
	local actual = self:WriteCreate(self:FreeName(), 134400, classified.body, self.tab == 2)
	if not actual then
		return
	end
	self.drafts[actual] = nil
	self.selected = actual
	self.dirty = false
	self:LoadSelected()
	self:RefreshList()
	self:OpenPicker(true)
end

-- Shorten is an edit, not a write: the preview shows the diff, Apply changes the editor text and marks it dirty, and
-- Save still goes through the usual macro write. Nothing here is refused in combat, because Save refuses on its own.
function Window:OpenShorten()
	local frame = self.frame
	if not frame or not frame.shortenPanel then
		return
	end
	if frame.importPanel and frame.importPanel:IsShown() then
		ns.ImportPanel.Close(frame.importPanel)
	end
	self:CloseRecipes()
	self:CloseCharacters()
	if self.picking then
		self:LeavePicker()
	end
	local old = frame.editor:GetText()
	local result = ns.Shorten(old)
	if result.text == old then
		return
	end
	ns.ShortenPanel.Open(frame.shortenPanel, old, result.text)
end

---@param text string
function Window:ApplyShorten(text)
	local editor = self.frame and self.frame.editor
	if not editor then
		return
	end
	editor:SetText(text)
	editor:Focus()
	self:OnTextEdited()
end

function Window:OpenHistory()
	local frame = self.frame
	if not frame or not frame.history then
		return
	end
	self:CloseRecipes()
	self:CloseCharacters()
	if not frame.history:IsShown() then
		self.historySelected = nil
	end
	frame.history:Refresh(self)
	frame.history:Show()
end

function Window:RefreshHistory()
	local frame = self.frame
	if frame and frame.history and frame.history:IsShown() then
		frame.history:Refresh(self)
	end
end

-- Restore writes the chosen snapshot through the same path as Save: the macro is edited when its name is live, and
-- created when the macro was deleted. In combat nothing is written.
---@param key string
---@param entry MacroAssistSnapshot
function Window:RestoreSnapshot(key, entry)
	if InCombatLockdown() then
		return
	end
	local db = MacroAssistForeverDB
	local record = db and db.history and db.history[key]
	local kind, actual = ns.History.Restore(entry, {
		inCombat = InCombatLockdown(),
		find = function(name)
			return self:FindMacro(name)
		end,
		edit = function(index, name, icon, body)
			return self:WriteMacro(index, name, icon, body)
		end,
		create = function(name, icon, body, character)
			return self:WriteCreate(name, icon, body, character)
		end,
		character = record ~= nil and record.tab == 2,
	})
	if not kind or not actual then
		self:RefreshHistory()
		return
	end
	local tab = record and record.tab or self:TabForIndex(actual)
	if tab ~= self.tab then
		self.tab = tab
		for tabIndex, button in ipairs(self.frame.Tabs) do
			SelectTabArt(button, tabIndex == tab)
		end
	end
	self.drafts[actual] = nil
	self:Unhide(actual)
	self.selected = actual
	self.dirty = false
	self.deleteArmed = false
	self.pendingName = nil
	self.pendingIcon = nil
	if self.picking then
		self:LeavePicker()
	end
	self:LoadSelected()
	self:RefreshList()
end

function Window:OnShow()
	local frame = self.frame
	MacroAssistForeverDB = MacroAssistForeverDB or {}
	frame.currentCharacter = ns.CharacterMacros.CaptureCurrent(MacroAssistForeverDB)
	for tab = 1, 2 do
		ns.MacroOrder.Prune(self:OrderRecord(tab), self:TabMacros(tab))
	end
	frame:RegisterEvent("UPDATE_MACROS")
	frame:RegisterEvent("PLAYER_REGEN_DISABLED")
	frame:RegisterEvent("PLAYER_REGEN_ENABLED")
	frame:RegisterEvent("SPELLS_CHANGED")
	frame:RegisterEvent("MODIFIER_STATE_CHANGED")
	frame:RegisterEvent("PLAYER_TARGET_CHANGED")
	frame:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
	frame:RegisterEvent("UNIT_PORTRAIT_UPDATE")
	frame:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
	frame:RegisterEvent("UPDATE_BINDINGS")
	ns.Context.Rebuild()
	self:RebuildBars()
	self.combat = InCombatLockdown()
	self.deleteArmed = false
	self:UpdatePortrait()
	frame.editor:RefreshAll()
	frame.editor:SetCombat(self.combat)
	self:RefreshList()
	self:UpdateButtons()
end

function Window:OnHide()
	local frame = self.frame
	if self.dirty or self:HasPending() then
		self:SaveCurrent()
	end
	if self.picking then
		self.picking = false
		frame.picker:Close()
		frame.editorSurface:Show()
		frame.statusBar:Show()
	end
	frame:UnregisterEvent("UPDATE_MACROS")
	frame:UnregisterEvent("PLAYER_REGEN_DISABLED")
	frame:UnregisterEvent("PLAYER_REGEN_ENABLED")
	frame:UnregisterEvent("SPELLS_CHANGED")
	frame:UnregisterEvent("MODIFIER_STATE_CHANGED")
	frame:UnregisterEvent("PLAYER_TARGET_CHANGED")
	frame:UnregisterEvent("UPDATE_MOUSEOVER_UNIT")
	frame:UnregisterEvent("UNIT_PORTRAIT_UPDATE")
	frame:UnregisterEvent("ACTIONBAR_SLOT_CHANGED")
	frame:UnregisterEvent("UPDATE_BINDINGS")
	frame.editor:ClearFocus()
	frame.editor:HideCompletion()
	HideButtonTooltip(frame.CloseButton)
	HideButtonTooltip(frame.header and frame.header.iconButton)
	HideButtonTooltip(frame.saveButton)
	HideButtonTooltip(frame.cancelButton)
	HideButtonTooltip(frame.deleteButton)
	HideButtonTooltip(frame.resizeGrip)
	if frame.Tabs then
		for _, tab in ipairs(frame.Tabs) do
			HideButtonTooltip(tab)
		end
	end
	if MacroFrame and MacroFrame.CloseButton then
		HideButtonTooltip(MacroFrame.CloseButton)
	end
	if frame.picker then
		frame.picker:Close()
	end
	if frame.history then
		frame.history:Hide()
	end
	if frame.importPanel and frame.importPanel:IsShown() then
		ns.ImportPanel.Close(frame.importPanel)
	end
	if frame.recipesPanel and frame.recipesPanel:IsShown() then
		ns.RecipesPanel.Close(frame.recipesPanel)
	end
	if frame.shortenPanel and frame.shortenPanel:IsShown() then
		ns.ShortenPanel.Close(frame.shortenPanel)
	end
	-- The copy dialog is a child of this frame; hide it explicitly so closing and reopening does not bring back a
	-- selection, an armed Replace, or an old error.
	if frame.closeCharacters then
		frame.closeCharacters()
	end
end

function Window:OnEvent(event, ...)
	local frame = self.frame
	if event == "UPDATE_MACROS" then
		MacroAssistForeverDB = MacroAssistForeverDB or {}
		ns.CharacterMacros.CaptureCurrent(MacroAssistForeverDB)
		self:RebuildBars()
		self:RefreshList()
		-- A macro write while the copy dialog is open invalidates its preview; rebuild it from the fresh snapshot so
		-- Confirm never overwrites a body the player was not shown.
		if frame.refreshCharacterPreview then
			frame.refreshCharacterPreview()
		end
	elseif event == "ACTIONBAR_SLOT_CHANGED" or event == "UPDATE_BINDINGS" then
		self:RebuildBars()
		self:RefreshList()
	elseif event == "UNIT_PORTRAIT_UPDATE" then
		local unit = ...
		if unit == "player" then
			self:UpdatePortrait()
		end
	elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
		self.combat = event == "PLAYER_REGEN_DISABLED"
		frame.editor:SetCombat(self.combat)
		self:UpdateButtons()
	elseif event == "SPELLS_CHANGED" then
		ns.Context.Rebuild()
		frame.editor:RefreshAll()
		if frame.picker and frame.picker:IsShown() then
			frame.picker:Refresh()
		end
		if frame.recipesPanel and frame.recipesPanel:IsShown() then
			ns.RecipesPanel.Refresh(frame.recipesPanel)
		end
		if frame.editor.popup:IsShown() then
			frame.editor:RefreshCompletions()
		end
	elseif
		event == "MODIFIER_STATE_CHANGED"
		or event == "PLAYER_TARGET_CHANGED"
		or event == "UPDATE_MOUSEOVER_UNIT"
	then
		frame.editor:UpdateStatus()
		if frame.editor.popup:IsShown() then
			frame.editor:RefreshCompletions()
		end
	end
end
