-- The live yes/no a completion row shows comes from the client's own option parser, asked about the condition alone.
local checks = 0
local function equal(actual, expected, label)
	checks = checks + 1
	assert(actual == expected, ("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)))
end

local asked = {}
_G.SecureCmdOptionParse = function(text)
	asked[#asked + 1] = text
	return text == "[combat] 1" and "1" or nil
end
_G.UnitClass = function()
	return "Hunter", "HUNTER"
end

local ns = {}
local function load(path)
	local chunk = assert(loadfile(path))
	chunk("MacroAssistForever", ns)
end
ns.Recipes = { List = {} }
ns.Readable = function(value)
	return value
end
load("Locales/enUS.lua")
load("Data/Conditions.lua")
load("Core/Now.lua")
load("UI/Context.lua")

local evaluate = ns.Context.ctx.evaluate
local byName = {}
for _, condition in ipairs(ns.Conditions) do
	byName[condition.name] = condition
end

-- Completion wraps each Conditions entry; the entry's `param` is its rule ("none", "required"), not a value.
equal(evaluate({ name = "combat", no = false, condition = byName.combat }), "yes", "combat has a live value")
equal(asked[#asked], "[combat] 1", "combat is asked about with no parameter")
equal(evaluate({ name = "cursor", no = false, condition = byName.cursor }), "no", "cursor has a live value")
equal(asked[#asked], "[cursor] 1", "cursor is asked about with no parameter")
equal(evaluate({ name = "combat", no = true, condition = byName.combat }), "no", "nocombat reads the negation")
local before = #asked
equal(
	evaluate({ name = "actionbar", no = false, condition = byName.actionbar }),
	nil,
	"a condition that needs a value has none without one"
)
equal(#asked, before, "the parser is never asked about a condition missing its value")

print(("context: %d checks"):format(checks))
