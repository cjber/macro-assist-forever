-- The macro list's own order and hidden set (Core/MacroOrder.lua): keys for repeated names, the drawn order, moves,
-- hiding, reset, and the record following a rename, delete or create.
local checks = 0
local function equal(actual, expected, label)
	checks = checks + 1
	assert(actual == expected, ("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)))
end

local ns = {}
assert(loadfile("Core/MacroOrder.lua"))("MacroAssistForever", ns)
local MacroOrder = assert(ns.MacroOrder, "MacroOrder is not published")

local function Macros(...)
	local macros = {}
	for index, name in ipairs({ ... }) do
		macros[index] = { name = name }
	end
	return macros
end

-- The names the list draws, joined, with a hidden macro marked by a trailing star.
local function Names(macros, record, showHidden)
	local out = {}
	for index, entry in ipairs(MacroOrder.Display(macros, record, showHidden)) do
		out[index] = entry.macro.name .. (entry.hidden and "*" or "")
	end
	return table.concat(out, ",")
end

-- Keys: the second and later macro with a name are counted, so each key is one macro.
local keys = MacroOrder.Keys(Macros("A", "B", "A", "A"))
equal(keys[1], "A", "the first macro with a name is keyed by the name alone")
equal(keys[3], "A\n2", "the second macro with a name is counted")
equal(keys[4], "A\n3", "the third macro with a name is counted")

-- Display: ordered keys first, then the rest in the client's order; unknown keys are ignored.
local macros = Macros("A", "B", "C", "D")
local record = { order = { "C", "Gone", "A" }, hidden = {} }
equal(Names(macros, record), "C,A,B,D", "the saved order draws first and the rest follow in the client's order")
equal(Names(macros, { order = "broken", hidden = 3 }), "A,B,C,D", "a malformed record reads as empty")
equal(Names(macros, nil), "A,B,C,D", "a missing record reads as empty")
equal(Names(Macros("A", "B", "C", "D", "E"), record), "C,A,B,D,E", "a new macro draws at the end")

-- Hiding leaves the macro out unless hidden macros are shown, and then it is marked.
MacroOrder.SetHidden(record, "B", true)
equal(Names(macros, record), "C,A,D", "a hidden macro is left out")
equal(Names(macros, record, true), "C,A,B*,D", "showing hidden macros lists it, marked")

-- Moves work on the list the player sees and keep a hidden macro's place among the others.
equal(MacroOrder.Move(record, macros, "D", "up"), true, "a move up past a hidden macro is made")
equal(Names(macros, record), "C,D,A", "a move up skips the hidden macro")
equal(Names(macros, record, true), "C,D,A,B*", "the hidden macro kept its place after the one it followed")
equal(MacroOrder.Move(record, macros, "C", "up"), false, "the first macro cannot move up")
equal(MacroOrder.Move(record, macros, "A", "down"), false, "the last shown macro cannot move down")
equal(MacroOrder.Move(record, macros, "A", "top"), true, "a move to the top is made")
equal(Names(macros, record), "A,C,D", "the macro is first")
equal(MacroOrder.Move(record, macros, "A", "bottom"), true, "a move to the bottom is made")
equal(Names(macros, record, true), "C,D,A,B*", "the macro is last shown, and the hidden one keeps its place")
equal(MacroOrder.Move(record, macros, "B", "up"), false, "a hidden macro the list leaves out cannot move")
equal(MacroOrder.Move(record, macros, "B", "up", true), true, "a hidden macro moves when hidden macros are shown")
equal(Names(macros, record, true), "C,D,B*,A", "the shown hidden macro moved")
local canUp, canDown = MacroOrder.CanMove(macros, record, "C")
equal(canUp, false, "the first macro cannot move up")
equal(canDown, true, "the first macro can move down")
canUp, canDown = MacroOrder.CanMove(macros, record, "Gone")
equal(canUp or canDown, false, "a key with no macro cannot move")

-- Unhiding shows it again in its place, and Reset drops the order but keeps hidden macros hidden.
MacroOrder.SetHidden(record, "B", false)
equal(Names(macros, record), "C,D,B,A", "an unhidden macro is back where it was")
MacroOrder.SetHidden(record, "D", true)
MacroOrder.Reset(record)
equal(Names(macros, record), "A,B,C", "Reset puts the client's order back and the hidden macro stays hidden")

-- Repeated names: each copy moves and hides on its own.
local twins = Macros("A", "A", "B")
local twinRecord = { order = {}, hidden = {} }
MacroOrder.Move(twinRecord, twins, "A\n2", "top")
MacroOrder.SetHidden(twinRecord, "A", true)
local shown = MacroOrder.Display(twins, twinRecord)
equal(#shown, 2, "hiding one copy of a name leaves the other shown")
equal(shown[1].macro, twins[2], "the second copy moved to the top on its own")

-- Follow: a rename keeps the macro's place and hidden state, and its neighbours keep theirs.
local before = Macros("A", "B", "C")
local follow = { order = { "C", "A", "B" }, hidden = { A = true } }
-- The client keeps names sorted, so renaming A to Z moves it to the end of the store.
MacroOrder.Follow(follow, before, Macros("B", "C", "Z"), 1, 3)
equal(Names(Macros("B", "C", "Z"), follow, true), "C,Z*,B", "a rename keeps the macro's place and hidden state")

-- A delete drops the key; a create starts unordered and shown, even under a name an old record hid.
MacroOrder.Follow(follow, Macros("B", "C", "Z"), Macros("B", "C"), 3, nil)
equal(follow.hidden.Z, nil, "a deleted macro's hidden state is dropped")
equal(Names(Macros("B", "C"), follow), "C,B", "a delete leaves the others in place")
follow.hidden.Z = true
MacroOrder.Follow(follow, Macros("B", "C"), Macros("B", "C", "Z"), nil, 3)
equal(Names(Macros("B", "C", "Z"), follow), "C,B,Z", "a created macro is shown at the end")

-- A rename between repeated names: the other copy keeps its own state under its new count.
local dupes = { order = { "A\n2", "A" }, hidden = { ["A\n2"] = true } }
-- The first "A" becomes "B"; the second "A" is now the only one, keyed "A".
MacroOrder.Follow(dupes, Macros("A", "A"), Macros("A", "B"), 1, 2)
equal(dupes.order[1], "A", "the other copy's place follows it to its new key")
equal(dupes.hidden.A, true, "the other copy's hidden state follows it to its new key")
equal(dupes.order[2], "B", "the renamed copy keeps its place")

-- A delete in the middle shifts the later repeated names' counts, and their state follows.
local middle = { order = { "A\n3", "A\n2" }, hidden = { ["A\n3"] = true } }
MacroOrder.Follow(middle, Macros("A", "A", "A"), Macros("A", "A"), 1, nil)
equal(table.concat(middle.order, ","), "A\n2,A", "a delete moves the later copies' order to their new counts")
equal(middle.hidden["A\n2"], true, "a delete moves the later copies' hidden state to their new counts")

-- A rename to an earlier place keeps the macro's place and state.
local earlier = { order = { "C", "Z" }, hidden = { Z = true } }
MacroOrder.Follow(earlier, Macros("C", "Z"), Macros("A", "C"), 2, 1)
equal(Names(Macros("A", "C"), earlier, true), "C,A*", "a rename to an earlier place keeps its place and state")

-- Prune drops keys no live macro has, so a later macro of that name starts shown and unordered.
local stale = { order = { "Gone", "B" }, hidden = { Gone = true, B = true } }
MacroOrder.Prune(stale, Macros("A", "B"))
equal(table.concat(stale.order, ","), "B", "prune keeps the live keys' order")
equal(stale.hidden.Gone, nil, "prune drops a deleted macro's hidden state")
equal(stale.hidden.B, true, "prune keeps a live macro's hidden state")

-- Record: General is shared, each character keeps its own, and a missing key saves nothing.
local db = { order = "broken" }
local general = MacroOrder.Record(db, 1, "Hunter-1")
equal(MacroOrder.Record(db, 1, "Mage-2"), general, "every character shares the General record")
local hunter = MacroOrder.Record(db, 2, "Hunter-1")
equal(db.order.characters["Hunter-1"], hunter, "a character's record is saved under its key")
equal(MacroOrder.Record(db, 2, "Mage-2") == hunter, false, "each character has its own record")
equal(MacroOrder.Record(db, 2, nil) == hunter, false, "a character with no key gets a record of its own")
equal(db.order.characters[""], nil, "a record with no key is not saved")

print(("macro_order: %d checks"):format(checks))
