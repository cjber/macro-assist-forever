local _, ns = ...

if ns.broken then
	return
end

-- The macro editor: a real multi-line EditBox draws the caret and takes typing, while every visible string is an
-- overlay FontString built from ns.Highlight. The EditBox's own text is transparent, so colour codes never count
-- against its 255 letters. The caret, current-line highlight, gutter numbers, squiggles and popup all use the
-- EditBox's own cursor rect for the caret, the client's own row breaks for every visual row and the client's own
-- row pitch for the highlight, gutter and click rows, never an average glyph advance, a fixed column count or a
-- constant line height. Each measured row is drawn by its own FontString so a line wider than the editor never
-- depends on a second, differently shaped wrap.

local L = ns.L

local FONT_NAME = "MacroAssistMono"
local FONT_SIZE = 14
-- Extra space below each line (SetSpacing), so 14-unit text reads on 19-unit lines.
local LINE_SPACING = 5
local GUTTER_WIDTH = 34
local TEXT_INSET_LEFT = 0
local TEXT_INSET_RIGHT = 2
local TEXT_INSET_TOP = 0
local SQUIGGLE_HEIGHT = 4
local STATUS_METER_WIDTH = 90
local SHORTEN_WIDTH = 70
local SHORTEN_HEIGHT = 18
local POPUP_ROWS = 8
local POPUP_ROW_HEIGHT = 22
-- The popup is a flat dark panel with a 1-unit white edge, drawn from the client's white primitive instead of the
-- tooltip files the asset gate bans. Rows are inset by 4 units, the label starts 10 in, help at 130 and the live
-- value tag sits 10 from the right edge.
local POPUP_INSET_LEFT = 4
local POPUP_INSET_TOP = 4
local POPUP_INSET_RIGHT = 4
local POPUP_INSET_BOTTOM = 4
local POPUP_LABEL_X = 10
local POPUP_LABEL_WIDTH = 180
local POPUP_HELP_X = 194
local POPUP_TAG_WIDTH = 34
local POPUP_TAG_RIGHT = 10
-- The EditBox draws its text selection above the coloured overlay, so the selection colour must be translucent or it
-- hides the selected text. Gold matches the current-line highlight, stronger so a selection still reads as one.
local SELECTION_COLOR = { 1, 0.82, 0.2, 0.3 }

local COLOUR_CLOSE = "|r"
local COLOUR_GREEN = "|cff33ff99"
local COLOUR_RED = "|cffff4040"
local COLOUR_YELLOW = "|cffffd100"
local COLOUR_MUTED = "|cff9d9d9d"

-- The pitch of one editor row: the font's size plus the spacing between rows. The Recipes preview draws rows from
-- the same layout and font, so it takes the same pitch.
local LINE_HEIGHT = FONT_SIZE + LINE_SPACING

-- These client locales need CJK or Hangul glyphs that JetBrains Mono lacks.
local CHAT_FONT_LOCALES = { zhCN = true, zhTW = true, koKR = true }

---@param locale string
---@param chatFontPath string
---@return string
function ns.EditorFontPath(locale, chatFontPath)
	if CHAT_FONT_LOCALES[locale] then
		return chatFontPath
	end
	return "Interface/AddOns/MacroAssistForever/media/fonts/JetBrainsMono-Regular.ttf"
end

local function EnsureFont()
	if _G[FONT_NAME] then
		return
	end
	local font = CreateFont("MacroAssistMono")
	local chatFontPath = ChatFontNormal:GetFont()
	font:SetFont(ns.EditorFontPath(GetLocale(), chatFontPath), FONT_SIZE, "")
	font:SetJustifyH("LEFT")
	font:SetSpacing(LINE_SPACING)
end

---@param text string
---@param from integer
---@param to integer
---@return string
local function Replace(text, from, to, insert)
	return text:sub(1, from - 1) .. insert .. text:sub(to + 1)
end

-- One visual row: a logical line, or one of its client word-wrapped pieces. `from` and `to` are absolute byte
-- offsets in the whole macro; `to` is exclusive, so an empty row has from == to. `y` is the row's top inside the
-- text area, already multiplied by the measured line height.
---@class MacroAssistEditorRow
---@field line integer
---@field row integer
---@field from integer
---@field to integer
---@field text string
---@field y number

---@class MacroAssistTextMeasure
---@field width fun(text: string): number
---@field rowStarts? fun(line: string, width: number, rowHeight: number): integer[]? the client's row start bytes

-- A click that is waiting for the EditBox to report where it put the cursor. `row` is the visual row under the
-- pointer when the button went down, `upRow` the row on release, and `x` the pointer's offset from the edit's left
-- edge. `pending` is set when the live cursor position could not resolve the click, so the next cursor update gets
-- exactly one chance to place it, on the row the client's y reports.
---@class MacroAssistEditorClick
---@field row integer?
---@field upRow integer?
---@field x number?
---@field pending boolean?

---@class MacroAssistEditor
---@field parent Frame
---@field gutter Frame
---@field rule Texture
---@field textArea Frame
---@field overlay Frame
---@field edit EditBox
---@field measure FontString
---@field textMeasure MacroAssistTextMeasure
---@field highlight Texture
---@field caret MacroAssistCaret
---@field caretBlink AnimationGroup
---@field problem FontString
---@field nowLabel FontString
---@field now FontString
---@field length FontString
---@field shorten Button
---@field shortenText string?
---@field check Texture
---@field statusBackground Texture
---@field statusRule Texture
---@field meter Frame
---@field meterTrack Texture
---@field meterFill Texture
---@field popup MacroAssistCompletionPopup
---@field popupMeasure FontString
---@field popupPointerX? number where the pointer was when the completion rows were last drawn
---@field popupPointerY? number
---@field labelMeasure FontString
---@field lineFonts FontString[]
---@field numberFonts FontString[]
---@field squiggles MacroAssistSquiggle[]
---@field completion MacroAssistCompletionState
---@field acceptCompletion fun(): boolean
---@field rows MacroAssistEditorRow[]
---@field diagnostics MacroAssistDiagnostic[]
---@field parsed MacroAssistParse?
---@field cursorX number?
---@field cursorY number?
---@field cursorWidth number?
---@field cursorHeight number?
---@field cursorRow integer? the visual row (1-based) from the EditBox's cursor y
---@field click MacroAssistEditorClick?
---@field resolvingClick boolean?
---@field lineHeight number
---@field fontHeight number
---@field learnedPitch number? the EditBox's own row advance, from its caret rows
---@field wrapWidth number
---@field setting boolean
---@field inCombat boolean
---@field onEdited? fun()
---@field onExplain? fun()
---@field onEscape? fun()
---@field onShorten? fun()
local Editor = {}
Editor.SELECTION_COLOR = SELECTION_COLOR

