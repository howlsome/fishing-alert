-- Fishing Alert: find fishing lures in your bags by reading item tooltips,
-- so it works with Forever's own item IDs without a hard-coded list.
-- Only items applied to the fishing pole count; buff food that raises
-- Fishing skill is ignored.
local ADDON, ns = ...
ns.Lures = {}

local cache = {} -- itemID -> bonus number, or false if not a lure

local function lureBonus(bag, slot, itemID)
	if cache[itemID] ~= nil then return cache[itemID] end
	local data = C_TooltipInfo and C_TooltipInfo.GetBagItem(bag, slot)
	if not data or not data.lines then return false end
	-- A real lure's tooltip reads "Use: When applied to your fishing pole,
	-- increases Fishing by N for 10 min." Buff food also mentions Fishing
	-- ("...become well fed and increase your Fishing skill by 10..."), so only
	-- count a Use line that applies to the fishing pole, and never anything
	-- you eat or drink.
	local bonus = false
	for _, line in ipairs(data.lines) do
		local text = line.leftText
		if type(text) == "string" then
			local lower = text:lower()
			if lower:find("well fed", 1, true) or lower:find("eating", 1, true)
				or lower:find("drinking", 1, true) then
				bonus = false
				break
			end
			if not bonus and lower:find("^use:") and lower:find("fishing pole", 1, true) then
				local n = lower:match("fishing by (%d+)") or lower:match("by (%d+)") or lower:match("%+(%d+)")
				if n then bonus = tonumber(n) end
			end
		end
	end
	cache[itemID] = bonus
	return bonus
end

-- Returns lures sorted best first: { itemID, name, icon, count, bonus }
function ns.Lures.Scan()
	local found, byID = {}, {}
	for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or 4) do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.itemID then
				local bonus = lureBonus(bag, slot, info.itemID)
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
