-- Fishing Alert: find fishing lures in your bags.
-- WoW Forever has exactly six fishing lures, so only these item IDs count.
-- Anything else (buff food that raises Fishing skill, for example) is ignored.
local ADDON, ns = ...
ns.Lures = {}

-- itemID -> Fishing skill bonus
local LURES = {
	[6529] = 25,  -- Shiny Bauble
	[6530] = 50,  -- Nightcrawlers
	[6811] = 50,  -- Aquadynamic Fish Lens
	[6532] = 75,  -- Bright Baubles
	[7307] = 75,  -- Flesh Eating Worm
	[6533] = 100, -- Aquadynamic Fish Attractor
}

-- Returns lures sorted best first: { itemID, name, icon, count, bonus }
function ns.Lures.Scan()
	local found, byID = {}, {}
	for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or 4) do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.itemID then
				local bonus = LURES[info.itemID]
				if bonus then
					local entry = byID[info.itemID]
					if entry then
						entry.count = entry.count + (info.stackCount or 1)
					else
						local name = info.hyperlink and info.hyperlink:match("%[(.-)%]") or ("item " .. info.itemID)
						entry = { itemID = info.itemID, name = name, icon = info.iconFileID,
							count = info.stackCount or 1, bonus = bonus }
						byID[info.itemID] = entry
						found[#found + 1] = entry
					end
				end
			end
		end
	end
	table.sort(found, function(a, b)
		if a.bonus ~= b.bonus then return a.bonus > b.bonus end
		return a.count > b.count
	end)
	return found
end

-- true/false, plus seconds remaining when a lure is on
function ns.Lures.Active()
	local has, expirationMs = GetWeaponEnchantInfo()
	return has and true or false, expirationMs and expirationMs / 1000 or 0
end

function ns.Lures.Macro(itemID)
	return "/use item:" .. itemID .. "\n/use 16"
end