-- The byte offset of every UTF-8 character start, plus a final sentinel at #text + 1, so a cursor position can
-- only land between characters. The client's Lua strings are byte strings; players still type multibyte names.
---@param text string
---@return integer[]
local function Boundaries(text)
	local out = { 1 }
	local index = 1
	local length = #text
	while index <= length do
		index = index + 1
		while index <= length do
			local byte = text:byte(index)
			if byte < 128 or byte >= 192 then
				break
			end
			index = index + 1
		end
		out[#out + 1] = index
	end
	return out
end

-- The byte index (1-based) where each visual row of one logical line starts, as the client's own wrap placed them.
-- The hidden measure is given the line at the edit's width with word wrap and non-space wrap on, and each
-- character's reported rect says which visual row it landed on: a glyph whose rect bottom is half a row away from
-- the row's own first glyph starts a new row, whichever way the client's y axis runs. The span API takes a
-- half-open byte range, as Blizzard's own ScrollingMessageFrame passes 1, #text + 1 for a whole line. A character
-- without a rect, such as a space a wrap consumed, stays on the row it followed. Returns nil when the client
-- answers with no rects at all, so a client that cannot measure leaves the caller its own word layout: a condition
-- list can break after a semicolon, which no width search over the text can infer, but an unmeasured row must
-- never hide the line.
---@param measure FontString
---@param line string
---@param width number
---@param rowHeight number?
---@return integer[]? starts
function Editor.MeasureRowStarts(measure, line, width, rowHeight)
	if type(measure.CalculateScreenAreaFromCharacterSpan) ~= "function" then
		return nil
	end
	local threshold = (type(rowHeight) == "number" and rowHeight > 0 and rowHeight or LINE_HEIGHT) * 0.5
	local starts = { 1 }
	local bounds = Boundaries(line)
	local rowBottom
	local measured = false
	measure:SetWidth(width)
	measure:SetWordWrap(true)
	measure:SetText(line)
	for index = 1, #bounds - 1 do
		local byte = bounds[index]
		local areas = measure:CalculateScreenAreaFromCharacterSpan(byte, bounds[index + 1])
		local area = areas and areas[1]
		local bottom = area and area.bottom
		if type(bottom) == "number" then
			measured = true
			if not rowBottom then
				rowBottom = bottom
			elseif math.abs(bottom - rowBottom) > threshold then
				starts[#starts + 1] = byte
				rowBottom = bottom
			end
		end
	end
	measure:SetText("")
	if not measured then
		return nil
	end
	return starts
end

-- Trim a FontString's text to a width with an ellipsis, as the popup's help column needs when a condition
-- description is longer than the row. The hidden measure uses the same font object, so the result matches what the
-- row draws.
---@param text string
---@param measure FontString
---@param width number
---@return string
local function TrimToWidth(text, measure, width)
	if text == "" or width <= 0 then
		return ""
	end
	measure:SetText(text)
	if measure:GetStringWidth() <= width then
		measure:SetText("")
		return text
	end
	local bounds = Boundaries(text)
	local low, high = 1, #bounds - 1
	while low < high do
		local middle = math.ceil((low + high) / 2)
		measure:SetText(text:sub(1, bounds[middle + 1] - 1) .. "...")
		if measure:GetStringWidth() <= width then
			low = middle
		else
			high = middle - 1
		end
	end
	local result = text:sub(1, bounds[low + 1] - 1):gsub("%s+$", "")
	measure:SetText("")
	return result .. "..."
end

local IsSpace = ns.Lexer.IsSpace

-- The next run of non-space characters from `index`, with its byte range, or nil when only spaces remain.
---@param line string
---@param index integer
---@return integer? wordStart
---@return integer? wordEnd
local function NextWord(line, index)
	local length = #line
	while index <= length and IsSpace(line:byte(index)) do
		index = index + 1
	end
	if index > length then
		return nil
	end
	local start = index
	while index <= length and not IsSpace(line:byte(index)) do
		index = index + 1
	end
	return start, index - 1
end

-- The last character of the longest run from `from` through `to` whose single-line width fits `width`. This is a
-- binary search because a long word would otherwise cost one client measurement per character on every keystroke;
-- one character is always returned so a too-narrow edit still makes progress.
---@param line string
---@param from integer
---@param to integer
---@param width number
---@param measure MacroAssistTextMeasure
---@return integer
local function FitEnd(line, from, to, width, measure)
	local bounds = Boundaries(line:sub(from, to))
	local low, high = 1, #bounds
	while low < high do
		local middle = math.ceil((low + high) / 2)
		local last = from + bounds[middle] - 2
		if measure.width(line:sub(from, last)) <= width then
			low = middle
		else
			high = middle - 1
		end
	end
	local last = from + bounds[low] - 2
	if last < from then
		last = from
	end
	return last
end

-- The end of a row when the next word does not fit, and where the following row starts. FitEnd can stop inside the
-- spaces before the word when no character of the word fits, so the row then ends after those spaces and the next
-- row starts at the word, never with a space of its own.
---@param line string
---@param from integer
---@param wordStart integer
---@param wordEnd integer
---@param width number
---@param measure MacroAssistTextMeasure
---@return integer finish
---@return integer nextStart
local function BreakRow(line, from, wordStart, wordEnd, width, measure)
	local finish = FitEnd(line, from, wordEnd, width, measure)
	if finish < wordStart then
		finish = wordStart - 1
	end
	return finish, finish + 1
end

-- A measured wrap is used only when the editor can draw every row it names. A client that answers the span API
-- without row bottoms reports one row for a line wider than the edit, and drawing that row as one FontString
-- ellipsized the whole line (the #372 regression). Such a measurement is dropped, and the word layout below takes
-- the line instead, so the macro always stays visible.
---@param line string
---@param starts integer[]
---@param width number
---@param measure MacroAssistTextMeasure
---@return boolean
function Editor.MeasuredRows(line, starts, width, measure)
	if #starts == 0 or starts[1] ~= 1 then
		return false
	end
	for index, start in ipairs(starts) do
		local previous = starts[index - 1]
		local finish = (starts[index + 1] or (#line + 1)) - 1
		if start < 1 or start > #line or (previous and start <= previous) or finish < start then
			return false
		end
		if measure.width(line:sub(start, finish)) > width + 0.5 then
			return false
		end
	end
	return true
end

-- Every visual row of the macro, in drawing order. Two layouts feed it, and which one runs depends on the measure:
--
-- The editor passes a measure with `rowStarts`, which reads the client's own wrap for each logical line that does
-- not fit. The EditBox draws the caret, places typing and reports the cursor row from that same wrap, so the rows
-- must be the client's, not a guess at its break rules: a condition list can break after a semicolon, and a width
-- search over the text drifts from the caret somewhere. A measured line that cannot be drawn is laid out below.
--
-- A caller with no EditBox to match, such as the Recipes preview, passes no `rowStarts` and gets the greedy word
-- layout: a row takes as many whole words as fit at the measured width; the spaces after its last word stay on that
-- row and the next row starts with a word. When the next word does not fit the current row, it moves whole only if
-- it fits on a fresh row by itself; a word too wide for a fresh row is broken on the current row at the longest
-- measured prefix, and the rest continues on following rows. `indent` narrows every wrapped row after a logical
-- line's first, so a hanging indent leaves the first column for real line starts only. Rows are computed on text or
-- width changes only.
---@param text string
---@param width number
---@param lineHeight number
---@param measure MacroAssistTextMeasure
---@param indent number?
---@return MacroAssistEditorRow[]
function Editor.LayoutRows(text, width, lineHeight, measure, indent)
	local parsed = ns.Parser.Parse(text)
	local rows = {}
	local y = 0
	local hanging = indent or 0
	local rowStarts = measure.rowStarts
	for lineIndex, line in ipairs(parsed.lines) do
		local length = #line.text
		if length == 0 then
			rows[#rows + 1] = {
				line = lineIndex,
				row = 0,
				from = line.from,
				to = line.from,
				text = "",
				y = y,
			}
			y = y + lineHeight
		else
			local starts
			-- A line that fits is one row, so the client is asked only about the lines that wrap. A hanging
			-- indent narrows the wrapped rows, which the client's full-width wrap knows nothing about.
			if rowStarts and hanging == 0 and measure.width(line.text) > width then
				local measured = rowStarts(line.text, width, lineHeight)
				if measured and Editor.MeasuredRows(line.text, measured, width, measure) then
					starts = measured
				end
			end
			if starts then
				for rowIndex, start in ipairs(starts) do
					local nextStart = starts[rowIndex + 1] or (length + 1)
					rows[#rows + 1] = {
						line = lineIndex,
						row = rowIndex - 1,
						from = line.from + start - 1,
						to = line.from + nextStart - 1,
						text = line.text:sub(start, nextStart - 1),
						y = y,
					}
					y = y + lineHeight
				end
			else
				local start = 1
				local rowIndex = 0
				while start <= length do
					local finish
					local nextStart
					local placedEnd
					local index = start
					local rowWidth = rowIndex == 0 and width or width - hanging
					local freshWidth = width - hanging
					while true do
						local wordStart, wordEnd = NextWord(line.text, index)
						if not wordStart or not wordEnd then
							nextStart = length + 1
							break
						end
						local candidate = line.text:sub(start, wordEnd)
						if measure.width(candidate) <= rowWidth then
							placedEnd = wordEnd
						elseif placedEnd then
							if measure.width(line.text:sub(wordStart, wordEnd)) <= freshWidth then
								finish = wordStart - 1
								nextStart = wordStart
							else
								finish, nextStart = BreakRow(line.text, start, wordStart, wordEnd, rowWidth, measure)
							end
							break
						else
							finish, nextStart = BreakRow(line.text, start, wordStart, wordEnd, rowWidth, measure)
							break
						end
						index = wordEnd + 1
					end
					finish = finish or length
					rows[#rows + 1] = {
						line = lineIndex,
						row = rowIndex,
						from = line.from + start - 1,
						to = line.from + finish,
						text = line.text:sub(start, finish),
						y = y,
					}
					rowIndex = rowIndex + 1
					y = y + lineHeight
					start = nextStart or (length + 1)
				end
			end
		end
	end
	return rows
end

-- The visual row (1-based) a 0-based cursor position sits on. A position at a wrap belongs to the following row;
-- at the end of a logical line it belongs to that line's last row, because that is where its newline is typed.
---@param rows MacroAssistEditorRow[]
---@param cursor integer
---@return integer? rowIndex
function Editor.RowAtCursor(rows, cursor)
	if not rows or #rows == 0 then
		return nil
	end
	local position = math.max(0, cursor) + 1
	for index, row in ipairs(rows) do
		local last = not rows[index + 1] or rows[index + 1].line ~= row.line
		if position >= row.from and (position < row.to or (position == row.to and last)) then
			return index
		end
	end
	return #rows
end

-- The visual row (1-based) a cursor y offset from the edit's top sits on. The EditBox reports a whole line height
-- per row, so the row is the nearest multiple of the measured pitch, not a floor: a floor against a pitch a hair
-- taller than the client's own (19 against 18.8) reported its third row as the second. The position is clamped to
-- the rows that exist, as the edit's own caret always is.
---@param rows MacroAssistEditorRow[]?
---@param lineHeight number?
---@param y number?
---@return integer? rowIndex
function Editor.RowAtY(rows, lineHeight, y)
	if not rows or #rows == 0 or type(y) ~= "number" then
		return nil
	end
	if type(lineHeight) ~= "number" or lineHeight <= 0 then
		return nil
	end
	local row = math.floor(-y / lineHeight + 0.5) + 1
	if row < 1 then
		return 1
	end
	if row > #rows then
		return #rows
	end
	return row
end

-- A 0-based cursor position's x offset from the left edge of its visual row, measured on the row's own text. A
-- wrapped row always starts at the edit's left edge, so this is the width of the row prefix before the cursor.
---@param row MacroAssistEditorRow
---@param cursor integer
---@param measure MacroAssistTextMeasure
---@return number
function Editor.RowOffset(row, cursor, measure)
	local offset = cursor - (row.from - 1)
	if offset < 0 then
		offset = 0
	elseif offset > #row.text then
		offset = #row.text
	end
	return measure.width(row.text:sub(1, offset))
end

-- The character on this row nearest a pointer x, as a 0-based cursor position. Past the row's last character this
-- is the row's end, which is before the newline on a logical line's last row and before the next row's text at a
-- wrap. Never past the newline: that is the bug a click right of a line's end has with the EditBox's own handling.
---@param row MacroAssistEditorRow
---@param x number pointer x offset from the edit's left edge
---@param measure MacroAssistTextMeasure
---@return integer cursor
function Editor.ClickTarget(row, x, measure)
	local bounds = Boundaries(row.text)
	local bestOffset = 0
	local bestDistance = math.abs(x)
	for index = 1, #bounds do
		local offset = bounds[index] - 1
		local distance = math.abs(measure.width(row.text:sub(1, offset)) - x)
		if distance < bestDistance then
			bestDistance = distance
			bestOffset = offset
		end
	end
	return row.from - 1 + bestOffset
end

-- The click rule, kept free of client calls so the spec can exercise it. A release on the row that was pressed
-- only moves the cursor when the EditBox put it on a different row; a click on the row the EditBox already reports
-- changes nothing. `downRow`, `upRow` and `cursorRow` are 1-based visual rows, `x` is from the edit's left edge.
---@param rows MacroAssistEditorRow[]
---@param downRow integer?
---@param upRow integer?
---@param cursorRow integer?
---@param x number?
---@param measure MacroAssistTextMeasure
---@return integer? cursor
function Editor.ClickCursor(rows, downRow, upRow, cursorRow, x, measure)
	if not rows or not downRow or downRow ~= upRow or not x then
		return nil
	end
	if cursorRow == downRow then
		return nil
	end
	local row = rows[downRow]
	if not row then
		return nil
	end
	return Editor.ClickTarget(row, x, measure)
end

---@class MacroAssistCompletionState
---@field items MacroAssistCompletionItem[]
---@field from integer
---@field to integer
---@field selected integer
---@field offset integer

---@class MacroAssistCompletionRow : Button
---@field label FontString
---@field detail FontString
---@field tagBg Texture
---@field tagText FontString
---@field highlight Texture

---@class MacroAssistCompletionPopup : Frame
---@field rows MacroAssistCompletionRow[]

---@class MacroAssistSquiggle : Frame
---@field texture Texture

---@class MacroAssistCaret : Frame
---@field texture Texture

---@param parent Frame
---@param statusParent Frame?
---@return MacroAssistEditor
function Editor.Create(parent, statusParent)
	EnsureFont()
	statusParent = statusParent or parent
	local self = setmetatable({}, { __index = Editor }) --[[@as MacroAssistEditor]]
	self.parent = parent
	self.setting = false
	self.inCombat = false
	self.lineFonts = {}
	self.numberFonts = {}
	self.squiggles = {}
	self.rows = {}
	self.completion = { items = {}, from = 1, to = 0, selected = 1, offset = 0 }

	self.gutter = CreateFrame("Frame", nil, parent)
	self.gutter:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -10)
	self.gutter:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, 6)
	self.gutter:SetWidth(GUTTER_WIDTH)

	-- The gutter's 1-unit rule separates line numbers from the code at the same edge the text starts from.
	self.rule = parent:CreateTexture(nil, "BORDER")
	self.rule:SetColorTexture(1, 1, 1, 0.08)
	self.rule:SetPoint("TOPLEFT", parent, "TOPLEFT", GUTTER_WIDTH, -6)
	self.rule:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", GUTTER_WIDTH, 6)
	self.rule:SetWidth(1)

	self.textArea = CreateFrame("Frame", nil, parent)
	self.textArea:SetPoint("TOPLEFT", self.gutter, "TOPRIGHT", 10, 0)
	self.textArea:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -6, 6)

	self.highlight = parent:CreateTexture(nil, "BACKGROUND")
	self.highlight:SetColorTexture(1, 0.82, 0.2, 0.08)
	self.highlight:Hide()

	-- Draw order: highlight, squiggles, coloured overlay, then the EditBox frame. The EditBox's text is transparent,
	-- so raising its frame level makes its caret draw above the overlay without covering the coloured text.
	self.overlay = CreateFrame("Frame", nil, self.textArea)
	self.overlay:SetAllPoints(self.textArea)
	self.overlay:SetFrameLevel(self.textArea:GetFrameLevel() + 2)

	self.edit = CreateFrame("EditBox", nil, self.textArea)
	self.edit:SetPoint("TOPLEFT", self.textArea, "TOPLEFT", TEXT_INSET_LEFT, -TEXT_INSET_TOP)
	self.edit:SetPoint("BOTTOMRIGHT", self.textArea, "BOTTOMRIGHT", -TEXT_INSET_RIGHT, TEXT_INSET_TOP)
	self.edit:SetMultiLine(true)
	self.edit:SetAutoFocus(false)
	-- No SetMaxLetters here. A macro already over the limit, from an older save or another addon, must load whole so
	-- the checker can report it and Shorten can offer a rewrite; capping the EditBox would cut the text before either
	-- could see it. The counter and the checker still report the 255 limit, and the macro store applies its own.
	self.edit:SetCountInvisibleLetters(true)
	self.edit:SetTextInsets(0, 0, 0, 0)
	self.edit:SetFontObject(FONT_NAME)
	self.edit:SetSpacing(LINE_SPACING)
	self.edit:SetTextColor(1, 1, 1, 0)
	self.edit:SetHighlightColor(unpack(SELECTION_COLOR))
	self.edit:SetJustifyH("LEFT")
	self.edit:SetFrameLevel(self.textArea:GetFrameLevel() + 3)

	-- The client has no caret colour or caret texture API: SimpleEditBoxAPI only exposes Get/SetBlinkSpeed, and an
	-- EditBox draws its caret in its text colour, which is transparent here so the coloured overlay shows. Draw
	-- our own white caret above the overlay, one line tall, at the cursor rect OnCursorChanged reports.
	-- A repeating alpha AnimationGroup blinks it; there is no OnUpdate or timer.
	self.caret = CreateFrame("Frame", nil, self.textArea) --[[@as MacroAssistCaret]]
	self.caret:SetFrameLevel(self.textArea:GetFrameLevel() + 5)
	self.caret:SetSize(1, self.lineHeight or (FONT_SIZE + LINE_SPACING))
	self.caret.texture = self.caret:CreateTexture(nil, "ARTWORK")
	self.caret.texture:SetAllPoints(self.caret)
	self.caret.texture:SetColorTexture(1, 1, 1, 1)
	self.caret:Hide()
	self.caretBlink = self.caret:CreateAnimationGroup()
	self.caretBlink:SetLooping("REPEAT")
	local on = self.caretBlink:CreateAnimation("Alpha")
	on:SetFromAlpha(1)
	on:SetToAlpha(1)
	on:SetDuration(0.5)
	on:SetOrder(1)
	local off = self.caretBlink:CreateAnimation("Alpha")
	off:SetFromAlpha(0)
	off:SetToAlpha(0)
	off:SetDuration(0.5)
	off:SetOrder(2)

	-- The hidden measuring copy of the EditBox's text: same font object, spacing, width and word wrap. Width
	-- measurements switch its wrap off for one call so a long run reports its whole width. The span API reads the
	-- client's own wrap row by row, which is the only wrap that matches the EditBox's caret and typing, and it
	-- reports nothing for a FontString with no screen position, so the measure is placed on the text area.
	-- Non-space wrap lets a token wider than a row break at the edge, as the EditBox breaks it.
	self.measure = self.textArea:CreateFontString(nil, "ARTWORK", "MacroAssistMono")
	self.measure:SetJustifyH("LEFT")
	self.measure:SetJustifyV("TOP")
	self.measure:SetSpacing(LINE_SPACING)
	self.measure:SetWordWrap(true)
	self.measure:SetAlpha(0)
	self.measure:SetPoint("TOPLEFT", self.textArea, "TOPLEFT", TEXT_INSET_LEFT, -TEXT_INSET_TOP)
	self.textMeasure = {
		width = function(value)
			-- A row prefix is one line by construction; measuring it with wrap off reports the whole run instead
			-- of clamping it to the editor's width, which is what the word-run search needs near the edge.
			self.measure:SetWordWrap(false)
			self.measure:SetText(value)
			local width = self.measure:GetStringWidth()
			self.measure:SetText("")
			self.measure:SetWordWrap(true)
			return type(width) == "number" and width or 0
		end,
	}
	-- The bundled simulator (tools/forever_sim) and the screenshot renderer use FontString stand-ins without these
	-- methods, so they draw the word layout; the game client has both, so its editor rows come from its own wrap.
	if type(self.measure.SetNonSpaceWrap) == "function" then
		self.measure:SetNonSpaceWrap(true)
	end
	if type(self.measure.CalculateScreenAreaFromCharacterSpan) == "function" then
		self.textMeasure.rowStarts = function(line, width, rowHeight)
			return Editor.MeasureRowStarts(self.measure, line, width, rowHeight)
		end
	end
	self.lineHeight = LINE_HEIGHT
	self:UpdateMetrics()

	-- The status strip under the code surface: problems on the left, the live result beside them, and the
	-- character meter on the right. It belongs to the window, not to the EditBox.
	self.statusBackground = statusParent:CreateTexture(nil, "BACKGROUND")
	self.statusBackground:SetAllPoints(statusParent)
	self.statusBackground:SetColorTexture(0, 0, 0, 0.35)
	self.statusRule = statusParent:CreateTexture(nil, "BORDER")
	self.statusRule:SetColorTexture(1, 1, 1, 0.08)
	self.statusRule:SetPoint("TOPLEFT", statusParent, "TOPLEFT", 0, 0)
	self.statusRule:SetPoint("TOPRIGHT", statusParent, "TOPRIGHT", 0, 0)
	self.statusRule:SetHeight(1)

	self.check = statusParent:CreateTexture(nil, "ARTWORK")
	-- art-ok: a square atlas in a square box
	self.check:SetAtlas("common-icon-checkmark")
	self.check:SetSize(12, 12)
	self.check:SetPoint("LEFT", statusParent, "LEFT", 8, 0)

	self.problem = statusParent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	self.problem:SetPoint("LEFT", statusParent, "LEFT", 24, 0)
	self.problem:SetJustifyH("LEFT")
	self.problem:SetWordWrap(false)

	self.nowLabel = statusParent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	self.nowLabel:SetPoint("LEFT", statusParent, "LEFT", 112, 0)
	self.nowLabel:SetText(L["Now"])
	self.nowLabel:SetTextColor(0.55, 0.55, 0.55)

	self.length = statusParent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	self.length:SetPoint("RIGHT", statusParent, "RIGHT", -10, 0)
	self.length:SetWidth(60)
	self.length:SetJustifyH("RIGHT")
	self.length:SetWordWrap(false)

	-- The offer to shorten an over-limit macro. It sits beside the character count and only shows when a lossless
	-- rewrite exists; the status line owns the rest of the row.
	local shorten = CreateFrame("Button", nil, statusParent)
	shorten:SetSize(SHORTEN_WIDTH, SHORTEN_HEIGHT)
	shorten:SetPoint("RIGHT", self.length, "LEFT", -8, 0)
	local shortenBackground = shorten:CreateTexture(nil, "BACKGROUND")
	shortenBackground:SetAllPoints(shorten)
	shortenBackground:SetColorTexture(1, 1, 1, 0.08)
	local shortenLabel = shorten:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	shortenLabel:SetPoint("CENTER", shorten, "CENTER", 0, 0)
	shortenLabel:SetText(L["Shorten"])
	shortenLabel:SetTextColor(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b)
	shorten:SetScript("OnEnter", function()
		shortenBackground:SetColorTexture(1, 0.82, 0.2, 0.18)
	end)
	shorten:SetScript("OnLeave", function()
		shortenBackground:SetColorTexture(1, 1, 1, 0.08)
	end)
	shorten:SetScript("OnClick", function()
		if self.onShorten then
			self.onShorten()
		end
	end)
	shorten:Hide()
	self.shorten = shorten

	self.meter = CreateFrame("Frame", nil, statusParent)
	self.meter:SetSize(STATUS_METER_WIDTH, 4)
	self.meter:SetPoint("RIGHT", self.length, "LEFT", -8, 0)
	self.meterTrack = self.meter:CreateTexture(nil, "BACKGROUND")
	self.meterTrack:SetAllPoints(self.meter)
	-- art-ok: a bar texture stretched along the meter, as Blizzard's status bars stretch it
	self.meterTrack:SetAtlas("common-stat-bar-BG")
	self.meterFill = self.meter:CreateTexture(nil, "ARTWORK")
	self.meterFill:SetPoint("TOPLEFT", self.meter, "TOPLEFT", 0, 0)
	self.meterFill:SetPoint("BOTTOMLEFT", self.meter, "BOTTOMLEFT", 0, 0)
	self.meterFill:Hide()
	-- art-ok: a bar fill stretched along the meter, as Blizzard's status bars stretch it
	self.meterFill:SetAtlas("common-stat-bar-white")
	self.meterFill:SetVertexColor(1, 0.82, 0.2, 0.9)

	self.now = statusParent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	self.now:SetPoint("LEFT", self.nowLabel, "RIGHT", 6, 0)
	self.now:SetPoint("RIGHT", self.meter, "LEFT", -8, 0)
	self.now:SetJustifyH("LEFT")
	self.now:SetWordWrap(false)

	self.popup = CreateFrame("Frame", nil, self.textArea, "MacroAssistInsetTemplate") --[[@as MacroAssistCompletionPopup]]
	self.popup:SetFrameStrata("DIALOG")
	self.popup:SetFrameLevel(self.textArea:GetFrameLevel() + 20)
	self.popup:SetClampedToScreen(true)
	self.popup:EnableMouse(true)
	self.popup:Hide()
	-- Leave Enter to the multiline edit box whenever the completion list is hidden.
	self.acceptCompletion = function()
		self.click = nil
		local item = self.completion.items[self.completion.selected]
		if item then
			self:InsertCompletion(item)
		end
		return true
	end
	self.popup:SetScript("OnShow", function()
		self:UpdateStatus()
	end)
	self.popup:SetScript("OnHide", function()
		self.edit:SetScript("OnEnterPressed", nil)
		self:UpdateStatus()
		self:HideCompletionTooltip()
		if self.edit:HasFocus() then
			self:UpdateDiagnosticTooltip()
		end
	end)
	self.popup.rows = {}
	for index = 1, POPUP_ROWS do
		local row = CreateFrame("Button", nil, self.popup) --[[@as MacroAssistCompletionRow]]
		row:SetHeight(POPUP_ROW_HEIGHT)
		row:SetPoint("LEFT", self.popup, "LEFT", POPUP_INSET_LEFT, 0)
		row:SetPoint("RIGHT", self.popup, "RIGHT", -POPUP_INSET_RIGHT, 0)
		if index == 1 then
			row:SetPoint("TOP", self.popup, "TOP", 0, -POPUP_INSET_TOP)
		else
			row:SetPoint("TOP", self.popup.rows[index - 1], "BOTTOM", 0, 0)
		end
		row.highlight = row:CreateTexture(nil, "BACKGROUND")
		row.highlight:SetAllPoints(row)
		row.highlight:SetColorTexture(1, 0.82, 0.2, 0.14)
		row.highlight:Hide()
		row.label = row:CreateFontString(nil, "ARTWORK", "MacroAssistMono")
		row.label:SetPoint("LEFT", row, "LEFT", POPUP_LABEL_X, 0)
		row.label:SetWidth(POPUP_LABEL_WIDTH)
		row.label:SetJustifyH("LEFT")
		row.label:SetWordWrap(false)
		row.detail = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		row.detail:SetPoint("LEFT", row, "LEFT", POPUP_HELP_X, 0)
		row.detail:SetPoint("RIGHT", row, "RIGHT", -(POPUP_TAG_RIGHT + POPUP_TAG_WIDTH + 6), 0)
		row.detail:SetJustifyH("LEFT")
		row.detail:SetWordWrap(false)
		row.detail:SetTextColor(0.6, 0.6, 0.6)
		row.tagBg = row:CreateTexture(nil, "BACKGROUND")
		row.tagBg:SetPoint("RIGHT", row, "RIGHT", -POPUP_TAG_RIGHT, 0)
		row.tagBg:SetSize(POPUP_TAG_WIDTH, POPUP_ROW_HEIGHT - 8)
		row.tagBg:Hide()
		row.tagText = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		row.tagText:SetPoint("CENTER", row.tagBg, "CENTER", 0, 0)
		row.tagText:SetWidth(POPUP_TAG_WIDTH)
		row.tagText:SetJustifyH("CENTER")
		row.tagText:SetWordWrap(false)
		row.tagText:Hide()
		row:SetScript("OnClick", function(button)
			local item = self.completion.items[self.completion.offset + button:GetID()]
			if item then
				self:InsertCompletion(item)
			end
		end)
		row:SetScript("OnEnter", function(button)
			-- A list drawn under a resting pointer enters a row too; the tooltip stays with the selected one.
			local x, y = GetCursorPosition()
			if x == self.popupPointerX and y == self.popupPointerY then
				return
			end
			self.popupPointerX, self.popupPointerY = nil, nil
			self:ShowCompletionTooltip(self.completion.offset + button:GetID())
		end)
		row:SetScript("OnLeave", function(button)
			-- The list can move from under a resting pointer after another row took the tooltip.
			if GameTooltip:IsOwned(button) then
				GameTooltip:Hide()
			end
		end)
		self.popup.rows[index] = row
	end
	self.popupMeasure = self.popup:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	self.popupMeasure:SetAlpha(0)
	self.labelMeasure = self.popup:CreateFontString(nil, "ARTWORK", "MacroAssistMono")
	self.labelMeasure:SetAlpha(0)

	self.edit:SetScript("OnTextChanged", function(_, userInput)
		self.click = nil
		if self.setting then
			return
		end
		if userInput and self.onEdited then
			self.onEdited()
		end
		self:RefreshAll()
		if userInput then
			self:RefreshCompletions()
		else
			self:HideCompletion()
		end
	end)
	self.edit:SetScript("OnCursorChanged", function(_, x, y, width, height)
		self:OnCursorChanged(x, y, width, height)
	end)
	self.edit:SetScript("OnMouseDown", function(_, button)
		if button ~= "LeftButton" then
			self.click = nil
			return
		end
		local x, y = self:PointerPosition()
		self.click = {
			row = x and self:PointerRow(y) or nil,
		}
	end)
	self.edit:SetScript("OnReceiveDrag", function()
		self:ReceiveDrop()
	end)
	self.edit:SetScript("OnMouseUp", function(_, button)
		if button == "LeftButton" and self:ReceiveDrop() then
			self.click = nil
			return
		end
		if button ~= "LeftButton" then
			self.click = nil
			return
		end
		local x, y = self:PointerPosition()
		local row = x and self:PointerRow(y) or nil
		local left = self.edit:GetLeft()
		if not row or type(left) ~= "number" then
			self.click = nil
			return
		end
		-- The live position, not the row cached by the last OnCursorChanged: the client may report the cursor only
		-- after this release, so the cached row can still be the old one.
		local position = self.edit:GetCursorPosition()
		self:ReleaseClick(row, x - left, position and Editor.RowAtCursor(self.rows, position))
	end)
	self.edit:SetScript("OnEditFocusGained", function()
		self:UpdateHighlight()
		self:UpdateDiagnosticTooltip()
	end)
	self.edit:SetScript("OnEditFocusLost", function()
		self.click = nil
		self:HideCompletion()
		self:StopCaret()
		-- The diagnostic tooltip belongs to the caret, which hides with focus, so it must not outlive it.
		if GameTooltip:IsOwned(self.edit) then
			GameTooltip:Hide()
		end
	end)
	self.edit:SetScript("OnArrowPressed", function(_, key)
		self.click = nil
		if not self.popup:IsShown() then
			return false
		end
		if key == "UP" then
			self:MoveCompletion(-1)
			return true
		elseif key == "DOWN" then
			self:MoveCompletion(1)
			return true
		end
		return false
	end)
	self.edit:SetScript("OnTabPressed", function()
		self.click = nil
		if self.popup:IsShown() then
			self:MoveCompletion(IsShiftKeyDown() and -1 or 1)
			return true
		end
		local diagnostic = self:DiagnosticAt((self.edit:GetCursorPosition() or 0) + 1)
		if diagnostic and diagnostic.fix then
			self:ApplyFix(diagnostic)
			return true
		end
		return false
	end)
	self.edit:SetScript("OnEscapePressed", function()
		self.click = nil
		if self.popup:IsShown() then
			self:HideCompletion()
			return true
		end
		if self.onEscape then
			self.onEscape()
		end
		return true
	end)
	-- Home, End, Ctrl+End and every other key move the cursor themselves. A click still waiting for its own cursor
	-- update must not snap the cursor back afterwards, so the record goes as soon as any key is pressed.
	self.edit:SetScript("OnKeyDown", function()
		self.click = nil
	end)

	-- Only the global post-hook is allowed: never hook ChatFrameUtil's table or a Blizzard mixin.
	hooksecurefunc("HandleModifiedItemClick", function(link)
		if IsModifiedClick("CHATLINK") and self.edit:HasFocus() and type(link) == "string" then
			self:InsertItem(link)
		end
	end)
	-- Blizzard emits this event before its own InsertLink call. Read spell data through engine APIs only, and
	-- leave Blizzard's spellbook item and chat routing untouched.
	EventRegistry:RegisterCallback("SpellBookItemMixin.OnModifiedClick", function(owner, item)
		if not IsModifiedClick("CHATLINK") or not owner.edit:HasFocus() then
			return
		end
		local info = C_SpellBook.GetSpellBookItemInfo(item.slotIndex, item.spellBank)
		if not info or info.isPassive or info.itemType ~= Enum.SpellBookItemType.Spell then
			return
		end
		owner:InsertName(ns.SpellInsertName(info.name, info.subName), "spell")
	end, self)
	self:RefreshAll()
	return self
end

-- Let the engine replace the selection and count UTF-8 letters. Restore the draft editor's previous limit so an
-- existing overlength macro can still be loaded and diagnosed whole, as it can before this insertion feature.
---@param name string?
---@param kind string
---@param usable boolean?
---@return boolean
function Editor:InsertName(name, kind, usable)
	local edit = self.edit
	if not edit:HasFocus() or type(name) ~= "string" or name == "" or ns.Length(edit:GetText()) > ns.MacroLimit then
		return false
	end
	local command
	if kind == "item" then
		if usable then
			command = SLASH_USE1
		else
			command = SLASH_EQUIP1
		end
	else
		command = SLASH_CAST1
	end
	local text = ns.InsertText(edit:GetText(), edit:GetCursorPosition(), name, kind, usable, command)
	local limit = edit:GetMaxLetters()
	-- The caret ends after the inserted text, so a pending click must not snap it back to the clicked row.
	self.click = nil
	edit:SetMaxLetters(ns.MacroLimit)
	edit:Insert(text)
	edit:SetMaxLetters(limit)
	return true
end

---@param link string
---@return boolean
function Editor:InsertItem(link)
	if not link:find("|Hitem:", 1, true) then
		return false
	end
	local name = C_Item.GetItemInfo(link) or ns.ItemLinkName(link)
	-- `/equip` only for gear without a use spell. Anything else, a quest item included, takes `/use` as Blizzard's
	-- editor gives it.
	local usable = C_Item.GetItemSpell(link) ~= nil or not C_Item.IsEquippableItem(link)
	return self:InsertName(name, "item", usable)
end

---@return boolean
function Editor:ReceiveDrop()
	if not self.edit:HasFocus() then
		return false
	end
	local kind, _, link, spellID = GetCursorInfo()
	local inserted = false
	if kind == "item" and type(link) == "string" then
		inserted = self:InsertItem(link)
	elseif kind == "spell" and type(spellID) == "number" then
		local info = C_Spell.GetSpellInfo(spellID)
		inserted = self:InsertName(info and info.name, "spell")
	end
	if inserted then
		ClearCursor()
	end
	return inserted
end

---@param text string
function Editor:SetText(text)
	self.setting = true
	self.edit:SetText(text or "")
	self.setting = false
	self.edit:SetCursorPosition(0)
	self:HideCompletion()
	self:RefreshAll()
end

---@return string
function Editor:GetText()
	return self.edit:GetText() or ""
end

function Editor:Focus()
	self.edit:SetFocus()
end

function Editor:ClearFocus()
	self.edit:ClearFocus()
end

---@param inCombat boolean
function Editor:SetCombat(inCombat)
	self.inCombat = inCombat
	self:UpdateStatus()
end

-- The pointer in the same UI units as the edit's GetTop and GetLeft. GetCursorPosition is in screen pixels, so it
-- is divided by the edit's effective scale before any row or character comparison.
---@return number? x
---@return number? y
function Editor:PointerPosition()
	local scale = self.edit:GetEffectiveScale()
	local x, y = GetCursorPosition()
	if type(x) ~= "number" or type(y) ~= "number" or type(scale) ~= "number" or scale <= 0 then
		return nil
	end
	return x / scale, y / scale
end

-- The visual row (1-based) under a pointer y, counted from the edit's own top edge in the same pitch as the text.
---@param y number?
---@return integer? rowIndex
function Editor:PointerRow(y)
	local top = self.edit:GetTop()
	if type(y) ~= "number" or type(top) ~= "number" or not self.lineHeight or self.lineHeight <= 0 then
		return nil
	end
	return math.floor((top - y) / self.lineHeight) + 1
end

-- One line's pitch. The font object's GetLineHeight plus the spacing SetSpacing adds is the closest the font API
-- gets (19 at this font), and it seeds the layout until the EditBox reports where it put its own caret, which is
-- the pitch the caret, highlight and click rows must match: the live client advances 18.8. The overlay, gutter,
-- caret, highlight, squiggles and popup read this.
function Editor:UpdateLineHeight()
	local height = self.measure:GetLineHeight()
	local spacing = self.measure:GetSpacing()
	local fallback = LINE_HEIGHT
	if type(height) == "number" and height > 0 then
		self.fontHeight = height
		fallback = height + (type(spacing) == "number" and spacing or 0)
	end
	self.lineHeight = self.learnedPitch or fallback
	self.caret:SetHeight(self.lineHeight)
end

-- The row pitch one caret rect reports: `row` is the row the caret's cursor position sits on and `y` the offset
-- the EditBox gave for it, so the first row above it is one pitch per row away. Returns nil for the first row,
-- which says nothing, and for a y too far from the font's own pitch to be a row advance.
---@param row integer?
---@param y number?
---@param reference number
---@return number? pitch
function Editor.CaretPitch(row, y, reference)
	if not row or row < 2 or type(y) ~= "number" or y >= 0 then
		return nil
	end
	if type(reference) ~= "number" or reference <= 0 then
		return nil
	end
	local pitch = -y / (row - 1)
	if pitch < reference * 0.8 or pitch > reference * 1.2 then
		return nil
	end
	return pitch
end

-- Takes the exact row pitch from the first caret rect on a row below the first, and lays the rows out again on
-- it. The font API cannot give it: a FontString lays its own lines out at a slightly different advance (19.2) than
-- the EditBox cares at (18.8). The row height learnt from the caret is the pitch the player's eye and the click
-- both use.
---@param row integer?
---@param y number?
---@return boolean changed
function Editor:LearnPitch(row, y)
	if self.learnedPitch then
		return false
	end
	local pitch = Editor.CaretPitch(row, y, self.lineHeight)
	if not pitch or math.abs(pitch - self.lineHeight) < 0.01 then
		return false
	end
	self.learnedPitch = pitch
	self.lineHeight = pitch
	self.caret:SetHeight(pitch)
	self:RefreshAll()
	return true
end

function Editor:UpdateMetrics()
	self:UpdateLineHeight()
end

-- The EditBox's own caret rect: x and y are offsets from its top-left, and h is one line tall. The caret uses them
-- verbatim, the current-line highlight takes its row from y, and a click waiting for the client's cursor lands here
-- because OnCursorChanged can arrive after OnMouseUp.
---@param x number?
---@param y number?
---@param width number?
---@param height number?
function Editor:OnCursorChanged(x, y, width, height)
	local row = nil
	if type(x) == "number" and type(y) == "number" then
		self.cursorX = x
		self.cursorY = y
		self.cursorWidth = type(width) == "number" and width or 0
		self.cursorHeight = type(height) == "number" and height > 0 and height or self.lineHeight
		self.cursorRow = Editor.RowAtY(self.rows, self.lineHeight, y)
		-- The first caret rect below the first row replaces the font's estimate with the pitch the EditBox actually
		-- advances by, so the rows and this cursor rect agree from here on.
		if self:LearnPitch(self.cursorRow, y) then
			self.cursorRow = Editor.RowAtY(self.rows, self.lineHeight, y)
		end
		row = self.cursorRow
	end
	self:UpdateHighlight()
	self:ResolvePendingClick(row)
	if self.popup:IsShown() then
		local position = self.edit:GetCursorPosition() or 0
		if position < self.completion.from - 1 or position > self.completion.to then
			self:HideCompletion()
		else
			self:PositionPopup()
		end
	end
	self:UpdateDiagnosticTooltip()
end

-- The release half of the click rule: `upRow` is the row under the pointer on release, `x` its offset from the
-- edit's left edge, and `cursorRow` the visual row of the EditBox's live cursor position. The live row is used
-- rather than the cached one because the client may move its cursor after the release. When it cannot resolve the
-- click yet, the record waits for exactly one cursor update.
---@param upRow integer?
---@param x number?
---@param cursorRow integer?
function Editor:ReleaseClick(upRow, x, cursorRow)
	local click = self.click
	if not click or not upRow or upRow ~= click.row or not x then
		self.click = nil
		return
	end
	click.upRow = upRow
	click.x = x
	local target = cursorRow and Editor.ClickCursor(self.rows, click.row, upRow, cursorRow, x, self.textMeasure)
	if target then
		self.click = nil
		self:MoveCursor(target)
		return
	end
	click.pending = true
end

-- The cursor half of the click rule: the client may report its cursor only after the mouse release. A click that the
-- live position could not resolve gets one chance here, on the row the client's y reports, and is then dropped
-- whether or not it moved the cursor.
---@param cursorRow integer?
function Editor:ResolvePendingClick(cursorRow)
	local click = self.click
	if not click or not click.pending or self.resolvingClick then
		return
	end
	self.click = nil
	if not click.upRow or click.x == nil or not cursorRow then
		return
	end
	local target = Editor.ClickCursor(self.rows, click.row, click.upRow, cursorRow, click.x, self.textMeasure)
	if target then
		self:MoveCursor(target)
	end
end

-- Setting the cursor fires OnCursorChanged again; the flag keeps a click resolution from starting a second one.
---@param position integer
function Editor:MoveCursor(position)
	self.resolvingClick = true
	self.edit:SetCursorPosition(position)
	self.resolvingClick = false
end

function Editor:RefreshAll()
	if not self.textArea:GetWidth() or self.textArea:GetWidth() <= 1 then
		return
	end
	self:UpdateMetrics()
	self.wrapWidth = math.max(1, self.textArea:GetWidth() - TEXT_INSET_LEFT - TEXT_INSET_RIGHT)
	self.measure:SetWidth(self.wrapWidth)
	local text = self:GetText()
	local parsed = ns.Parser.Parse(text)
	self.parsed = parsed
	self.rows = Editor.LayoutRows(text, self.wrapWidth, self.lineHeight, self.textMeasure)
	self:LayoutLines(parsed)
	self.diagnostics = ns.Check(text, ns.Context.ctx)
	self:LayoutDiagnostics()
	self:UpdateHighlight()
	self:UpdateStatus()
	if self.onExplain then
		self.onExplain()
	end
end

-- One coloured FontString per measured visual row, each already wrapped by the layout. A FontString that wraps a
-- whole logical line re-breaks a long token its own way, which is how a pasted line used to run past the editor edge
-- while the gutter numbers followed the measured rows. Every row is drawn at its own row.y, so the two never drift.
---@param parsed MacroAssistParse
function Editor:LayoutLines(parsed)
	local lineTop = {}
	for _, row in ipairs(self.rows) do
		lineTop[row.line] = lineTop[row.line] or row.y
	end
	local used = 0
	for _, row in ipairs(self.rows) do
		used = used + 1
		local font = self.lineFonts[used]
		if not font then
			font = self.overlay:CreateFontString(nil, "ARTWORK", "MacroAssistMono")
			font:SetJustifyH("LEFT")
			font:SetSpacing(LINE_SPACING)
			-- The layout already wrapped this row at the measured words, so the FontString must not wrap it again.
			font:SetWordWrap(false)
			self.lineFonts[used] = font
		end
		local line = parsed.lines[row.line]
		font:SetWidth(self.wrapWidth)
		font:SetText(ns.Highlight.Slice(line, row.from - line.from + 1, row.to - line.from))
		font:SetPoint("TOPLEFT", self.overlay, "TOPLEFT", TEXT_INSET_LEFT, -(TEXT_INSET_TOP + row.y))
		font:Show()
	end
	for index = used + 1, #self.lineFonts do
		self.lineFonts[index]:Hide()
	end
	for index = 1, #parsed.lines do
		local number = self.numberFonts[index]
		if not number then
			number = self.gutter:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
			number:SetJustifyH("RIGHT")
			number:SetWidth(GUTTER_WIDTH - 10)
			self.numberFonts[index] = number
		end
		number:SetText(tostring(index))
		number:SetTextColor(0.4, 0.4, 0.4)
		number:SetPoint("TOPLEFT", self.gutter, "TOPLEFT", 4, -(lineTop[index] or 0))
		number:Show()
	end
	for index = #parsed.lines + 1, #self.numberFonts do
		self.numberFonts[index]:Hide()
	end
	self.contentHeight = #self.rows * self.lineHeight
end

---@param owner Frame
---@param anchorFrame Frame
---@param diagnostic MacroAssistDiagnostic
---@param showFix boolean
local function ShowDiagnosticTooltip(owner, anchorFrame, diagnostic, showFix)
	-- The explanation belongs to the text, not the pointer: anchor it above the caret that sits in the diagnostic, so
	-- moving the mouse away never leaves it following the cursor and it never covers the completion popup below.
	GameTooltip:SetOwner(owner, "ANCHOR_NONE")
	GameTooltip:ClearAllPoints()
	GameTooltip:SetPoint("BOTTOMLEFT", anchorFrame, "TOPLEFT", 0, 4)
	GameTooltip:SetText(diagnostic.message, 1, 1, 1, 1, true)
	if diagnostic.fix and showFix then
		GameTooltip:AddLine(L["Tab: fix"], 0.2, 1, 0.2, true)
	end
	GameTooltip:Show()
end

-- The squiggles never take the mouse: a click on their row must reach the EditBox. The cursor is the path to the
-- message, so moving it into a diagnostic shows the tooltip without an OnUpdate poll, and Tab applies the fix.
---@param position integer
---@return MacroAssistDiagnostic?
function Editor:DiagnosticAt(position)
	for _, diagnostic in ipairs(self.diagnostics or {}) do
		local from = diagnostic.from or 1
		local to = diagnostic.to or from
		if position >= from and position <= to + 1 then
			return diagnostic
		end
	end
end

function Editor:UpdateDiagnosticTooltip()
	local position = (self.edit:GetCursorPosition() or 0) + 1
	local diagnostic = self:DiagnosticAt(position)
	if diagnostic then
		ShowDiagnosticTooltip(self.edit, self.caret, diagnostic, not self.popup:IsShown())
	elseif GameTooltip:IsOwned(self.edit) then
		GameTooltip:Hide()
	end
end

-- One squiggle frame per visual row a diagnostic covers, measured from the same rows as the text so a wrapped
-- line's underline sits under its own words. Frames are mouse-transparent on purpose.
function Editor:LayoutDiagnostics()
	local used = 0
	for _, diagnostic in ipairs(self.diagnostics or {}) do
		local from = math.max(1, diagnostic.from or 1)
		local to = math.max(from, diagnostic.to or from)
		for _, row in ipairs(self.rows) do
			if row.to > row.from and to >= row.from and from < row.to then
				local startByte = math.max(from, row.from)
				local endByte = math.min(to, row.to - 1)
				local x1 = Editor.RowOffset(row, startByte - 1, self.textMeasure)
				local x2 = Editor.RowOffset(row, endByte, self.textMeasure)
				if x2 <= x1 then
					x2 = Editor.RowOffset(row, startByte, self.textMeasure)
				end
				used = used + 1
				local frame = self.squiggles[used]
				if not frame then
					frame = CreateFrame("Frame", nil, self.textArea) --[[@as MacroAssistSquiggle]]
					frame:SetFrameLevel(self.textArea:GetFrameLevel() + 4)
					frame:EnableMouse(false)
					frame.texture = frame:CreateTexture(nil, "ARTWORK")
					frame.texture:SetAllPoints(frame)
					-- art-ok: tiled across at the file's own 16x4 size (SetHorizTile, SQUIGGLE_HEIGHT)
					frame.texture:SetTexture("Interface\\AddOns\\MacroAssistForever\\media\\squiggle")
					frame.texture:SetHorizTile(true)
					self.squiggles[used] = frame
				end
				-- Just under the glyphs, not at the bottom of the spaced line: the extra SetSpacing would otherwise
				-- make the squiggle read as the next line's.
				frame:SetPoint(
					"BOTTOMLEFT",
					self.textArea,
					"TOPLEFT",
					TEXT_INSET_LEFT + x1,
					-(TEXT_INSET_TOP + row.y + (self.fontHeight or FONT_SIZE) + 1)
				)
				frame:SetSize(x2 - x1, SQUIGGLE_HEIGHT)
				if diagnostic.severity == "error" then
					frame.texture:SetVertexColor(1, 0.25, 0.25, 0.95)
				else
					frame.texture:SetVertexColor(1, 0.82, 0.2, 0.95)
				end
				frame:Show()
			end
		end
	end
	for index = used + 1, #self.squiggles do
		self.squiggles[index]:Hide()
	end
end

---@param line integer?
function Editor:UpdateNumberColors(line)
	for index, number in ipairs(self.numberFonts) do
		if index == line then
			number:SetTextColor(1, 1, 1)
		else
			number:SetTextColor(0.4, 0.4, 0.4)
		end
	end
end

-- The current-line highlight takes its row from the EditBox's cursor y, so it always covers the line the caret is
-- on, including a wrapped row the model-based column count used to miss.
function Editor:UpdateHighlight()
	local row = self.cursorRow and self.rows and self.rows[self.cursorRow]
	if not row or not self.cursorX or not self.cursorY then
		self.highlight:Hide()
		self:UpdateNumberColors(nil)
		self:StopCaret()
		return
	end
	self.highlight:SetPoint("TOPLEFT", self.parent, "TOPLEFT", 4, -(10 + row.y))
	self.highlight:SetPoint("TOPRIGHT", self.parent, "TOPRIGHT", -4, -(10 + row.y))
	self.highlight:SetHeight(self.lineHeight)
	self.highlight:Show()
	self:UpdateNumberColors(row.line)
	self:PlaceCaret()
end

-- The caret sits exactly where the EditBox says its own caret is, one cursor rect tall. Its frame is above the
-- overlay so the white line stays visible over coloured text; the repeating AnimationGroup still owns the blink.
function Editor:PlaceCaret()
	if not self.cursorX or not self.cursorY then
		self:StopCaret()
		return
	end
	self.caret:ClearAllPoints()
	self.caret:SetPoint("TOPLEFT", self.edit, "TOPLEFT", self.cursorX, self.cursorY)
	self.caret:SetSize(1, self.cursorHeight or self.lineHeight)
	if not self.edit:HasFocus() then
		self:StopCaret()
		return
	end
	self.caret:Show()
	self.caret:SetAlpha(1)
	self.caretBlink:Stop()
	self.caretBlink:Play()
end

function Editor:StopCaret()
	if not self.caret then
		return
	end
	self.caretBlink:Stop()
	self.caret:Hide()
end

-- The live result before the status strip names a unit: the action the macro would run now, plus whether it has any
-- command line. The picker reads this raw form so its Automatic line can name the spell #showtooltip resolves to.
---@return string? now
---@return boolean hasCommands
---@return string? unit
function Editor:NowRaw()
	if type(SecureCmdOptionParse) ~= "function" or not self.parsed then
		return nil, false, nil
	end
	local function evaluate(text)
		local ok, result = pcall(SecureCmdOptionParse, text)
		if ok then
			return ns.Readable(result)
		end
		return nil
	end
	return ns.Now(self.parsed, evaluate)
end

---@return string? now
---@return boolean hasCommands
function Editor:NowText()
	local result, hasCommands, unit = self:NowRaw()
	if result and unit and unit ~= "" and unit ~= "player" and unit ~= "none" and unit ~= "cursor" then
		local name = ns.Readable(UnitName(unit)) -- multi-value: ns.Readable drops the realm
		if name then
			result = result .. " " .. L["on %s"]:format(name)
		end
	end
	return result, hasCommands
end

-- A refusal the player must see now, such as a macro the store would truncate. The next edit's UpdateStatus replaces
-- it.
---@param text string
function Editor:Notice(text)
	if not self.problem then
		return
	end
	local parent = self.problem:GetParent()
	self.problem:ClearAllPoints()
	self.problem:SetPoint("LEFT", parent, "LEFT", 10, 0)
	self.problem:SetPoint("RIGHT", self.length, "LEFT", -8, 0)
	self.problem:SetText(COLOUR_RED .. text .. COLOUR_CLOSE)
	self.statusBackground:SetColorTexture(0.25, 0.02, 0.02, 0.45)
	self.statusRule:SetColorTexture(1, 0.25, 0.25, 0.5)
	self.check:Hide()
	self.nowLabel:Hide()
	self.now:Hide()
	self.meter:Hide()
end

function Editor:UpdateStatus()
	if not self.problem then
		return
	end
	local parent = self.problem:GetParent()
	local source = self:GetText()
	local length = ns.Length(source)
	self.shortenText = nil
	if length > ns.MacroLimit then
		local result = ns.Shorten(source)
		if result.text ~= source then
			self.shortenText = result.text
		end
	end
	self.shorten:SetShown(self.shortenText ~= nil)
	self.length:SetText(COLOUR_MUTED .. L["%d/%d"]:format(length, ns.MacroLimit) .. COLOUR_CLOSE)
	local fill = math.min(length, ns.MacroLimit) / ns.MacroLimit
	self.meterFill:SetWidth(STATUS_METER_WIDTH * fill)
	self.meterFill:SetTexCoord(0, fill, 1, 0) -- ColoredProgressBarMixin:SetFillPercent
	self.meterFill:SetShown(length > 0)
	local suffix = ""
	if self.inCombat then
		suffix = "  " .. COLOUR_RED .. L["Saving is disabled in combat."] .. COLOUR_CLOSE
	end
	local first = self.diagnostics and self.diagnostics[1] or nil
	self.problem:ClearAllPoints()
	if first then
		-- A problem takes the whole strip before the character count: the full first message, then the fix hint.
		-- The strip turns red so a problem cannot be mistaken for the quiet live line.
		local count = #self.diagnostics
		local colour = first.severity == "error" and COLOUR_RED or COLOUR_YELLOW
		local phrase = count == 1 and L["%d problem"] or L["%d problems"]
		local text = colour .. phrase:format(count) .. COLOUR_CLOSE .. " " .. first.message
		if first.fix and not self.popup:IsShown() then
			text = text .. "  " .. COLOUR_MUTED .. L["Tab to fix"] .. COLOUR_CLOSE
		end
		self.problem:SetText(text .. suffix)
		self.statusBackground:SetColorTexture(0.25, 0.02, 0.02, 0.45)
		self.statusRule:SetColorTexture(1, 0.25, 0.25, 0.5)
		self.problem:SetPoint("LEFT", parent, "LEFT", 10, 0)
		if self.shortenText then
			self.problem:SetPoint("RIGHT", self.shorten, "LEFT", -8, 0)
		else
			self.problem:SetPoint("RIGHT", self.length, "LEFT", -8, 0)
		end
		self.check:Hide()
		self.nowLabel:Hide()
		self.now:Hide()
		self.meter:Hide()
		return
	end
	self.problem:SetText(COLOUR_GREEN .. L["No problems"] .. COLOUR_CLOSE .. suffix)
	self.statusBackground:SetColorTexture(0, 0, 0, 0.35)
	self.statusRule:SetColorTexture(1, 1, 1, 0.08)
	self.problem:SetPoint("LEFT", parent, "LEFT", 24, 0)
	self.problem:SetPoint("RIGHT", self.nowLabel, "LEFT", -8, 0)
	self.shorten:Hide()
	self.shortenText = nil
	self.check:Show()
	self.nowLabel:Show()
	self.now:Show()
	self.meter:Show()
	local now, hasCommands = self:NowText()
	local nowText
	if now and now ~= "" then
		nowText = now
	elseif hasCommands then
		nowText = COLOUR_MUTED .. L["Nothing fires now"] .. COLOUR_CLOSE
	else
		nowText = COLOUR_MUTED .. L["No commands in this macro yet."] .. COLOUR_CLOSE
	end
	self.now:SetText(nowText)
end

---@param diagnostic MacroAssistDiagnostic
function Editor:ApplyFix(diagnostic)
	if not diagnostic.fix then
		return
	end
	local text = self:GetText()
	local newText = Replace(text, diagnostic.fix.from, diagnostic.fix.to, diagnostic.fix.insert)
	self.setting = true
	self.edit:SetText(newText)
	self.setting = false
	self.edit:SetCursorPosition(diagnostic.fix.from + #diagnostic.fix.insert - 1)
	self.edit:SetFocus()
	self:HideCompletion()
	self:RefreshAll()
end

---@param index integer
function Editor:ShowCompletionTooltip(index)
	local item = self.completion.items[index]
	if not item then
		return
	end
	local row = self.popup.rows[index - self.completion.offset]
	if not row then
		return
	end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:SetText(item.label, 1, 1, 1, 1, true)
	if item.detail and item.detail ~= "" then
		GameTooltip:AddLine(item.detail, 1, 1, 1, true)
	end
	local hint = self.edit:GetScript("OnEnterPressed") and L["Enter to insert. Tab or Shift-Tab to cycle."]
		or L["Click to insert. Tab or Shift-Tab to choose."]
	GameTooltip:AddLine(hint, 0.2, 1, 0.6, true)
	GameTooltip:Show()
end

function Editor:HideCompletionTooltip()
	local owner = GameTooltip:GetOwner()
	if owner and owner:GetParent() == self.popup then
		GameTooltip:Hide()
	end
end

function Editor:HideCompletion()
	self.popup:Hide()
	self:HideCompletionTooltip()
end

---@param delta integer
function Editor:MoveCompletion(delta)
	local count = #self.completion.items
	if count == 0 then
		return
	end
	local selected = self.completion.selected + delta
	if selected < 1 then
		selected = count
	elseif selected > count then
		selected = 1
	end
	self.completion.selected = selected
	self.edit:SetScript("OnEnterPressed", self.acceptCompletion)
	if selected <= self.completion.offset then
		self.completion.offset = selected - 1
	elseif selected > self.completion.offset + POPUP_ROWS then
		self.completion.offset = selected - POPUP_ROWS
	end
	self:RenderCompletion()
	self:ShowCompletionTooltip(selected)
end

---@param item MacroAssistCompletionItem
function Editor:InsertCompletion(item)
	local text = self:GetText()
	local newText = Replace(text, self.completion.from, self.completion.to, item.insert)
	self.setting = true
	self.edit:SetText(newText)
	self.setting = false
	self.edit:SetCursorPosition(self.completion.from + #item.insert - 1)
	self.edit:SetFocus()
	self:HideCompletion()
	self:RefreshAll()
end

function Editor:RefreshCompletions()
	if not self.textArea:GetWidth() or self.textArea:GetWidth() <= 1 then
		return
	end
	local text = self:GetText()
	local cursor = (self.edit:GetCursorPosition() or #text) + 1
	local ctx = ns.Context.ctx
	ctx.members = ns.Context.Members()
	local result = ns.Complete(text, cursor, ctx)
	self.completion.items = result.items or {}
	self.completion.from = result.from or 1
	self.completion.to = result.to or 0
	self.completion.selected = 1
	self.completion.offset = 0
	local first = self.completion.items[1]
	if not first or first.insert == text:sub(self.completion.from, self.completion.to) then
		self:HideCompletion()
		return
	end
	local rowIndex = Editor.RowAtCursor(self.rows, cursor - 1)
	local row = rowIndex and self.rows[rowIndex]
	local line = row and self.parsed and self.parsed.lines[row.line]
	local command = line and line.command and ns.CommandAliases[line.command.nameLower]
	-- A match inside chat prose is optional until the player navigates to a suggestion.
	if first.kind == "member" and command and command.kind == "chat" then
		self.edit:SetScript("OnEnterPressed", nil)
	else
		self.edit:SetScript("OnEnterPressed", self.acceptCompletion)
	end
	self:RenderCompletion()
	self:PositionPopup()
	self.popup:Show()
	self:ShowCompletionTooltip(self.completion.selected)
end

-- The popup never leaves the code surface: its width is capped to the surface, and PositionPopup clamps both the
-- caret's x and the row below it to the surface's edges.
---@return number
function Editor:CompletionWidth()
	local width = math.max(280, math.min(self.wrapWidth, 560))
	local parentWidth = self.parent:GetWidth() or 0
	if parentWidth > 0 then
		width = math.min(width, parentWidth - 8)
	end
	return math.max(160, width)
end

function Editor:RenderCompletion()
	self.popupPointerX, self.popupPointerY = GetCursorPosition()
	local items = self.completion.items
	local first = self.completion.offset + 1
	local last = math.min(#items, self.completion.offset + POPUP_ROWS)
	local width = self:CompletionWidth()
	self.popup:SetWidth(width)
	local helpWidth = width - POPUP_HELP_X - POPUP_TAG_RIGHT - POPUP_TAG_WIDTH - 6
	for index = 1, POPUP_ROWS do
		local row = self.popup.rows[index]
		local itemIndex = first + index - 1
		local item = itemIndex >= first and itemIndex <= last and items[itemIndex] or nil
		if item then
			row:SetID(index)
			row:Show()
			row.label:SetText(TrimToWidth(item.label, self.labelMeasure, POPUP_LABEL_WIDTH))
			local detail = item.detail or ""
			local live = item.live
			if live and live ~= "" then
				local suffix = "  " .. live
				if detail:sub(-#suffix) == suffix then
					detail = detail:sub(1, -#suffix - 1)
				end
			end
			row.detail:SetText(TrimToWidth(detail, self.popupMeasure, helpWidth))
			row.highlight:SetShown(itemIndex == self.completion.selected)
			if live and live ~= "" then
				row.tagBg:Show()
				row.tagText:Show()
				row.tagText:SetText(live)
				if live == L["yes"] then
					row.tagBg:SetColorTexture(0.2, 0.8, 0.4, 0.25)
					row.tagText:SetTextColor(0.2, 1, 0.6)
				else
					row.tagBg:SetColorTexture(1, 1, 1, 0.07)
					row.tagText:SetTextColor(0.55, 0.55, 0.55)
				end
			else
				row.tagBg:Hide()
				row.tagText:Hide()
			end
		else
			row:Hide()
		end
	end
	self.popup:SetHeight(math.max(1, last - first + 1) * POPUP_ROW_HEIGHT + POPUP_INSET_TOP + POPUP_INSET_BOTTOM)
end

function Editor:PositionPopup()
	local cursor = self.edit:GetCursorPosition() or 0
	local index = Editor.RowAtCursor(self.rows, cursor)
	local row = index and self.rows[index]
	if not row then
		return
	end
	local parent = self.parent
	local parentWidth = parent:GetWidth() or 0
	local parentHeight = parent:GetHeight() or 0
	local width = self:CompletionWidth()
	local height = self.popup:GetHeight()
	self.popup:SetWidth(width)
	local x = GUTTER_WIDTH + 10 + TEXT_INSET_LEFT + Editor.RowOffset(row, cursor, self.textMeasure)
	local y = 10 + TEXT_INSET_TOP + row.y + self.lineHeight + 2
	local maxX = math.max(4, parentWidth - width - 4)
	if x > maxX then
		x = maxX
	end
	if x < 4 then
		x = 4
	end
	if parentHeight > 0 and y + height > parentHeight - 4 then
		y = 10 + TEXT_INSET_TOP + row.y - height - 2
	end
	if y < 4 then
		y = 4
	end
	if parentHeight > 0 and y + height > parentHeight - 4 then
		y = math.max(4, parentHeight - height - 4)
	end
	self.popup:ClearAllPoints()
	self.popup:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
end

-- The pitch of one row, for callers that draw the editor's rows outside the editor, such as the Recipes preview.
Editor.LineHeight = LINE_HEIGHT
ns.Editor = Editor
