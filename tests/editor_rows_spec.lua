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
local function render(text)
	local parsed = ns.Parser.Parse(text)
	local rows = ns.Editor.LayoutRows(text, WIDTH, LINE_HEIGHT, widths)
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

local function checkRendering(text, label)
	local editor, rows, parsed = render(text)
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

-- A short macro still draws one FontString per measured row, so the same path serves both.
checkRendering("one two\nthree four\nfive", "short macro")

-- A word too wide for a whole row is not moved to a fresh row: the client keeps filling the current row and breaks
-- the word at the row's edge. The reporter's macro from #348 at 63 columns keeps "/cast " and the first 57 characters
-- of the long condition on line 2's first row, so the caret after "stance:" stays there at column 24.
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

-- An ordinary word that does not fit the rest of the row but does fit a fresh row still moves whole.
local fresh = ns.Editor.LayoutRows("aaaa bbbb", 70, LINE_HEIGHT, widths)
equal(fresh[1].text, "aaaa ", "the ordinary first word keeps its trailing space")
equal(fresh[2].text, "bbbb", "a word that fits a fresh row moves to it whole")

-- The live client's own wrap of the reporter's macro, as #348 records it: editor width 526, a 9-unit advance, a
-- 18.8 row pitch, and a break after the first semicolon, so row 1 holds 36 characters and the wrapped row starts at
-- 0-based cursor position 49. The client's measured span rows are what the editor must lay out.
local CLIENT_ADVANCE = 9
local CLIENT_WIDTH = 526
local CLIENT_PITCH = 18.8

