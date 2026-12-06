local _, ns = ...

if ns.broken then
	return
end

-- The client registers a slash command under a key and puts its words in SLASH_<KEY>1, SLASH_<KEY>2, ...; an emote
-- uses EMOTE<id>_CMD1, EMOTE<id>_CMD2, ... The client reads each family from 1 until the first nil
-- (Blizzard_ChatFrameBase/Shared/ChatFrameUtil.lua). Data/Commands.lua is generated from one GlobalStrings extract, so
-- it carries the words of that extract only. Replace each command's words with the active client's words for the same
-- explicit global prefixes, keeping the entry's kind, category and conditions. With no client registration at all (a
-- spec or a partial load), the generated table stays as it is.

---@param prefix string
---@return string[]
local function ActiveWords(prefix)
	local words = {}
	local index = 1
	while true do
		local word = _G[prefix .. index]
		if type(word) ~= "string" then
			break
		end
		if word:sub(1, 1) == "/" and #word > 1 then
			words[#words + 1] = word:sub(2):lower()
		end
		index = index + 1
	end
	return words
end

---@param command MacroAssistCommand
---@param words string[]
---@return string[]
local function Ordered(command, words)
	local wanted = {}
	for _, word in ipairs(words) do
		wanted[word] = true
	end
	local ordered = {}
	if wanted[command.name] then
		ordered[#ordered + 1] = command.name
		wanted[command.name] = nil
	end
	for _, alias in ipairs(command.aliases) do
		if wanted[alias] then
			ordered[#ordered + 1] = alias
			wanted[alias] = nil
		end
	end
	local rest = {}
	for alias in pairs(wanted) do
		rest[#rest + 1] = alias
	end
	table.sort(rest)
	for _, alias in ipairs(rest) do
		ordered[#ordered + 1] = alias
	end
	return ordered
end

local active = false
local activeWords = {}
for _, command in ipairs(ns.Commands) do
	local words = {}
	for _, prefix in ipairs(command.keys) do
		-- ChatFrameUtil.ImportEmoteTokensToHash only registers aliases for IDs with a token.
		if command.kind ~= "emote" or _G[prefix:gsub("_CMD$", "_TOKEN")] then
			for _, word in ipairs(ActiveWords(prefix)) do
				words[#words + 1] = word
			end
		end
	end
	activeWords[command] = words
	active = #words > 0 or active
end

if not active then
	return
end

-- ChatFrameEditBoxBaseMixin:ParseText checks secure commands, chat types, slash commands and then emotes.
local precedence = { secure = 0, chat = 1, command = 2, emote = 3 }
local order = {}
for _, command in ipairs(ns.Commands) do
	order[#order + 1] = command
end
table.sort(order, function(left, right)
	if precedence[left.kind] ~= precedence[right.kind] then
		return precedence[left.kind] < precedence[right.kind]
	end
	if left.name ~= right.name then
		return left.name < right.name
	end
	return left.kind < right.kind
end)

---@type table<string, MacroAssistCommand>
local aliasesByWord = {}
for _, command in ipairs(order) do
	local aliases = {}
	for _, alias in ipairs(Ordered(command, activeWords[command])) do
		if not aliasesByWord[alias] then
			aliases[#aliases + 1] = alias
			aliasesByWord[alias] = command
		end
	end
	command.aliases = aliases
end
ns.CommandAliases = aliasesByWord
