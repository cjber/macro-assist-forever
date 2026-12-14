local _, ns = ...

if ns.broken then
	return
end

-- What the icon picker needs to know without the client: the client's FileDataID-to-name table, the spells and items
-- a macro casts in clause order, and the division of a file name into a class, a spell school or an item slot. It
-- never touches the game, so every part of it is covered by a spec.

local Icons = {}

-- A file name under interface/icons/ names its subject: ability_<class>_, spell_<school>_, inv_<slot>_. Only tokens
-- the client's icon set actually uses are filters; the file name is the only source, so no table of subjects ships.
Icons.ClassOrder = {
	"warrior",
	"paladin",
	"hunter",
	"rogue",
	"priest",
	"deathknight",
	"shaman",
	"mage",
	"warlock",
	"monk",
	"druid",
	"demonhunter",
	"evoker",
}
Icons.SchoolOrder = { "physical", "holy", "fire", "nature", "frost", "shadow", "arcane" }
Icons.SlotOrder = { "head", "chest", "hands", "weapons", "shields", "jewelry", "consumables" }

local CLASSES = {}
for _, token in ipairs(Icons.ClassOrder) do
	CLASSES[token] = true
end
local SCHOOLS = {}
for _, token in ipairs(Icons.SchoolOrder) do
	SCHOOLS[token] = true
end

-- An inv_<token>_ file name, folded into the seven item groups the filter offers.
local SLOTS = {
	helm = "head",
	helmet = "head",
	chest = "chest",
	robe = "chest",
	glove = "hands",
	gauntlets = "hands",
	sword = "weapons",
	axe = "weapons",
	mace = "weapons",
	staff = "weapons",
	polearm = "weapons",
	bow = "weapons",
	crossbow = "weapons",
	gun = "weapons",
	thrown = "weapons",
	wand = "weapons",
	knife = "weapons",
	dagger = "weapons",
	fist = "weapons",
	spear = "weapons",
	weapon = "weapons",
	shield = "shields",
	buckler = "shields",
	ring = "jewelry",
	trinket = "jewelry",
	jewelry = "jewelry",
	necklace = "jewelry",
	potion = "consumables",
	flask = "consumables",
	drink = "consumables",
	food = "consumables",
}

-- Commands whose comma-separated arguments name the spells and items a macro acts on, the same set the summary uses.
local ACTION_COMMANDS = {
	cast = true,
	use = true,
	castsequence = true,
	castrandom = true,
	usetoy = true,
}

-- The client's file names by FileDataID, read out of ns.IconNameText by ReadNames. nextName is where the reading
-- stopped in that text, and nil once every name is read.
---@type table<number, string>
Icons.names = {}
---@type integer?
Icons.nextName = 1

-- Reads the next names, or all that are left without a limit, so the picker can spread the whole table over frames.
---@param limit integer?
---@return boolean done
function Icons.ReadNames(limit)
	local text, names = ns.IconNameText, Icons.names
	local from = Icons.nextName
	local left = limit or math.huge
	while from and left > 0 do
		local _, last, id, name = text:find("(%d+)=([^\r\n]+)", from)
		if last then
			names[tonumber(id)] = name
		end
		from = last and last + 1
		left = left - 1
	end
	Icons.nextName = from
	return from == nil
end

