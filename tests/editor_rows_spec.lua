-- The editor draws every laid-out visual row as its own FontString. A word-wrapped FontString breaks a token its own
-- way, so a pasted line wider than the editor used to run past its edge while the gutter followed the measured rows.
-- The spec models the client, then checks every measured row is drawn once, in order, at the layout's offset, with
-- each line number beside the first row of the line it names.
local checks = 0
local function equal(actual, expected, label)
	checks = checks + 1
	assert(actual == expected, ("%s: expected %q, got %q"):format(label, tostring(expected), tostring(actual)))
end

local ns = {}
local function load(path)
	local chunk = assert(loadfile(path))
	chunk("MacroAssistForever", ns)
end
load("Locales/enUS.lua")
load("Core/Lexer.lua")
load("Core/Parser.lua")
load("Core/Highlight.lua")
load("UI/Editor.lua")

local ADVANCE = 10
local LINE_HEIGHT = 19
-- At 70 units a row holds seven characters, so ordinary macro lines wrap and one long condition token is split.
local WIDTH = 70

-- The text a FontString actually paints, with the overlay's colour codes and doubled pipes removed.
local function plain(text)
	local pipe = "\1"
	text = text:gsub("||", pipe)
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	return (text:gsub(pipe, "|"))
end

-- The mono font's fixed advance, as the editor's textMeasure reports it.
local measured = { text = "" }
function measured:SetText(text)
	self.text = text or ""
end
function measured:GetStringWidth()
	return #plain(self.text) * ADVANCE
end
local widths = {
	width = function(text)
		measured:SetText(text)
		return measured:GetStringWidth()
	end,
}

-- A model of the client's own wrap, which is deliberately not the editor's word layout: it fills a row with whole
-- characters and prefers to break after a space or a semicolon, falling back to the row edge for a token with
-- neither. The reporter's condition list breaks after its first semicolon, which is exactly the break a width search
-- over words cannot infer.
local function characterStarts(text)
	local out = { 1 }
	local index = 1
	while index <= #text do
		index = index + 1
		while index <= #text do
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

