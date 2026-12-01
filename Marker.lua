-- Fishing Alert: a big pulsing marker above the bobber, and a box around it.
-- The game gives the soft-interact target (the bobber) a nameplate when
-- SoftTargetNameplateInteract is on (set in Icon.lua). We pin our marker to
-- that nameplate so it follows the bobber on screen.
local ADDON, ns = ...
ns.Marker = {}

-- Everything we draw lives in one group, so it pulses as one.
local group = CreateFrame("Frame", "FishingAlertMarkerGroup", UIParent)
group:SetAllPoints(UIParent)
group:SetFrameStrata("HIGH")
group:Hide()

-- The fishing-hook icon on a dark backing, which keeps it readable on bright water.
local marker = CreateFrame("Frame", "FishingAlertMarker", group)
marker:SetSize(56, 56)
local icon = marker:CreateTexture(nil, "ARTWORK")
icon:SetAllPoints()
icon:SetTexture("Interface\\Cursor\\Fishing") -- the fishing hook mouse cursor
local backing = marker:CreateTexture(nil, "BACKGROUND")
backing:SetAllPoints()
backing:SetColorTexture(0, 0, 0, 0.55)

-- An empty, see-through box around the bobber itself, so you can watch it dip.
-- It sits a little below the bobber's nameplate (position set by the player).
local box = CreateFrame("Frame", "FishingAlertBox", group)
box:SetSize(56, 56)

-- Shown only when the box is off: points down from the icon at the bobber.
local arrow = marker:CreateTexture(nil, "OVERLAY")
arrow:SetPoint("TOP", marker, "BOTTOM", 0, -2)
arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
arrow:SetRotation(math.pi)

-- One border around whatever is showing: the icon, the box, or both stacked
-- into one tall box (icon on top, bobber window underneath). A thin dark
-- outline keeps it visible against bright water.
local ring = CreateFrame("Frame", nil, group)
local function newEdges(layer)
	local t = {}
	for i = 1, 4 do t[i] = ring:CreateTexture(nil, layer) end
	return t
end
-- Edges sit just outside the ring; `inset` lets them reach that far inside too.
local function layoutEdges(edges, thick, inset)
	local top, bottom, left, right = edges[1], edges[2], edges[3], edges[4]
	for _, t in ipairs(edges) do t:ClearAllPoints() end
	top:SetPoint("BOTTOMLEFT", ring, "TOPLEFT", -thick, -inset)
	top:SetPoint("BOTTOMRIGHT", ring, "TOPRIGHT", thick, -inset)
	top:SetHeight(thick + inset)
	bottom:SetPoint("TOPLEFT", ring, "BOTTOMLEFT", -thick, inset)
	bottom:SetPoint("TOPRIGHT", ring, "BOTTOMRIGHT", thick, inset)
	bottom:SetHeight(thick + inset)
	left:SetPoint("TOPRIGHT", ring, "TOPLEFT", inset, 0)
	left:SetPoint("BOTTOMRIGHT", ring, "BOTTOMLEFT", inset, 0)
	left:SetWidth(thick + inset)
	right:SetPoint("TOPLEFT", ring, "TOPRIGHT", -inset, 0)
	right:SetPoint("BOTTOMLEFT", ring, "BOTTOMRIGHT", -inset, 0)
	right:SetWidth(thick + inset)
end
local function colourEdges(edges, r, g, b, a)
	for _, t in ipairs(edges) do t:SetColorTexture(r, g, b, a or 1) end
end
local outline = newEdges("BORDER")
local border = newEdges("OVERLAY")

local pulse = group:CreateAnimationGroup()
local fade = pulse:CreateAnimation("Alpha")
fade:SetFromAlpha(1); fade:SetToAlpha(0.45); fade:SetDuration(0.6)
pulse:SetLooping("BOUNCE")

local attachedTo, previewing

local function hideAll()
	group:Hide(); pulse:Stop()
end

