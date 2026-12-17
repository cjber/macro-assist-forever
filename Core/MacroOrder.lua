local _, ns = ...

if ns.broken then
	return
end

-- The macro list's own order and hidden set. The client keeps each tab's macros in its own order and no macro API moves
-- one without rewriting it, so the player's order lives in our saved variables and only changes how the list draws.
-- Pure Lua: every function takes the tab's macros as a list in the client's order ({ name = ... } at least) and a
-- record { order = { key, ... }, hidden = { [key] = true } }.
--
-- A macro's key is its name. Names can repeat, so the Nth macro with a name, counted in the client's order, has the
-- key `name .. "\n" .. N` from the second on; a macro name is one line, so no real name holds a line break. A key
-- the record holds and no live macro has is ignored, and a macro the order does not name draws after the ordered
-- ones, in the client's order.

local MacroOrder = {}
ns.MacroOrder = MacroOrder

---@class MacroAssistOrderRecord
---@field order string[]
---@field hidden table<string, boolean>

---@class MacroAssistOrderEntry
---@field macro table the caller's macro, unchanged
---@field key string
---@field hidden boolean

-- A record from saved variables, made whole: a missing or malformed part reads as empty, as WFA-14 asks.
---@param record any
---@return MacroAssistOrderRecord
local function Whole(record)
	if type(record) ~= "table" then
		record = {}
	end
	if type(record.order) ~= "table" then
		record.order = {}
	end
	if type(record.hidden) ~= "table" then
		record.hidden = {}
	end
	return record
end

-- The record for one tab: the General tab shares one, and each character has its own under its CharacterKey. A
-- character tab with no key yet (the client has not named the character) gets a record that is not saved.
---@param db table
---@param tab integer 1 for General, 2 for the character's own
---@param characterKey string?
---@return MacroAssistOrderRecord
function MacroOrder.Record(db, tab, characterKey)
	if type(db.order) ~= "table" then
		db.order = {}
	end
	local store = db.order
	if tab == 1 then
		store.general = Whole(store.general)
		return store.general
	end
	if type(characterKey) ~= "string" or characterKey == "" then
		return Whole(nil)
	end
	if type(store.characters) ~= "table" then
		store.characters = {}
	end
	store.characters[characterKey] = Whole(store.characters[characterKey])
	return store.characters[characterKey]
end

-- Every macro's key, in the macros' own order.
---@param macros table[]
---@return string[]
function MacroOrder.Keys(macros)
	local seen, keys = {}, {}
	for index, macro in ipairs(macros) do
		local name = type(macro.name) == "string" and macro.name or ""
		local count = (seen[name] or 0) + 1
		seen[name] = count
		keys[index] = count == 1 and name or (name .. "\n" .. count)
	end
	return keys
end