-- The client's own macro icon list, as FileDataIDs: the first ns.IconListSize lines of ns.IconNameText, in its order.
-- The first GetMacroIcons or GetMacroItemIcons call in a session freezes the game for seconds while the client builds
-- that list, so neither is called and the addon ships the list for its build (#403).
---@param files (table|string|number)[]
function Icons.AppendList(files)
	local text, size = ns.IconNameText, ns.IconListSize
	local index, added = #files, 0
	for id in text:gmatch("(%d+)=[^\n]*\n") do
		if added == size then
			return
		end
		added = added + 1
		files[index + added] = tonumber(id)
	end
end

-- One entry of an icon list: a loose list holds paths, the shipped list holds FileDataIDs, and one becomes an entry
-- when it is first needed: making an entry for every client icon at once is a freeze the player sees.
---@param icons (table|string|number)[]
---@param index integer
---@return table?
function Icons.EntryAt(icons, index)
	local file = icons[index]
	if file == nil or type(file) == "table" then
		return file
	end
	local entry = { icon = tonumber(file) or ([[INTERFACE\ICONS\]] .. file) }
	icons[index] = entry
	return entry
end

-- An icon as the client hands it over: a FileDataID for most entries, or a path for the loose icon lists. Both become
-- the lowercase file name under interface/icons/, which is what the search, the tooltip and the filters read.
---@param icon any
---@return string?
function Icons.FileName(icon)
	if type(icon) == "number" then
		local name = Icons.names[icon]
		if not name and Icons.nextName then
			-- Not read yet: find this one line instead of reading the table up to it. The plain find is what makes it
			-- cheap. Only the first line has no line break before it.
			local text, line = ns.IconNameText, icon .. "="
			local _, last = text:find("\n" .. line, 1, true)
			if not last and text:sub(1, #line) == line then
				last = #line
			end
			name = last and text:match("^[^\r\n]+", last + 1)
			Icons.names[icon] = name
		end
		return name
	end
	if type(icon) == "string" and icon ~= "" then
		local name = icon:match("([^\\/]+)$") or icon
		name = name:gsub("%.[%w]+$", "")
		name = name:lower()
		return name ~= "" and name or nil
	end
end

-- The FileDataID of an icon the client handed over as a path, or the icon itself when the table has no such file.
---@param icon any
---@return any
function Icons.FileID(icon)
	if type(icon) ~= "string" then
		return icon
	end
	local start = ns.IconNameText:find("=" .. (Icons.FileName(icon) or "") .. "\n", 1, true)
	return start and tonumber(ns.IconNameText:sub(math.max(1, start - 12), start - 1):match("%d+$")) or icon
end

---@param text string?
---@param needle string
---@return boolean
function Icons.Matches(text, needle)
	if type(text) ~= "string" or needle == "" then
		return false
	end
	return text:lower():find(needle:lower(), 1, true) ~= nil
end

-- One icon as the store may hand it over either way: the same file, a FileDataID or a path, is one icon.
---@param first any
---@param second any
---@return boolean
function Icons.Same(first, second)
	if first == second then
		return true
	end
	if type(first) == "number" and type(second) == "number" then
		return false
	end
	if type(first) == "string" and type(second) == "string" then
		local firstName = first:match("([^\\/]+)$") or first
		local secondName = second:match("([^\\/]+)$") or second
		return firstName:lower() == secondName:lower()
	end
	local firstName = Icons.FileName(first)
	local secondName = Icons.FileName(second)
	return firstName ~= nil and firstName == secondName
end

-- The spells and items a macro acts on, in the order its clauses name them, with a client resolver turning each name
-- into an icon and the label the player sees. A name the client does not know, or an icon already listed, is skipped.
---@param body string
---@param resolve fun(name: string): table?
---@return table[]
function Icons.Actions(body, resolve)
	local out = {}
	local seen = {}
	if type(body) ~= "string" or body == "" or type(resolve) ~= "function" then
		return out
	end
	for _, line in ipairs(ns.Parser.Parse(body).lines) do
		local command = line.command and ns.CommandAliases[line.command.nameLower]
		if line.kind == "command" and command and ACTION_COMMANDS[command.name] then
			for _, clause in ipairs(line.clauses) do
				if clause.args then
					for _, item in ipairs(clause.args.items) do
						if item.name and item.name ~= "" then
							local entry = resolve(item.name)
							if entry and entry.icon ~= nil and not seen[entry.icon] then
								seen[entry.icon] = true
								out[#out + 1] = entry
							end
						end
					end
				end
			end
		end
	end
	return out
end

-- The spell #showtooltip names, or nil when the directive has no argument. The live action is the editor's Now
-- result: a macro's #showtooltip with no argument shows what the client would run, which a segment can only decide
-- with SecureCmdOptionParse, not from the body alone.
---@param body string
---@return string?
function Icons.TooltipTarget(body)
	if type(body) ~= "string" or body == "" then
		return nil
	end
	for _, line in ipairs(ns.Parser.Parse(body).lines) do
		if line.kind == "directive" and line.directive == "showtooltip" then
			for _, clause in ipairs(line.clauses) do
				if clause.args then
					for _, item in ipairs(clause.args.items) do
						if item.name and item.name ~= "" then
							return item.name
						end
					end
				end
			end
		end
	end
end

-- Search results: the player's own spells and items whose name matches come first, then every icon whose file name
-- holds the text, in the client's own order. Both lists are case-insensitive plain substrings.
---@param known table[]
---@param icons (table|string|number)[]
---@param needle string
---@return table[] spells
---@return table[] matches
function Icons.Search(known, icons, needle)
	local spells = {}
	local matches = {}
	if type(needle) ~= "string" or needle == "" then
		return spells, matches
	end
	local lowered = needle:lower()
	local seen = {}
	for _, entry in ipairs(known) do
		if entry.icon ~= nil and Icons.Matches(entry.label, needle) and not seen[entry.icon] then
			seen[entry.icon] = true
			spells[#spells + 1] = entry
		end
	end
	-- The icon list runs to every client icon. File names are lowercase already, so only the needle is lowered, once,
	-- rather than both strings for every icon on every keystroke.
	Icons.ReadNames()
	local names = Icons.names
	for index = 1, #icons do
		local entry = Icons.EntryAt(icons, index) --[[@as table]]
		local name = names[entry.icon] or Icons.FileName(entry.icon)
		if name and name:find(lowered, 1, true) then
			matches[#matches + 1] = entry
		end
	end
	return spells, matches
end

-- The filter a file name answers: a class (ability_<class>_), a spell school (spell_<school>_) or an item slot
-- (inv_<slot>_). A name the filter has no group for answers nothing.
---@param name string?
---@return string? kind
---@return string? token
function Icons.Kind(name)
	if type(name) ~= "string" then
		return nil, nil
	end
	local token = name:match("^ability_(%w+)_")
	if token and CLASSES[token] then
		return "class", token
	end
	token = name:match("^spell_(%w+)_")
	if token and SCHOOLS[token] then
		return "school", token
	end
	token = name:match("^inv_(%w+)_")
	if token and SLOTS[token] then
		return "slot", SLOTS[token]
	end
	return nil, nil
end

ns.Icons = Icons
