local _, ns = ...

if ns.broken then
	return
end

---@type MacroAssistRecipe[]
ns.ClassRecipes = {
	{
		words = { "pet", "send pet", "pet attack" },
		title = "Send the pet",
		class = "HUNTER",
		body = "#showtooltip\n/petattack [@mouseover,harm,nodead][]",
		spells = {},
	},
	{
		words = { "pet", "heal pet", "pet heal" },
		title = "Heal the pet",
		class = "HUNTER",
		body = "#showtooltip\n/cast [@pet,nodead] %s",
		spells = { 136 },
	},
	{
		words = { "pet", "pet revive" },
		title = "Revive the pet",
		class = "HUNTER",
		body = "#showtooltip\n/cast [@pet,dead] %s",
		spells = { 982 },
	},
	{
		words = { "mark", "mark pet", "pet mark" },
		title = "Mark and send the pet",
		class = "HUNTER",
		body = "#showtooltip\n/cast [@mouseover,harm,nodead][] %s\n/petattack [@mouseover,harm,nodead][]",
		spells = { 1130 },
	},
	{
		words = { "trap", "trap mouseover" },
		title = "Trap your mouseover",
		class = "HUNTER",
		body = "#showtooltip\n/cast [@mouseover,harm,nodead][] %s",
		spells = { 1499 },
	},
	{
		words = { "heal", "heal mouseover" },
		title = "Heal your mouseover",
		class = "PRIEST",
		body = "#showtooltip\n/cast [@mouseover,help,nodead][] %s",
		spells = { 2061 },
	},
	{
		words = { "shield", "shield mouseover" },
		title = "Shield your mouseover",
		class = "PRIEST",
		body = "#showtooltip\n/cast [@mouseover,help,nodead][] %s",
		spells = { 17 },
	},
	{
		words = { "sheep", "polymorph mouseover" },
		title = "Polymorph your mouseover",
		class = "MAGE",
		body = "#showtooltip\n/cast [@mouseover,harm,nodead][] %s",
		spells = { 118 },
	},
	{
		words = { "interrupt", "kick" },
		title = "Interrupt your mouseover",
		class = "MAGE",
		body = "#showtooltip\n/cast [@mouseover,harm,nodead][] %s",
		spells = { 2139 },
	},
	{
		words = { "heal", "heal mouseover" },
		title = "Heal your mouseover",
		class = "DRUID",
		body = "#showtooltip\n/cast [@mouseover,help,nodead][] %s",
		spells = { 5185 },
	},
	{
		words = { "heal", "heal mouseover" },
		title = "Heal your mouseover",
		class = "SHAMAN",
		body = "#showtooltip\n/cast [@mouseover,help,nodead][] %s",
		spells = { 331 },
	},
	{
		words = { "heal", "heal mouseover" },
		title = "Heal your mouseover",
		class = "PALADIN",
		body = "#showtooltip\n/cast [@mouseover,help,nodead][] %s",
		spells = { 635 },
	},
	{
		words = { "fear mouseover" },
		title = "Fear your mouseover",
		class = "WARLOCK",
		body = "#showtooltip\n/cast [@mouseover,harm,nodead][] %s",
		spells = { 5782 },
	},
	{
		words = { "sap mouseover" },
		title = "Sap your mouseover",
		class = "ROGUE",
		body = "#showtooltip\n/cast [@mouseover,harm,nodead][] %s",
		spells = { 6770 },
	},
	{
		words = { "blind mouseover" },
		title = "Blind your mouseover",
		class = "ROGUE",
		body = "#showtooltip\n/cast [@mouseover,harm,nodead][] %s",
		spells = { 2094 },
	},
}