local function clientRowStarts(line, width)
	local columns = math.max(1, math.floor(width / ADVANCE))
	local bounds = characterStarts(line)
	local function isBreak(index)
		local char = line:sub(bounds[index], bounds[index + 1] - 1)
		return char == " " or char == ";"
	end
	local starts = { 1 }
	local rowStart = 1
	local count = 0
	local lastBreak
	for index = 1, #bounds - 1 do
		if count + 1 > columns then
			if lastBreak and lastBreak >= rowStart then
				starts[#starts + 1] = bounds[lastBreak + 1]
				rowStart = lastBreak + 1
				count = index - rowStart
				lastBreak = nil
				for earlier = rowStart, index - 1 do
					if isBreak(earlier) then
						lastBreak = earlier
					end
				end
			else
				starts[#starts + 1] = bounds[index]
				rowStart = index
				count = 0
				lastBreak = nil
			end
		end
		count = count + 1
		if isBreak(index) then
			lastBreak = index
		end
	end
	return starts
end

local client = {
	width = widths.width,
	rowStarts = clientRowStarts,
}

-- A FontString stand-in for the editor's hidden measure. It answers the span API from the same client model over the
-- half-open byte range [left, right), with row k's bottom at -k * LINE_HEIGHT. `wrapSpace` says what a space at the
-- end of a wrapped row reports: "nil" or "empty".
local function areaMeasure(wrapSpace)
	local value = { text = "", width = 0, spans = {}, emptySpaces = 0 }
	function value:SetText(text)
		self.text = text or ""
	end
	function value:SetWidth(width)
		self.width = width
	end
	function value:SetWordWrap(on)
		self.wordWrap = not not on
	end
	function value:CalculateScreenAreaFromCharacterSpan(left, right)
		self.spans[#self.spans + 1] = { left, right }
		if right <= left then
			return nil
		end
		local rows = clientRowStarts(self.text, self.width)
		local function rowOf(byte)
			local row = 0
			for index, start in ipairs(rows) do
				if byte >= start then
					row = index - 1
				end
			end
			return row
		end
		local char = self.text:sub(left, right - 1)
		local row = rowOf(left)
		if char == " " and right <= #self.text and rowOf(right) > row then
			self.emptySpaces = self.emptySpaces + 1
			if wrapSpace == "nil" then
				return nil
			elseif wrapSpace == "empty" then
				return {}
			end
		end
		return { { left = 0, bottom = -row * LINE_HEIGHT, width = ADVANCE, height = LINE_HEIGHT } }
	end
	return value
end

-- A FontString as this client draws one: with word wrap off it paints only the first line of its text. The point,
-- width and shown state are recorded so a check can read the row the editor placed.
local function fontString()
	local value = { text = "", wordWrap = true, shown = true, width = 0, y = 0 }
	function value:SetText(text)
		self.text = text or ""
	end
	function value:GetText()
		return self.text
	end
	function value:SetWidth(width)
		self.width = width
	end
	function value:GetWidth()
		return self.width
	end
	function value:SetWordWrap(on)
		self.wordWrap = not not on
	end
	function value:CanWordWrap()
		return self.wordWrap
	end
	function value:SetPoint(_point, _target, _targetPoint, _x, y)
		self.y = y or 0
	end
	function value:GetPointY()
		return self.y
	end
	function value.SetTextColor() end
	function value.SetJustifyH() end
	function value.SetSpacing() end
	function value:Show()
		self.shown = true
	end
	function value:Hide()
		self.shown = false
	end
	function value:IsShown()
		return self.shown
	end
	function value:DrawableText()
		if self.wordWrap == false then
			return plain(self.text):match("^[^\n]*") or ""
		end
		return plain(self.text)
	end
	return value
end

local function region()
	local value = { fonts = {} }
	function value:CreateFontString()
		local font = fontString()
		self.fonts[#self.fonts + 1] = font
		return font
	end
	return value
end

-- Run the real layout and the real overlay placement over a fake client, so the assertions below read exactly what
-- the editor asked the client to draw.
local function render(text, measure)
	local parsed = ns.Parser.Parse(text)
	local rows = ns.Editor.LayoutRows(text, WIDTH, LINE_HEIGHT, measure or widths)
	local editor = setmetatable({
		rows = rows,
		wrapWidth = WIDTH,
		lineHeight = LINE_HEIGHT,
		lineFonts = {},
		numberFonts = {},
		overlay = region(),
		gutter = region(),
	}, { __index = ns.Editor })
	editor:LayoutLines(parsed)
	return editor, rows, parsed
end

local function checkRendering(text, label, measure)
	local editor, rows, parsed = render(text, measure)
	equal(#editor.lineFonts, #rows, label .. ": every measured row has its own FontString")
	for index, row in ipairs(rows) do
		local font = editor.lineFonts[index]
		equal(font:CanWordWrap(), false, ("%s: row %d is left to wrap again"):format(label, index))
		equal(font:GetWidth(), WIDTH, ("%s: row %d is not the editor's width"):format(label, index))
		equal(font:GetPointY(), -row.y, ("%s: row %d is not at the layout's offset"):format(label, index))
		equal(font:DrawableText(), row.text, ("%s: row %d draws the wrong text"):format(label, index))
	end
	local firstRow = {}
	for _, row in ipairs(rows) do
		firstRow[row.line] = firstRow[row.line] or row.y
	end
	equal(#editor.numberFonts, #parsed.lines, label .. ": every line has one number")
	for line = 1, #parsed.lines do
		equal(
			editor.numberFonts[line]:GetPointY(),
			-(firstRow[line] or 0),
			("%s: line %d's number is not beside its first row"):format(label, line)
		)
	end
end

-- One 250-character line, with a condition token wider than the editor and many words after it, as a long pasted
-- command line has. The measured layout splits both the token and the words; the overlay must follow those rows.
local condition = "[@mouseover,harm,nodead][@target,harm,nodead][@focus,harm,nodead]"
local longLine = "/cast " .. condition .. " " .. string.rep("Shadow Bolt ", 15)
equal(#longLine >= 250, true, "the sample line is not about 250 characters")
checkRendering(longLine, "one long line")

-- Several long lines pasted at once: every line's number stays beside its own first row, and no line's text is
-- pushed past the right edge or onto the next line's number.
local pasted = table.concat({
	"#showtooltip",
	longLine,
	"/cast " .. condition .. " Serpent Sting",
	"/petattack " .. condition,
	"/startattack",
}, "\n")
checkRendering(pasted, "several long lines")
-- The same overlay contract holds over rows read from the client's own wrap, not only the word layout.
checkRendering(pasted, "several long lines, client wrap", client)

-- A short macro still draws one FontString per measured row, so the same path serves both.
checkRendering("one two\nthree four\nfive", "short macro")

-- The word layout, still used by the Recipes preview, which has no EditBox to match: a word too wide for a whole row
-- is not moved to a fresh row but fills the current row and breaks at the row's edge. The reporter's macro from #348
-- at 63 columns keeps "/cast " and the first 57 characters of the long condition on line 2's first row, so the caret
-- after "stance:" stays there at column 24. The editor does not use this shape; the checks below read its client wrap.
local reported = "#showtooltip\n/cast [mod:shift,stance:1]Overpower;[mod:shift,stance:2]Revenge;Heroic Strike"
local reportedRows = ns.Editor.LayoutRows(reported, 63 * ADVANCE, LINE_HEIGHT, widths)
equal(#reportedRows, 3, "line 1 plus the wrapped condition make three rows")
equal(reportedRows[2].line, 2, "the wrapped word is on line 2")
equal(reportedRows[2].row, 0, "the wrapped word starts on line 2's first row")
equal(
	reportedRows[2].text,
	"/cast [mod:shift,stance:1]Overpower;[mod:shift,stance:2]Revenge",
	"a too-wide word fills the current row before it is broken"
)
equal(reportedRows[3].text, ";Heroic Strike", "the rest of the broken word continues on the next row")
local caret = 37
equal(ns.Editor.RowAtCursor(reportedRows, caret), 2, "the caret after stance: sits on line 2's first row")
equal(ns.Editor.RowOffset(reportedRows[2], caret, widths), 240, "the caret after stance: sits at column 24")

-- The editor's own path reads the client's wrap instead, so the rows are the ones the EditBox types through. On the
-- reporter's condition line at 63 columns the client breaks after the first semicolon, not at the row edge.
local reportedLine = "/cast [mod:shift,stance:1]Overpower;[mod:shift,stance:2]Revenge;Heroic Strike"
local clientRows = ns.Editor.LayoutRows(reportedLine, 63 * ADVANCE, LINE_HEIGHT, client)
equal(#clientRows, 2, "the client wraps the condition line into two rows")
equal(clientRows[1].text, "/cast [mod:shift,stance:1]Overpower;", "the first client row ends after the semicolon")
equal(
	clientRows[2].text,
	"[mod:shift,stance:2]Revenge;Heroic Strike",
	"the second client row starts at the next condition"
)
equal(clientRows[1].from, 1, "the first row starts at the first byte")
equal(clientRows[2].from, 37, "the second row starts at the client's wrap point")
equal(clientRows[2].line, 1, "both rows belong to the condition line")
equal(ns.Editor.RowAtCursor(clientRows, 45), 2, "the caret 9 characters into the second row is on row 2")
equal(ns.Editor.RowOffset(clientRows[2], 45, client), 9 * ADVANCE, "the caret sits 9 advances into the row")
equal(ns.Editor.ClickTarget(clientRows[2], 9 * ADVANCE, client), 45, "a click at 9 advances lands at cursor 45")

-- The whole macro still puts line 2's rows where the client does, after line 1's row.
local clientMacroRows = ns.Editor.LayoutRows("#showtooltip\n" .. reportedLine, 63 * ADVANCE, LINE_HEIGHT, client)
equal(#clientMacroRows, 3, "line 1 plus the client's two rows make three rows")
equal(clientMacroRows[2].line, 2, "the second row is line 2's first")
equal(clientMacroRows[3].line, 2, "the third row is line 2's second")
equal(clientMacroRows[2].text, "/cast [mod:shift,stance:1]Overpower;", "the macro's line 2 keeps the client's break")
equal(
	clientMacroRows[3].from,
	clientMacroRows[2].from + #clientMacroRows[2].text,
	"the second row starts after the semicolon break"
)

-- A multibyte character is never split across the client's rows.
local utf8Line = "/cast " .. string.rep("é", 40)
local utf8Rows = ns.Editor.LayoutRows(utf8Line, 70, LINE_HEIGHT, client)
equal(#utf8Rows > 1, true, "the multibyte line wraps")
equal(
	table.concat((function()
		local texts = {}
		for _, row in ipairs(utf8Rows) do
			texts[#texts + 1] = row.text
		end
		return texts
	end)()),
	utf8Line,
	"the client rows keep every multibyte character"
)
for index, row in ipairs(utf8Rows) do
	local ascii = row.text:gsub("\195\169", "")
	equal(ascii == "" or ascii == "/cast ", true, ("row %d split a multibyte character: %q"):format(index, row.text))
end

-- MeasureRowStarts reads a FontString's own wrap. A space a wrap consumed may report no rect at all, as nil or an
-- empty table; either way it stays on the row before, so the following word still starts the next row.
for _, kind in ipairs({ "nil", "empty" }) do
	local measure = areaMeasure(kind)
	local starts = ns.Editor.MeasureRowStarts(measure, "aaaa bbbb", 70)
	equal(#starts, 2, ("%s wrap space: the line wraps once"):format(kind))
	equal(starts[1], 1, ("%s wrap space: the first row starts at 1"):format(kind))
	equal(starts[2], 6, ("%s wrap space: the second row starts at the word"):format(kind))
	equal(measure.emptySpaces, 1, ("%s wrap space: the fake reported the wrap space as empty"):format(kind))
	equal(measure.text, "", ("%s wrap space: the measure is cleared afterwards"):format(kind))
end

-- The measured wrap on the reporter's line puts the second row start exactly where the client put it. The line is
-- 770 units wide at the editor's 630, so the two rows prove every span covers complete characters rather than an
-- empty byte, byte range that reports no rect and leaves the line as one row.
local measure = areaMeasure("nil")
local measuredStarts = ns.Editor.MeasureRowStarts(measure, reportedLine, 63 * ADVANCE)
equal(#measuredStarts, 2, "#348: the measured condition line wraps into two rows")
equal(measuredStarts[1], 1, "#348: the measured first row starts at 1")
equal(measuredStarts[2], 37, "#348: the measured second row starts at the next condition")
equal(measure.text, "", "the measured condition line is cleared afterwards")
local layoutMeasure = areaMeasure("nil")
local measuredRows = ns.Editor.LayoutRows(reported, 63 * ADVANCE, LINE_HEIGHT, {
	width = widths.width,
	rowStarts = function(line, width)
		return ns.Editor.MeasureRowStarts(layoutMeasure, line, width)
	end,
})
equal(#measuredRows, 3, "#348: the macro lays out as three complete rows")
equal(measuredRows[1].text, "#showtooltip", "#348: the first line is complete")
equal(measuredRows[2].text, "/cast [mod:shift,stance:1]Overpower;", "#348: the first cast row is complete")
equal(measuredRows[3].text, "[mod:shift,stance:2]Revenge;Heroic Strike", "#348: the second cast row is complete")

-- The measure asks for each complete character span, so a continuation byte never begins or ends a row.
local utf8Measure = areaMeasure("nil")
local measuredUtf8Starts = ns.Editor.MeasureRowStarts(utf8Measure, utf8Line, 70)
equal(#measuredUtf8Starts > 1, true, "the measured multibyte line wraps")
local utf8Bounds = characterStarts(utf8Line)
local nextBoundary = {}
for index = 1, #utf8Bounds - 1 do
	nextBoundary[utf8Bounds[index]] = utf8Bounds[index + 1]
end
local multibyteSpans = 0
for _, span in ipairs(utf8Measure.spans) do
	local left, right = span[1], span[2]
	equal(nextBoundary[left] ~= nil, true, ("byte %d queried is not a character start"):format(left))
	equal(right, nextBoundary[left], ("byte %d's span does not end at the next character boundary"):format(left))
	if right - left > 1 then
		multibyteSpans = multibyteSpans + 1
	end
end
equal(multibyteSpans > 0, true, "the measured line queried a complete multibyte character")
equal(utf8Measure.text, "", "the measured multibyte line is cleared afterwards")

-- An ordinary word that does not fit the rest of the row but does fit a fresh row still moves whole.
local fresh = ns.Editor.LayoutRows("aaaa bbbb", 70, LINE_HEIGHT, widths)
equal(fresh[1].text, "aaaa ", "the ordinary first word keeps its trailing space")
equal(fresh[2].text, "bbbb", "a word that fits a fresh row moves to it whole")

-- When not even the first character of the too-wide word fits after the spaces, the row still ends after those
-- spaces instead of handing a leading space to the next row.
local noWordRoom = ns.Editor.LayoutRows("aaaaaaa bbbbbbbbbbbb", 70, LINE_HEIGHT, widths)
equal(#noWordRoom, 3, "the too-wide word after a full row wraps twice")
equal(noWordRoom[1].text, "aaaaaaa ", "the first row keeps the space before the too-wide word")
equal(noWordRoom[2].text, "bbbbbbb", "the next row starts with the word, not a space")
equal(noWordRoom[3].text, "bbbbb", "the rest of the word follows")

local twoSpaces = ns.Editor.LayoutRows("/cast  bbbbbbbbbbbbbbbbbbbb", 60, LINE_HEIGHT, widths)
equal(#twoSpaces, 5, "the command and the too-wide word make five rows")
equal(twoSpaces[1].text, "/cast  ", "the command row keeps both spaces before the too-wide word")
equal(twoSpaces[2].text, "bbbbbb", "the next row starts with the word, not a space")
equal(twoSpaces[3].text, "bbbbbb", "the word continues")
equal(twoSpaces[4].text, "bbbbbb", "the word continues")
equal(twoSpaces[5].text, "bb", "the word's last piece follows")

-- The EditBox draws its selection above the coloured rows, so an opaque selection would hide the selected text.
local alpha = ns.Editor.SELECTION_COLOR[4]
equal(alpha > 0 and alpha < 1, true, "the selection colour is translucent")

print(("editor rows: %d checks"):format(checks))