local function characterStarts(text)
	local out = { 1 }
	for index = 2, #text do
		local byte = text:byte(index)
		if byte < 128 or byte >= 192 then
			out[#out + 1] = index
		end
	end
	out[#out + 1] = #text + 1
	return out
end

-- A client FontString: it reports each character's screen rect from its own wrap, which fills a row greedily and
-- prefers to break after a space or a semicolon, falling back to the row edge. That is the rule the live client used
-- on the reported macro: `/cast ` plus `[mod:shift,stance:1]Overpower;` fills row 1 at 36 characters, the 28-character
-- Revenge clause moves whole, and row 2 holds the last 41.
local function clientStarts(text, width)
	local columns = math.max(1, math.floor(width / CLIENT_ADVANCE))
	local bounds = characterStarts(text)
	local starts = { 1 }
	local rowStart = 1
	local lastBreak
	for index = 1, #bounds - 1 do
		if index - rowStart + 1 > columns then
			if lastBreak and lastBreak >= rowStart then
				starts[#starts + 1] = bounds[lastBreak + 1]
				rowStart = lastBreak + 1
			else
				starts[#starts + 1] = bounds[index]
				rowStart = index
			end
			lastBreak = nil
		end
		local char = text:sub(bounds[index], bounds[index + 1] - 1)
		if char == " " or char == ";" then
			lastBreak = index
		end
	end
	return starts
end

local function visualRows(text, width)
	local rows = {}
	local base = 1
	for line in (text .. "\n"):gmatch("(.-)\n") do
		local starts = clientStarts(line, width)
		for index, start in ipairs(starts) do
			local nextStart = starts[index + 1] or (#line + 1)
			rows[#rows + 1] = { from = base + start - 1, to = base + nextStart - 1 }
		end
		base = base + #line + 1
	end
	return rows
end

local function clientFont()
	local font = { text = "", width = CLIENT_WIDTH, wordWrap = true }
	function font:SetText(text)
		self.text = text or ""
	end
	function font:SetWidth(width)
		self.width = width
	end
	function font:SetWordWrap(on)
		self.wordWrap = not not on
	end
	function font:CalculateScreenAreaFromCharacterSpan(left, right)
		if right <= left then
			return nil
		end
		for index, span in ipairs(visualRows(self.text, self.width)) do
			if left >= span.from and left < span.to then
				return {
					{
						left = 0,
						bottom = -(index - 1) * CLIENT_PITCH,
						width = (right - left) * CLIENT_ADVANCE,
						height = 14,
					},
				}
			end
		end
		return nil
	end
	return font
end

local clientWrap = clientFont()
local function clientWidth(text)
	return #plain(text) * CLIENT_ADVANCE
end
local clientWidths = { width = clientWidth }
local clientMeasure = {
	width = clientWidth,
	rowStarts = function(line, width, rowHeight)
		return ns.Editor.MeasureRowStarts(clientWrap, line, width, rowHeight)
	end,
}

-- The measured rows are the client's: a complete first cast row of 36 characters, the wrapped row starting right
-- after Overpower at 0-based position 49, and the rest of the macro on that row. The word layout above holds 58
-- characters and wraps at 71, so this block is what #348 failed on before the fix.
local measuredRows = ns.Editor.LayoutRows(reported, CLIENT_WIDTH, CLIENT_PITCH, clientMeasure)
equal(#measuredRows, 3, "#348: the title and the client's two cast rows")
equal(measuredRows[1].text, "#showtooltip", "#348: the first line is complete")
equal(measuredRows[2].text, "/cast [mod:shift,stance:1]Overpower;", "#348: the client's first cast row")
equal(#measuredRows[2].text, 36, "#348: the client's first cast row holds 36 characters")
equal(measuredRows[2].from - 1, 13, "#348: the first cast row starts after the title's newline")
equal(measuredRows[3].from - 1, 49, "#348: the wrapped row starts after Overpower at position 49")
equal(measuredRows[3].text, "[mod:shift,stance:2]Revenge;Heroic Strike", "#348: the wrapped row holds the rest")
equal(measuredRows[2].y, CLIENT_PITCH, "#348: rows sit on the client's 18.8 pitch")
equal(measuredRows[3].y, 2 * CLIENT_PITCH, "#348: the wrapped row is two pitches down")

-- Clicking a wrapped row lands on the character under the pointer: the row's first character is the wrap position,
-- and ten advances in is the tenth character of that row. A click before the wrap is unchanged.
equal(ns.Editor.ClickTarget(measuredRows[3], 0, clientWidths), 49, "#348: the first character of the wrapped row")
equal(
	ns.Editor.ClickTarget(measuredRows[3], 10 * CLIENT_ADVANCE, clientWidths),
	59,
	"#348: ten characters into the wrapped row"
)
equal(
	ns.Editor.ClickTarget(measuredRows[2], 26 * CLIENT_ADVANCE, clientWidths),
	39,
	"#348: the pre-wrap click on Overpower is unchanged"
)

-- The client advances its caret 18.8 a row where font size plus spacing gives 19. The pitch is taken from the
-- caret itself: its third row at y -37.6 reports 18.8, and the rounded row lookup reports that third row as row 3
-- even against the 19 estimate, where the old floor reported row 2.
local learnedPitch = ns.Editor.CaretPitch(3, -2 * CLIENT_PITCH, 19)
equal(learnedPitch ~= nil and math.abs(learnedPitch - CLIENT_PITCH) < 0.001, true, "#348: the caret pitch is 18.8")
equal(ns.Editor.CaretPitch(1, 0, 19), nil, "#348: the first row says nothing about the pitch")
equal(ns.Editor.CaretPitch(2, -200, 19), nil, "#348: a y far from one row advance is ignored")
equal(ns.Editor.RowAtY(measuredRows, 19, -2 * CLIENT_PITCH), 3, "#348: the third row against the 19 estimate")
equal(ns.Editor.RowAtY(measuredRows, CLIENT_PITCH, -2 * CLIENT_PITCH), 3, "#348: the third row at the caret pitch")
equal(ns.Editor.RowAtY(measuredRows, CLIENT_PITCH, 0), 1, "#348: the first row")

-- #372: the four-clause macro stays fully visible when the client provides no wrap measurement. A span API that
-- answers nothing drops out of the layout, and every word-layout row fits.
local fourClauses =
	"/cast [mod:ctrl] Tremor Totem; [mod:alt] Grounding Totem; [mod:shift] Stoneclaw Totem; Earthbind Totem"
local silent = clientFont()
silent.CalculateScreenAreaFromCharacterSpan = function()
	return nil
end
equal(ns.Editor.MeasureRowStarts(silent, fourClauses, CLIENT_WIDTH), nil, "#372: no span answer is no measurement")
local silentMeasure = {
	width = clientWidth,
	rowStarts = function(line, width, rowHeight)
		return ns.Editor.MeasureRowStarts(silent, line, width, rowHeight)
	end,
}
local fallbackRows = ns.Editor.LayoutRows(fourClauses, CLIENT_WIDTH, LINE_HEIGHT, silentMeasure)
equal(#fallbackRows > 1, true, "#372: the four-clause macro wraps")
local fallbackText = {}
for index, row in ipairs(fallbackRows) do
	equal(clientWidth(row.text) <= CLIENT_WIDTH, true, ("#372: row %d fits the editor"):format(index))
	fallbackText[index] = row.text
end
equal(table.concat(fallbackText), fourClauses, "#372: every byte stays visible")

-- A measurement that claims the whole long line is one row is unusable, not a wrap: drawing it as one FontString
-- would ellipsize the line again. The layout falls back to its own rows, all of which fit.
local lyingMeasure = {
	width = clientWidth,
	rowStarts = function()
		return { 1 }
	end,
}
local guardedRows = ns.Editor.LayoutRows(fourClauses, CLIENT_WIDTH, LINE_HEIGHT, lyingMeasure)
equal(#guardedRows > 1, true, "#372: an unusable measurement falls back to the word layout")
local guardedText = {}
for index, row in ipairs(guardedRows) do
	equal(clientWidth(row.text) <= CLIENT_WIDTH, true, ("#372: guarded row %d fits the editor"):format(index))
	guardedText[index] = row.text
end
equal(table.concat(guardedText), fourClauses, "#372: the guarded layout keeps every byte")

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
