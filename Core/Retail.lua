local _, ns = ...

if ns.broken then
	return
end

-- The standard TOC filter selects Retail. ForeverCore v1.18.13 has no flavor field.
ns.isRetail = true

-- Blizzard_FrameXMLBase/IconDataProvider.lua fills the two lists in this order. The Retail
-- listfile identifies each icon but does not say which icons the client offers for macros.
function ns.AppendRetailIcons(files)
	GetMacroIcons(files)
	GetMacroItemIcons(files)
end