local function updatePulse()
	if group:IsShown() and ns.db.markerPulse ~= false then
		if not pulse:IsPlaying() then pulse:Play() end
	else
		pulse:Stop()
	end
end

-- Position everything. `plate` is the bobber's nameplate, or nil for the
-- settings preview in the middle of the screen. Returns false if the game
-- wouldn't let us pin to the nameplate.
local function layout(plate)
	local d = ns.db
	local showIcon, showBox = d.bobberMarker, d.bobberBox
	if not (showIcon or showBox) and not plate then showIcon = true end -- preview always shows something
	marker:ClearAllPoints(); box:ClearAllPoints(); ring:ClearAllPoints()
	local ok = true
	if showBox then
		if plate then
			ok = pcall(box.SetPoint, box, "CENTER", plate, "BOTTOM", 0, d.boxOffset or -10)
		else
			box:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
		end
		marker:SetPoint("BOTTOM", box, "TOP", 0, 0) -- stacked: one tall box
	elseif plate then
		ok = pcall(marker.SetPoint, marker, "BOTTOM", plate, "TOP", 0, 4)
	else
		marker:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
	end
	if showIcon and showBox then
		ring:SetPoint("TOPLEFT", marker, "TOPLEFT")
		ring:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT")
	elseif showIcon then
		ring:SetAllPoints(marker)
	else
		ring:SetAllPoints(box)
	end
	marker:SetShown(showIcon)
	box:SetShown(showBox)
	arrow:SetShown(showIcon and not showBox)
	return ok
end

-- Size, colour, position and pulse come from settings. The icon and the box
-- share one size, so stacked together they read as a single box.
function ns.Marker.Apply()
	if not ns.db then return end
	local size = ns.db.markerSize or 56
	marker:SetSize(size, size)
	box:SetSize(size, size)
	arrow:SetSize(size * 0.55, size * 0.55)
	local thick = math.max(2, math.floor(size * 0.06 + 0.5))
	layoutEdges(border, thick, 0)
	layoutEdges(outline, thick + 1, 1)
	local c = ns.db.colours.marker
	colourEdges(border, c.r, c.g, c.b)
	colourEdges(outline, 0, 0, 0, 0.9)
	arrow:SetVertexColor(c.r, c.g, c.b)
	if previewing then layout(nil)
	elseif attachedTo then layout(attachedTo) end
	updatePulse()
end

-- Show the marker and box in the middle of the screen for a few seconds (settings preview).
local previewToken = 0
function ns.Marker.Preview()
	previewing = true
	previewToken = previewToken + 1
	local token = previewToken
	ns.Marker.Apply()
	group:Show()
	updatePulse()
	C_Timer.After(3, function()
		if token ~= previewToken then return end -- a newer preview is running
		previewing = false
		attachedTo = nil
		if ns.state.fishing then ns.Marker.Refresh() else hideAll() end
	end)
end

local function dbg(msg)
	if ns.db and ns.db.debug then ns.say("Debug marker: " .. msg) end
end

local function safeBool(v)
	if issecretvalue and issecretvalue(v) then return nil end
	return v
end

-- Find the nameplate frame for the soft-interact target, if the game lets us.
local function findPlate()
	if not C_NamePlate then return nil, "no nameplate API" end
	local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "softinteract")
	if ok and plate then
		if plate.IsForbidden and plate:IsForbidden() then return nil, "nameplate is protected" end
		return plate, "found via softinteract"
	end
	local ok2, plates = pcall(C_NamePlate.GetNamePlates)
	if ok2 and type(plates) == "table" then
		for _, p in ipairs(plates) do
			local token = p.namePlateUnitToken or (p.UnitFrame and p.UnitFrame.unit)
			if token then
				local ok3, same = pcall(UnitIsUnit, token, "softinteract")
				if ok3 and safeBool(same) then
					if p.IsForbidden and p:IsForbidden() then return nil, "nameplate is protected" end
					return p, "found via " .. token
				end
			end
		end
	end
	return nil, "no nameplate for the bobber"