-- The list as the player ordered it: ordered macros first, the rest after them in the client's order. Hidden macros
-- are left out unless `showHidden`, and each entry says whether it is hidden.
---@param macros table[]
---@param record any
---@param showHidden boolean?
---@return MacroAssistOrderEntry[]
function MacroOrder.Display(macros, record, showHidden)
	record = Whole(record)
	local keys = MacroOrder.Keys(macros)
	local byKey = {}
	for index, key in ipairs(keys) do
		byKey[key] = index
	end
	local placed, ordered = {}, {}
	for _, key in ipairs(record.order) do
		local index = type(key) == "string" and byKey[key]
		if index and not placed[index] then
			placed[index] = true
			ordered[#ordered + 1] = index
		end
	end
	for index = 1, #macros do
		if not placed[index] then
			ordered[#ordered + 1] = index
		end
	end
	local out = {}
	for _, index in ipairs(ordered) do
		local key = keys[index]
		local hidden = record.hidden[key] == true
		if showHidden or not hidden then
			out[#out + 1] = { macro = macros[index], key = key, hidden = hidden }
		end
	end
	return out
end

-- The full order (hidden macros too) written back as the record's order, which also drops keys no live macro has.
---@param record MacroAssistOrderRecord
---@param entries MacroAssistOrderEntry[]
local function WriteOrder(record, entries)
	local order = {}
	for index, entry in ipairs(entries) do
		order[index] = entry.key
	end
	record.order = order
end

---@param entries MacroAssistOrderEntry[]
---@param key string
---@return integer?
local function Find(entries, key)
	for index, entry in ipairs(entries) do
		if entry.key == key then
			return index
		end
	end
end

-- Which moves the macro can make in the list the player sees: up and down need a neighbour on that side.
---@param macros table[]
---@param record any
---@param key string
---@param showHidden boolean?
---@return boolean canMoveUp
---@return boolean canMoveDown
function MacroOrder.CanMove(macros, record, key, showHidden)
	local shown = MacroOrder.Display(macros, record, showHidden)
	local position = Find(shown, key)
	if not position then
		return false, false
	end
	return position > 1, position < #shown
end

-- Moves one macro "up", "down", "top" or "bottom" in the list the player sees. A hidden macro the list leaves out keeps
-- its place among the others, so showing it again puts it back where it was.
---@param record MacroAssistOrderRecord
---@param macros table[]
---@param key string
---@param where "up"|"down"|"top"|"bottom"
---@param showHidden boolean?
---@return boolean moved
function MacroOrder.Move(record, macros, key, where, showHidden)
	record = Whole(record)
	local full = MacroOrder.Display(macros, record, true)
	local shown = MacroOrder.Display(macros, record, showHidden)
	local position = Find(shown, key)
	if not position then
		return false
	end
	local anchor, after
	if where == "up" and position > 1 then
		anchor, after = shown[position - 1].key, false
	elseif where == "down" and position < #shown then
		anchor, after = shown[position + 1].key, true
	elseif where == "top" and position > 1 then
		anchor, after = shown[1].key, false
	elseif where == "bottom" and position < #shown then
		anchor, after = shown[#shown].key, true
	else
		return false
	end
	local moving = table.remove(full, Find(full, key))
	local target = Find(full, anchor)
	table.insert(full, after and target + 1 or target, moving)
	WriteOrder(record, full)
	return true
end

---@param record MacroAssistOrderRecord
---@param key string
---@param hidden boolean
function MacroOrder.SetHidden(record, key, hidden)
	record = Whole(record)
	record.hidden[key] = hidden and true or nil
end

-- Puts the tab back in the client's order. Hidden macros stay hidden.
---@param record MacroAssistOrderRecord
function MacroOrder.Reset(record)
	Whole(record).order = {}
end

-- Drops the keys no live macro has, so a macro deleted or renamed outside our window leaves nothing for a later macro
-- of that name to inherit. Writes through our window keep the record current with Follow instead: the client reports
-- a write while it runs, before Follow has mapped the old keys, so this runs only when the window opens.
---@param record MacroAssistOrderRecord
---@param macros table[]
function MacroOrder.Prune(record, macros)
	record = Whole(record)
	local live = {}
	for _, key in ipairs(MacroOrder.Keys(macros)) do
		live[key] = true
	end
	local order = {}
	for _, key in ipairs(record.order) do
		if live[key] then
			order[#order + 1] = key
		end
	end
	record.order = order
	for key in pairs(record.hidden) do
		if not live[key] then
			record.hidden[key] = nil
		end
	end
end

-- Carries the record across one write that changed the tab's macro list: a rename (`removed` and `added`), a delete
-- (`removed` only) or a create (`added` only), each a position in the client's order. A rename keeps the macro's
-- place and hidden state under its new key. The client keeps the other macros in the same order relative to each
-- other, so they are matched in turn and a repeated name's count follows its neighbours. A created macro starts
-- unordered and shown, whatever an old record held for its key, and keys no live macro has are dropped.
---@param record MacroAssistOrderRecord
---@param before table[] the tab's macros before the write
---@param after table[] the tab's macros after it
---@param removed integer?
---@param added integer?
function MacroOrder.Follow(record, before, after, removed, added)
	record = Whole(record)
	local oldKeys, newKeys = MacroOrder.Keys(before), MacroOrder.Keys(after)
	local rename = {}
	if removed and added and oldKeys[removed] and newKeys[added] then
		rename[oldKeys[removed]] = newKeys[added]
	end
	local next = 1
	for index = 1, #before do
		if index ~= removed then
			if next == added then
				next = next + 1
			end
			if newKeys[next] then
				rename[oldKeys[index]] = newKeys[next]
			end
			next = next + 1
		end
	end
	local order = {}
	for _, key in ipairs(record.order) do
		if rename[key] then
			order[#order + 1] = rename[key]
		end
	end
	local hidden = {}
	for key in pairs(record.hidden) do
		if rename[key] then
			hidden[rename[key]] = true
		end
	end
	record.order = order
	record.hidden = hidden
end
