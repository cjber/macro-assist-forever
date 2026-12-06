-- The shared command producer adds the active client's locale aliases to the generated table, keeps each command's
-- kind and conditions, and leaves the generated aliases alone when no client registration is present.
local checks = 0
local function equal(actual, expected, label)
	checks = checks + 1
	assert(actual == expected, ("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)))
end
local function yes(value, label)
	equal(not not value, true, label)
end

local function find(list, field, value)
	for _, item in ipairs(list) do
		if item[field] == value then
			return item
		end
	end
end

-- A fresh addon namespace per scenario, so the generated table is the baseline every time and the client globals a
-- scenario sets are the only ones the producer sees.
local function scene(globals, run)
	local saved = {}
	for name, value in pairs(globals) do
		saved[name] = _G[name]
		_G[name] = value
	end
	local ns = {}
	local function load(path)
		local chunk = assert(loadfile(path))
		chunk("MacroAssistForever", ns)
	end
	load("Locales/enUS.lua")
	load("Data/Commands.lua")
	load("Data/Conditions.lua")
	load("Core/ClientCommands.lua")
	load("Core/Lexer.lua")
	load("Core/Parser.lua")
	load("Core/Length.lua")
	load("Core/Check.lua")
	load("Core/Complete.lua")
	load("Core/Shorten.lua")
	load("Core/Icons.lua")
	load("Core/Explain.lua")
	run(ns)
	for name in pairs(globals) do
		_G[name] = saved[name]
	end
end

local function diagnostic(ns, text, code)
	return find(ns.Check(text, {}), "code", code)
end

-- No client globals: the generated English table is the offline fallback.
scene({}, function(ns)
	equal(ns.CommandAliases.say.aliases[1], "say", "offline keeps the generated canonical alias")
	yes(diagnostic(ns, "/say Hola", "unknown-command") == nil, "offline knows /say")
	yes(diagnostic(ns, "/decir Hola", "unknown-command") ~= nil, "offline does not invent a locale alias")
end)

-- The pinned esES registration: SAY1=/d, SAY2=/say, SAY3=/s, SAY4=/decir and EMOTE1_CMD1=/vale. The checker,
-- completion and shortening read the same active aliases, and /say keeps its chat semantics.
scene({
	SLASH_SAY1 = "/d",
	SLASH_SAY2 = "/say",
	SLASH_SAY3 = "/s",
	SLASH_SAY4 = "/decir",
	EMOTE1_CMD1 = "/vale",
	EMOTE1_TOKEN = "AGREE",
	EMOTE64_CMD1 = "/gemir",
	SLASH_CAST1 = "/lanzar",
	SLASH_CAST2 = "/hechizo",
	SLASH_CAST3 = "/cast",
	SLASH_CAST4 = "/spell",
	SLASH_PET_ATTACK1 = "/petattack",
	SLASH_PET_ATTACK2 = "/mascataque",
}, function(ns)
	local say = ns.CommandAliases.say
	equal(say.kind, "chat", "the resolved command keeps its kind")
	equal(say.conditions, false, "the resolved command keeps its conditions flag")
	equal(say.aliases[1], "say", "the canonical alias stays first when the client registers it")
	yes(diagnostic(ns, "/decir Hola", "unknown-command") == nil, "Spanish /decir is a known command")
	yes(diagnostic(ns, "/decir [harm] Hola", "conditions-ignored") ~= nil, "/decir keeps /say's chat semantics")
	local completion = ns.Complete("/dec", 5, {})
	yes(find(completion.items, "insert", "/decir") ~= nil, "completion offers the Spanish alias")
	yes(find(ns.Complete("/sa", 4, {}).items, "insert", "/say") ~= nil, "completion keeps the other active alias")
	equal(ns.Shorten("/decir Hola").text, "/s Hola", "shortening uses the shortest active alias")
	yes(diagnostic(ns, "/vale", "unknown-command") == nil, "the Spanish emote alias is known")
	yes(diagnostic(ns, "/gemir", "unknown-command") ~= nil, "an emote alias without a registered token is unknown")
	yes(find(ns.Complete("/val", 5, {}).items, "insert", "/vale") ~= nil, "completion offers the Spanish emote")
	equal(find(ns.Complete("/ag", 4, {}).items, "insert", "/agree"), nil, "the English emote is not offered")
	equal(ns.Shorten("/agree").text, "/agree", "shortening does not insert an inactive English emote")
	local action = "/lanzar [@player] Fireball"
	local icons = ns.Icons.Actions(action, function(name)
		return { icon = name }
	end)
	equal(icons[1] and icons[1].icon, "Fireball", "a localized cast supplies its action icon")
	local cases = ns.ExplainCases(action)
	equal(cases[1] and cases[1].text, ns.ExplainCases("/cast [@player] Fireball")[1].text, "localized cast explanation")
	equal(ns.Explain("/mascataque"), ns.Explain("/petattack"), "localized pet attack summary")
end)

-- The English client registers /say and /agree. No Spanish word reaches the checker, completion or shortening.
scene({
	SLASH_SAY1 = "/s",
	SLASH_SAY2 = "/say",
	SLASH_SAY3 = "/s",
	SLASH_SAY4 = "/say",
	EMOTE1_CMD1 = "/agree",
	EMOTE1_TOKEN = "AGREE",
}, function(ns)
	yes(diagnostic(ns, "/say Hola", "unknown-command") == nil, "English /say stays known")
	yes(diagnostic(ns, "/agree", "unknown-command") == nil, "English /agree stays known")
	equal(find(ns.Complete("/dec", 5, {}).items, "insert", "/decir"), nil, "English completion has no Spanish alias")
	equal(ns.Shorten("/say Hola").text, "/s Hola", "English shortening keeps the active alias")
end)

-- Synthetic registration with a hole: the client reads SAY1=/decir and stops before SAY3.
-- This is a synthetic case, not a shipped locale; it proves the producer never falls back to a generated word.
scene({
	SLASH_SAY1 = "/decir",
	SLASH_SAY3 = "/say",
}, function(ns)
	yes(diagnostic(ns, "/say Hola", "unknown-command") ~= nil, "synthetic single alias does not leave /say known")
	equal(find(ns.Complete("/", 2, {}).items, "insert", "/say"), nil, "cross-locale /say is not offered")
	equal(find(ns.Complete("/", 2, {}).items, "insert", "/s"), nil, "cross-locale /s is not offered")
	equal(ns.Shorten("/decir Hola").text, "/decir Hola", "shortening keeps the only active alias")
end)

-- Pinned frFR alias with a multibyte character. Completing mid-word replaces the whole existing command.
scene({
	SLASH_EQUIP1 = "/equip",
	SLASH_EQUIP2 = "/eq",
	SLASH_EQUIP3 = "/équiper",
	SLASH_EQUIP4 = "/eq",
}, function(ns)
	local completion = ns.Complete("/équx Sword", 5, {})
	yes(find(completion.items, "insert", "/équiper") ~= nil, "completion accepts an accented command prefix")
	equal(completion.to, 6, "completion replaces the accented command through its end")
end)

print(("%d checks passed"):format(checks))