end

local lastReason

-- Hiding the "Fishing Bobber" name on the nameplate (we keep the plate itself,
-- because the marker is pinned to it).
local hidden = {} -- fontstrings we've hidden -> true

local function restoreName()
	for fs in pairs(hidden) do pcall(fs.SetAlpha, fs, 1) end
	wipe(hidden)
end

-- Every piece of text on the bobber's nameplate, including nested frames.
-- (The name can be hidden from addons in Forever, so we don't match on it;
-- this plate only ever shows the bobber's name.)
local function collectText(frame, out, depth)
	if depth > 5 or not frame then return end
	local okR, regions = pcall(function() return { frame:GetRegions() } end)
	if okR then
		for _, r in ipairs(regions) do
			if r.GetObjectType and r:GetObjectType() == "FontString" then out[#out + 1] = r end
		end
	end
	local okC, children = pcall(function() return { frame:GetChildren() } end)
	if okC then
		for _, c in ipairs(children) do
			if c ~= marker then collectText(c, out, depth + 1) end
		end
	end
end

local function nameStrings(plate)
	local found = {}
	collectText(plate, found, 0)
	return found
end

local reported
local function hideName(plate)
	if not (ns.db and ns.db.hideBobberName) then restoreName() return end
	local list = nameStrings(plate)
	for _, fs in ipairs(list) do
		if pcall(fs.SetAlpha, fs, 0) then hidden[fs] = true end -- re-apply every time
	end
	if not reported then dbg("hiding " .. #list .. " text item(s) on the bobber nameplate"); reported = true end
end

local function attach()
	if previewing then return true end
	if not (ns.db and ns.state.fishing) then
		hideAll(); attachedTo = nil; restoreName()
		return true
	end
	local plate, reason = findPlate()
	if reason ~= lastReason then dbg(reason); lastReason = reason end
	if not plate then hideAll(); attachedTo = nil; restoreName(); return false end
	if attachedTo and attachedTo ~= plate then restoreName() end -- plates get reused
	hideName(plate)
	if not (ns.db.bobberMarker or ns.db.bobberBox) then
		hideAll(); attachedTo = plate
		return true
	end
	if attachedTo ~= plate or not group:IsShown() then
		if not layout(plate) then
			dbg("couldn't attach to the nameplate"); hideAll()
			return false
		end
		attachedTo = plate
	end
	group:Show()
	updatePulse()
	return true
end

-- Keep trying for a few seconds after a cast: the bobber's nameplate
-- appears a moment after the bobber lands.
local poller = CreateFrame("Frame")
poller:Hide()
local elapsedTotal, tick = 0, 0
poller:SetScript("OnUpdate", function(self, e)
	elapsedTotal, tick = elapsedTotal + e, tick + e
	if tick < 0.1 then return end
	tick = 0
	if attach() and attachedTo then self:Hide() end
	if elapsedTotal > 4 then self:Hide() end
end)

local reHide
local function startReHide()
	if reHide then return end
	reHide = C_Timer.NewTicker(0.25, function()
		if not (ns.state.fishing and ns.db and ns.db.hideBobberName) then
			reHide:Cancel(); reHide = nil
			return
		end
		local plate = findPlate()
		if plate then hideName(plate) end
	end)
end

function ns.Marker.Refresh()
	ns.Marker.Apply()
	if not (ns.db and ns.db.hideBobberName) then restoreName() end
	if ns.state.fishing and ns.db and ns.db.hideBobberName then reported = nil; startReHide() end
	if ns.state.fishing and ns.db and (ns.db.bobberMarker or ns.db.bobberBox or ns.db.hideBobberName) then
		lastReason = nil
		elapsedTotal, tick = 0, 0
		poller:Show()
	end
	attach()
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_SOFT_INTERACT_CHANGED")
ev:RegisterEvent("NAME_PLATE_UNIT_ADDED")
ev:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
ev:SetScript("OnEvent", function() attach() end)
