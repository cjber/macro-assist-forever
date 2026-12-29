-- Use the simulator's actual TOC selection. Loading the parser and data needs no client.
local loader = dofile("tools/forever_sim/loader.lua")
local file = assert(io.open("MacroAssistForever.toc", "r"))
local source = file:read("*a")
file:close()

local function loadData(flavor)
	local toc = loader.parseToc(source, flavor)
	assert(toc.metadata.Interface == "16001, 120107")
	local ns = {}
	for _, path in ipairs(toc.files) do
		if path == "Locales/enUS.lua" or path:match("^Data/") or path == "Core/Retail.lua" then
			assert(loadfile(path))("MacroAssistForever", ns)
		end
	end
	for _, name in ipairs({ "Lexer", "Parser", "Length", "Check", "Complete", "Secret", "Now", "Icons", "Explain" }) do
		assert(loadfile("Core/" .. name .. ".lua"))("MacroAssistForever", ns)
	end
	return ns
end

local retail, forever = loadData("retail"), loadData("forever")
assert(retail.isRetail and not forever.isRetail)
assert(retail.CommandAliases.makgora == nil and forever.CommandAliases.makgora)
for _, alias in ipairs({ "cast", "spell", "castsequence", "castrandom", "userandom", "equipset", "click" }) do
	local command = assert(retail.CommandAliases[alias], alias)
	assert(command.kind == "secure" and command.conditions, alias)
