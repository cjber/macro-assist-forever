-- The icon picker's cost: the scroll box gets a row count, and a row finds its icons only when it is shown. Names are
-- read a slice per frame. Search, kind filtering and the status line still answer as before.
local checks = 0
local function equal(actual, expected, label)
	checks = checks + 1
	assert(actual == expected, ("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)))
end
local function yes(value, label)
	checks = checks + 1
	assert(value, label)
end

local ns = {
	Readable = function(value)
		return value
	end,
	Context = { ctx = { spells = {} } },
}
local function load(path)
	local chunk = assert(loadfile(path))
	chunk("MacroAssistForever", ns)
end
load("Locales/enUS.lua")
load("Core/Lexer.lua")
load("Core/Parser.lua")
load("Data/Commands.lua")
load("Core/Icons.lua")
load("UI/IconSelector.lua")
local Icons = assert(ns.Icons)
local Picker = assert(ns.IconPicker)

-- A 27,714-icon client, the size the live provider hands the picker. Every hundredth icon is a Hunter class icon so
-- the kind filter has something to keep.
local TOTAL = 27714
local FIRST = 1000001
local HUNTER_ICONS = math.floor(TOTAL / 100)
local allIcons = {}
local names = {}
for index = 1, TOTAL do
	local icon = FIRST + index - 1
	allIcons[index] = icon
	if index % 100 == 0 then
		names[icon] = ("ability_hunter_icon_%05d"):format(index)
	else
		names[icon] = ("inv_misc_icon_%05d"):format(index)
	end
end
Icons.names, Icons.nextName = names, nil

local fileNameCalls = 0
local fileName = Icons.FileName
Icons.FileName = function(icon)
	if type(icon) == "number" and icon >= FIRST and icon < FIRST + TOTAL then
		fileNameCalls = fileNameCalls + 1
	end
	return fileName(icon)
end

_G.BreakUpLargeNumbers = tostring
_G.CreateIndexRangeDataProvider = function(size)
	return { size = size }
end

local picker = setmetatable({
	editor = {
		NowRaw = function()
			return ""
		end,
	},
	searchBox = {
		SetWidth = function() end,
		SetText = function() end,
		SetFocus = function() end,
	},
	dropdown = {
		SetText = function() end,
		GetWidth = function()
			return 110
		end,
	},
	scrollBox = {
		GetWidth = function()
			return 800
		end,
		SetDataProvider = function(self, provider)
			self.provider = provider
		end,
		ScrollToBegin = function() end,
		ForEachFrame = function() end,
	},
	statusText = {
		SetText = function(self, text)
			self.text = text
		end,
	},
	allIcons = allIcons,
	macroIcons = {},
	show = "all",
	search = "",
	ready = 0,
	className = "Hunter",
}, { __index = Picker })
function picker:Show()
	self.shown = true
	-- A list resized while hidden redraws the rows it had as soon as it is shown.
	if self.sections then
		self:RowAt(1)
	end
end
function picker:Hide()
	self.shown = false
end
function picker:SetScript(name, handler)
	self[name] = handler
end
function picker:IsShown()
	return self.shown == true
end
function picker.GetWidth(_)
	return 840
end

picker:Open(134400, "", "Hunter")
equal(fileNameCalls, 0, "opening read the name of every icon")

-- Walking every row shows each section's heading once and every icon once, in the client's order.
local headings, shown = {}, {}
for index = 1, picker.scrollBox.provider.size do
	local section, first = picker:RowAt(index)
	if not first then
		headings[#headings + 1] = section.title
	elseif section.icons == allIcons then
		for column = 1, picker.columns do
			shown[#shown + 1] = section.icons[first + column]
		end
	end
end
equal(table.concat(headings, ", "), "From this macro, Spellbook, All icons", "the headings are not in order")
equal(#shown, TOTAL, "the rows do not cover every icon")
for index, entry in ipairs(shown) do
	assert(entry == allIcons[index], "the rows changed the client's order")
end

-- The names are read a slice per frame after opening, and the handler ends with the table.
Icons.names, Icons.nextName = {}, 1
local lines = {}
for index = 1, TOTAL do
	lines[index] = (FIRST + index - 1) .. "=" .. names[FIRST + index - 1]
end
ns.IconNameText = table.concat(lines, "\n") .. "\n"
picker:Open(134400, "", "Hunter")
picker:OnUpdate()
yes(Icons.nextName, "one frame read the whole name table")
_G.GameTooltip = { Hide = function() end }
picker:Close()
equal(picker.OnUpdate, nil, "closing the picker left its frame handler running")
picker:Open(134400, "", "Hunter")
local frames = 1
while picker.OnUpdate do
	picker:OnUpdate()
	frames = frames + 1
end
yes(frames <= 35, ("getting ready for a search took %d frames"):format(frames))
equal(type(allIcons[TOTAL]), "table", "the last icon was not made ready")
equal(Icons.names[FIRST + TOTAL - 1], names[FIRST + TOTAL - 1], "the last name was not read")

-- Filtering the whole client list is the one walk a kind filter may do, once.
fileNameCalls = 0
picker:SetKind("class", "hunter")
yes(fileNameCalls > 0, "the kind filter did not read the icon names")
equal(#picker:KindIcons({ kind = "class", token = "hunter" }), HUNTER_ICONS, "the Hunter filter kept the wrong icons")
fileNameCalls = 0
picker:SetKind("class", "hunter")
equal(fileNameCalls, 0, "switching back to the same kind read every icon again")

picker:Open(134400, "", "Hunter")
equal(fileNameCalls, 0, "the second Open read every icon's label")
yes(picker.allIcons == allIcons, "the second Open rebuilt the client icon list")

picker:SetSearch("hunter")
equal(picker.sections[1].title, "Your spells", "search does not start with Your spells")
equal(picker.sections[2].title, "All icons", "search does not follow with All icons")
equal(picker.sections[2].note, HUNTER_ICONS .. " matches", "the icon matches have no count")
equal(#picker.sections[2].icons, HUNTER_ICONS, "search found the wrong number of Hunter icons")

-- Selecting an icon names it in the status line, read lazily from the client table.
picker:SetSearch("")
picker:SetSelected(FIRST)
equal(picker.statusText.text, names[FIRST], "the status line did not name the selected icon")

print(("icon picker: %d checks"):format(checks))
