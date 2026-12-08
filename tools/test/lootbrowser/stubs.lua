-- Loot Browser's client: Kill Value's (widgets that take any method, items, slash commands), plus
-- the tooltip calls the window makes and the game's modified click.

__include("killvalue/stubs.lua")

TooltipLog = {}
function GameTooltip:SetOwner(owner)
	self.owner = owner
end
function GameTooltip:SetItemByID(id)
	TooltipLog[#TooltipLog + 1] = "item:" .. tostring(id)
end
function GameTooltip:SetText(t)
	TooltipLog[#TooltipLog + 1] = "text:" .. tostring(t)
end
function GameTooltip:Show()
	self.shown = true
end
function GameTooltip:Hide()
	self.shown = false
end

ModifiedClicks = {}
function HandleModifiedItemClick(link)
	ModifiedClicks[#ModifiedClicks + 1] = link
	return true
end

C_Item.GetItemIconByID = function(id)
	return 134344
end