end
-- Blizzard's handler decides whether a command reads conditions, not how the command is registered.
for _, ns in ipairs({ retail, forever }) do
	assert(#ns.Check("/dismount [mounted]") == 0)
	assert(ns.Check("/gquit [mod:shift]")[1].code == "conditions-ignored")
end
assert(#retail.Check("/specindex [mod:shift] 1; 2") == 0 and #retail.Check("/lon Raid") == 0)
assert(retail.IconListSize == nil and forever.IconListSize > 0)
assert(retail.Icons.FileName(8026700) == "inv121_ability_warrior_javelineer")
assert(forever.Icons.FileName(8026700) == nil)
assert(retail.MacroLimit == 255 and retail.Length(("界"):rep(255)) == 255)
assert(retail.UnitSet.cursor and not retail.UnitSet.cursortarget)
assert(retail.UnitSet.boss1 and retail.UnitSet.softenemy and retail.UnitSet.vehicle and not forever.UnitSet.boss1)
assert(#retail.Check("/cast [@cursor] Freezing Trap") == 0)
assert(#retail.ExplainCases("/cast [mod:shift,@cursor] Freezing Trap; Arcane Shot") == 2)
assert(forever.ConditionAliases.talent and not retail.ConditionAliases.talent)
assert(retail.Check("/cast [talent:1/2] Pummel")[1].code == "unknown-condition")
for _, value in ipairs({
	"spec:1/2",
	"nospec:1",
	"known:6552",
	"noknown:Pummel",
	"advflyable",
	"flyable",
	"flying",
	"vehicleui",
	"canexitvehicle",
	"unithasvehicleui",
	"pvpcombat",
	"petbattle",
	"house:inside",
	"house:plot",
	"house:editor",
	"house:neighborhood",
	"extrabar",
	"overridebar",
	"shapeshift",
}) do
	assert(#retail.Check("/cast [" .. value .. "] Pummel") == 0, value)
end
assert(forever.Check("/cast [spec:1] Pummel")[1].code == "never-on-forever")

-- SpellName, SkillLineAbility and TraitDefinition from Retail 12.1.7.71586.
local spells = {
	[6552] = "Pummel",
	[19750] = "Flash of Light",
	[136] = "Mend Pet",
	[982] = "Revive Pet",
	[147362] = "Counter Shot",
	[1766] = "Kick",
	[6770] = "Sap",
	[2094] = "Blind",
	[2061] = "Flash Heal",
	[17] = "Power Word: Shield",
	[47528] = "Mind Freeze",
	[8004] = "Healing Surge",
	[118] = "Polymorph",
	[2139] = "Counterspell",
	[5782] = "Fear",
	[116670] = "Vivify",
	[8936] = "Regrowth",
	[183752] = "Disrupt",
	[361469] = "Living Flame",
	[96231] = "Rebuke",
	[57994] = "Wind Shear",
	[116705] = "Spear Hand Strike",
	[106839] = "Skull Bash",
	[351338] = "Quell",
	[187707] = "Muzzle",
}
local class
_G.UnitClass = function()
	return class, class
end
_G.C_Spell = {
	GetSpellInfo = function(id)
		return { name = assert(spells[id]) }
	end,
}
local slots = {
	{ name = "Pummel", spellID = 6552, subName = "2", itemType = 1 },
	{ name = "Passive", isPassive = true, itemType = 1 },
	{ name = "Other specialization", isOffSpec = true, itemType = 1 },
}
_G.Enum = { SpellBookItemType = { Spell = 1 }, SpellBookSpellBank = { Player = 0 } }
_G.C_SpellBook = {
	GetNumSpellBookSkillLines = function()
		return 1
	end,
	GetSpellBookSkillLineInfo = function()
		return { itemIndexOffset = 0, numSpellBookItems = #slots }
	end,
	GetSpellBookItemInfo = function(index)
		return slots[index]
	end,
	IsSpellKnown = function(id)
		return id == 6552
	end,
}
assert(loadfile("UI/Context.lua"))("MacroAssistForever", retail)
local ctx = retail.Context.ctx
local function completions(text)
	return retail.Complete(text, #text + 1, ctx).items
end
assert(#ctx.spells == 2 and ctx.spells[1].ranks == nil)
for _, macro in ipairs({
	"/cast [spec:1] Pummel; [spec:2] Other specialization",
	"/cast [known:Untaken talent] Untaken talent; Pummel",
}) do
	assert(#retail.Check(macro, ctx) == 0, macro)
end
assert(retail.Check("/cast Untaken talent", ctx)[1].code == "unknown-spell")
assert(completions("/cast [known:Pum")[1].insert == "Pummel")
assert(completions("/cast [noknown:Pum")[1].insert == "Pummel")
local classes, count = 0, 0
for _, token in ipairs(retail.Icons.ClassOrder) do
	class = token:upper()
	retail.Context.Rebuild()
	local expected = class == "DRUID" and 4 or 3
	assert(#completions("/cast [spec:") == expected, class)
	assert(#completions("/cast [nospec:1/") == expected, class)
	local found = false
	for _, state in ipairs(retail.Context.RecipeStates()) do
		local recipe = state.recipe
		assert(retail.L[recipe.title] and state.body and retail.Length(state.body) <= retail.MacroLimit)
		if recipe.class then
			assert(recipe.class == class)
			local name = assert(spells[recipe.spells[1]])
			assert(#retail.Check(state.body, { spells = { name } }) == 0, state.body)
			assert(state.available == (class == "WARRIOR"))
			found = true
			count = count + 1
		end
	end
	assert(found, class)
	classes = classes + 1
end
assert(classes == 13 and count == 25)
local hidden = {}
_G.canaccessvalue = function(value)
	return value ~= hidden
end
_G.SecureCmdOptionParse = function()
	return hidden
end
assert(retail.Readable(hidden) == nil)
assert(ctx.evaluate("combat") == nil, "a secret result must not display a false live value")
_G.SLASH_CAST1 = "/lancer"
_G.SLASH_CAST2 = "/cast"
assert(loadfile("Core/ClientCommands.lua"))("MacroAssistForever", retail)
assert(retail.CommandAliases.lancer == retail.CommandAliases.cast and retail.CommandAliases.cast.kind == "secure")
assert(retail.CommandAliases.spell == nil)
print(
	("retail_spec: %d classes, %d spell recipes, commands, conditions, icons and secrets passed"):format(classes, count)
)
