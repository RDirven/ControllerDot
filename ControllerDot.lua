-- ControllerDot: customize the controller reticle (GamepadReticle) or turn it off completely.
-- Only GamepadReticle is touched (never match "reticle" broadly: that causes lag).
-- Always SetAlpha instead of Hide(), so it also works in combat.
-- Hover icons: shows the mouse-style interact icon (herb, ore, mail, ...) at the reticle.

local ADDON = "ControllerDot"

-- kinds of things a hover icon can be shown for (each gets its own checkbox)
local ICON_CATEGORIES = {
	{ key = "herb", name = "Herbs" },
	{ key = "ore", name = "Ore" },
	{ key = "questobject", name = "Quest objects" },
	{ key = "questgiver", name = "Quest givers" },
	{ key = "loot", name = "Loot" },
	{ key = "mail", name = "Mail" },
	{ key = "repair", name = "Repair" },
	{ key = "vendor", name = "Vendors" },
	{ key = "trainer", name = "Trainers" },
	{ key = "taxi", name = "Flight masters" },
	{ key = "talk", name = "NPCs (talk)" },
	{ key = "object", name = "Other objects" },
}

local defaults = {
	hidden = true,          -- master switch: whole reticle off (hidden by default)
	showWhen = "always",    -- always | combat | outofcombat | target
	colorByReaction = false, -- tint by hostile / neutral / friendly target
	alpha = 1,              -- dot transparency (0-1)
	combatAlphaOn = false,  -- use combatAlpha instead of alpha in combat
	combatAlpha = 1,
	r = 1, g = 1, b = 1,
	shape = "default",
	size = 3,               -- pixels
	thickness = 1,          -- line thickness for plus/cross/crosshair/ring
	outline = 0,            -- black outline thickness in pixels (0 = off, custom shapes only)

	hoverIcons = false,     -- hover icons master switch (opt-in)
	iconSize = 32,          -- pixels; 32 is about the size of the mouse cursor
	iconAlpha = 1,          -- hover icon transparency (0-1)
	iconHideDot = true,     -- hide the dot while an icon is shown, like the mouse cursor
	iconInRangeOnly = false, -- skip the grey "out of range" icons
	iconHideInCombat = false,
}
for _, c in ipairs(ICON_CATEGORIES) do
	defaults["icon_" .. c.key] = true
end

local SHAPES = { "default", "square", "diamond", "circle", "ring", "plus", "cross", "crosshair" }
local SHAPE_NAMES = {
	default = "Default",
	square = "Square",
	diamond = "Diamond",
	circle = "Circle",
	ring = "Ring",
	plus = "Plus (+)",
	cross = "Cross (x)",
	crosshair = "Crosshair",
}
local CIRCLE_TEX = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local RING_TEX = "Interface\\AddOns\\ControllerDot\\Textures\\Ring" -- + 1..7: line is n/8 of the radius

local SHOW_WHEN = { "always", "combat", "outofcombat", "target" }
local SHOW_WHEN_NAMES = {
	always = "Always",
	combat = "Only in combat",
	outofcombat = "Only out of combat",
	target = "Only with a target",
}

-- colors used when "color by target" is on
local COLOR_HOSTILE = { 1, 0.2, 0.2 }
local COLOR_NEUTRAL = { 1, 0.9, 0.2 }
local COLOR_FRIENDLY = { 0.2, 1, 0.2 }
-- units that can be the reticle's target (soft targets do not exist on every client)
local TARGET_UNITS = { "target", "softenemy", "softfriend" }

-- Cursor texture -> icon category. The game picks the cursor texture for the thing you look at
-- (SetUnitCursorTexture); we only map it to a category for the checkboxes.
-- Checked in order, first match wins, against the lowercased texture path.
-- NOTE: these names are not verified on WoW Forever yet; check with /dot probe watch.
local TEXTURE_PATTERNS = {
	{ "questinteract", "questobject" },
	{ "questturnin", "questgiver" },
	{ "questrepeatable", "questgiver" },
	{ "quest", "questgiver" },
	{ "herb", "herb" },
	{ "mine", "ore" },
	{ "mining", "ore" },
	{ "lootall", "loot" },
	{ "pickup", "loot" },
	{ "mail", "mail" },
	{ "repair", "repair" },
	{ "buy", "vendor" },
	{ "trainer", "trainer" },
	{ "taxi", "taxi" },
	{ "speak", "talk" },
	{ "innkeeper", "talk" },
	{ "picklock", "object" },
	{ "interact", "object" },
}
-- If the client returns file IDs (numbers) instead of paths, fill this from /dot probe output:
-- [fileID] = { "category", isGreyOutOfRangeVariant }
local FILEID_CATEGORY = {
}

-- addons that also hide GamepadReticle and would make our settings invisible
local CONFLICTS = { "NoDot" }

local db                   -- the settings in use: ControllerDotDB, or this character's own copy
local overlay
local parts = {}           -- up to 4 { edge, fill } texture pairs that make up the custom shape
local hooked = false
local origIconW, origIconH
local busy = false         -- prevents recursion in the hooks
local weHidReticle = false
local lastGameAlpha        -- last alpha the game asked for, so we can restore it
local inCombat = false

-- hover icon state
local iconFrame, iconTex
local iconShowing = false  -- an icon is on screen right now
local iconCategory         -- its category, for /dot debug
local iconAnchored = false
local hasSoftEvent = false -- PLAYER_SOFT_INTERACT_CHANGED exists on this client
local probeWatch = false   -- /dot probe watch: print every soft interact change
local lastWatchGUID

local function Print(msg)
	print("|cff33ff99ControllerDot|r: " .. msg)
end

local function IsLoaded(name)
	if C_AddOns and C_AddOns.IsAddOnLoaded then
		return C_AddOns.IsAddOnLoaded(name)
	end
	return IsAddOnLoaded and IsAddOnLoaded(name)
end

local function LoadedConflicts()
	local found = {}
	for _, name in ipairs(CONFLICTS) do
		if IsLoaded(name) then found[#found + 1] = name end
	end
	return found
end

---------------------------------------------------------------------------
-- Visibility and color rules
---------------------------------------------------------------------------

local function HasTarget()
	for _, unit in ipairs(TARGET_UNITS) do
		if UnitExists(unit) then return true end
	end
	return false
end

-- true when the reticle must be invisible right now
local function ShouldHide()
	if db.hidden then return true end
	if iconShowing and db.iconHideDot then return true end
	local w = db.showWhen
	if w == "combat" then
		return not inCombat
	elseif w == "outofcombat" then
		return inCombat
	elseif w == "target" then
		return not HasTarget()
	end
	return false
end

-- base color, or a reaction color when the reticle has a target
local function CurrentColor()
	if db.colorByReaction then
		for _, unit in ipairs(TARGET_UNITS) do
			if UnitExists(unit) then
				local reaction = UnitReaction("player", unit)
				if reaction then
					local c
					if reaction <= 3 then
						c = COLOR_HOSTILE
					elseif reaction == 4 then
						c = COLOR_NEUTRAL
					else
						c = COLOR_FRIENDLY
					end
					return c[1], c[2], c[3]
				end
			end
		end
	end
	return db.r, db.g, db.b
end

---------------------------------------------------------------------------
-- The dot
---------------------------------------------------------------------------

local function DotAlpha()
	if inCombat and db.combatAlphaOn then return db.combatAlpha end
	return db.alpha
end

local function IconAlpha()
	if db.shape ~= "default" then return 0 end
	return DotAlpha()
end

local function BuildOverlay(reticle)
	overlay = CreateFrame("Frame", nil, reticle)
	overlay:SetPoint("CENTER")
	overlay:SetSize(1, 1)
	overlay:SetFrameLevel(reticle:GetFrameLevel() + 5)

	-- edges are drawn below all fills (sublevel 0 vs 1) so outlines never cover the shape
	for i = 1, 4 do
		parts[i] = {
			edge = overlay:CreateTexture(nil, "OVERLAY", nil, 0),
			fill = overlay:CreateTexture(nil, "OVERLAY", nil, 1),
		}
	end
end

-- geometry of a shape: a list of { w, h, x, y, rot (degrees), circle, ring (line thickness) }
local function ShapeParts(shape, s, t)
	if shape == "square" then
		return { { w = s, h = s } }
	elseif shape == "diamond" then
		return { { w = s, h = s, rot = 45 } }
	elseif shape == "circle" then
		return { { w = s, h = s, circle = true } }
	elseif shape == "ring" then
		return { { w = s, h = s, ring = t } }
	elseif shape == "plus" or shape == "cross" then
		local rot = (shape == "cross") and 45 or 0
		return { { w = s, h = t, rot = rot }, { w = t, h = s, rot = rot } }
	elseif shape == "crosshair" then
		local gap = math.max(1, math.floor(s / 4))
		local len = math.max(1, (s - 2 * gap) / 2)
		local off = gap + len / 2
		return {
			{ w = len, h = t, x = -off },
			{ w = len, h = t, x = off },
			{ w = t, h = len, y = off },
			{ w = t, h = len, y = -off },
		}
	end
	return {}
end

local function StyleTexture(texture, spec, grow, r, g, b)
	texture:ClearAllPoints()
	texture:SetPoint("CENTER", overlay, "CENTER", spec.x or 0, spec.y or 0)
	texture:SetSize(spec.w + grow, spec.h + grow)
	local ring
	if spec.ring then
		-- the outline grows both ways, so its line is thicker by the same amount
		ring = math.max(1, math.floor((spec.ring + grow) / ((spec.w + grow) / 2) * 8 + 0.5))
	end
	if ring and ring < 8 then
		texture:SetTexture(RING_TEX .. ring)
		texture:SetVertexColor(r, g, b)
	elseif spec.circle or ring then -- a line as thick as the radius: a filled circle
		texture:SetTexture(CIRCLE_TEX)
		texture:SetVertexColor(r, g, b)
	else
		texture:SetVertexColor(1, 1, 1) -- may still be tinted from a circle or ring
		texture:SetColorTexture(r, g, b, 1)
	end
	if texture.SetRotation then texture:SetRotation(math.rad(spec.rot or 0)) end
	texture:Show()
end

local function ApplyOverlay()
	for _, p in ipairs(parts) do
		p.fill:Hide(); p.edge:Hide()
	end
	if db.shape == "default" then
		overlay:Hide()
		return
	end
	overlay:Show()
	overlay:SetAlpha(DotAlpha())

	local r, g, b = CurrentColor()
	local grow = db.outline * 2
	for i, spec in ipairs(ShapeParts(db.shape, db.size, db.thickness)) do
		local p = parts[i]
		StyleTexture(p.fill, spec, 0, r, g, b)
		if db.outline > 0 then
			StyleTexture(p.edge, spec, grow, 0, 0, 0)
		end
	end
end

local function ApplyDot()
	local reticle = GamepadReticle
	if not reticle or not db then return end
	local icon = reticle.Icons and reticle.Icons.StandardIcon

	if not hooked then
		hooked = true
		lastGameAlpha = reticle:GetAlpha()
		hooksecurefunc(reticle, "SetAlpha", function(self, a)
			if busy then return end
			lastGameAlpha = a
			if a and a > 0 and ShouldHide() then
				busy = true; self:SetAlpha(0); busy = false
			end
		end)
		if icon then
			origIconW, origIconH = icon:GetSize()
			hooksecurefunc(icon, "SetAlpha", function(self, a)
				if busy then return end
				local want = IconAlpha()
				if a and math.abs(a - want) > 0.01 then
					busy = true; self:SetAlpha(want); busy = false
				end
			end)
			hooksecurefunc(icon, "SetVertexColor", function(self)
				if busy then return end
				busy = true; self:SetVertexColor(CurrentColor()); busy = false
			end)
		end
		BuildOverlay(reticle)
	end

	busy = true
	-- only restore what we hid ourselves; otherwise the game decides visibility
	if ShouldHide() then
		reticle:SetAlpha(0); weHidReticle = true
	elseif weHidReticle then
		reticle:SetAlpha(lastGameAlpha or 1); weHidReticle = false
	end
	if icon then
		icon:SetAlpha(IconAlpha())
		icon:SetVertexColor(CurrentColor())
		if db.shape == "default" then
			icon:SetSize(db.size, db.size)
		elseif origIconW then
			icon:SetSize(origIconW, origIconH)
		end
	end
	busy = false

	ApplyOverlay()
end

---------------------------------------------------------------------------
-- Hover icons
---------------------------------------------------------------------------

local function IconSupported()
	return type(SetUnitCursorTexture) == "function"
end

local function SoftInteractGUID()
	return UnitGUID and UnitGUID("softinteract") or nil
end

-- texture (path or file ID) -> category, isGrey
local function ClassifyTexture(t)
	if type(t) == "number" then
		local e = FILEID_CATEGORY[t]
		if e then return e[1], e[2] and true or false end
		return nil
	end
	if type(t) ~= "string" then return nil end
	local lower = t:lower()
	local grey = lower:find("unable", 1, true) ~= nil
	local name = lower:match("([^\\/]+)$") or lower
	for _, p in ipairs(TEXTURE_PATTERNS) do
		if name:find(p[1], 1, true) then return p[2], grey end
	end
	return nil, grey
end

-- asks the game for the cursor picture of what you look at; returns path or file ID
local function ReadCursorTexture(texture)
	if not IconSupported() then return nil end
	texture:SetTexture(nil)
	if not pcall(SetUnitCursorTexture, texture, "softinteract") then return nil end
	local t = texture:GetTexture()
	if t == nil and texture.GetTextureFileID then t = texture:GetTextureFileID() end
	return t
end

local function BuildIconFrame()
	iconFrame = CreateFrame("Frame", nil, UIParent) -- not under the reticle: that one may be at alpha 0
	iconFrame:SetFrameStrata("HIGH")
	iconFrame:SetPoint("CENTER")
	iconFrame:SetSize(32, 32)
	iconTex = iconFrame:CreateTexture(nil, "OVERLAY")
	iconTex:SetAllPoints()
	iconFrame:Hide()
end

local function IconAllowed()
	if not db.hoverIcons or not IconSupported() then return false end
	local r = GamepadReticle
	if not r or not r:IsShown() then return false end -- controller mode only
	if db.iconHideInCombat and inCombat then return false end
	if UnitIsDead and UnitIsDead("player") then return false end
	if UnitOnTaxi and UnitOnTaxi("player") then return false end
	if UnitInVehicle and UnitInVehicle("player") then return false end
	return SoftInteractGUID() ~= nil
end

-- shows or hides the icon; returns true when that changed (the dot then needs an update)
local function UpdateIcon()
	if not db then return false end
	if not iconFrame then BuildIconFrame() end
	local show, cat = false, nil
	if IconAllowed() then
		local grey
		cat, grey = ClassifyTexture(ReadCursorTexture(iconTex))
		show = cat ~= nil and db["icon_" .. cat] == true and not (grey and db.iconInRangeOnly)
	end
	if show then
		if not iconAnchored then
			iconFrame:ClearAllPoints()
			iconFrame:SetPoint("CENTER", GamepadReticle, "CENTER")
			iconAnchored = true
		end
		iconFrame:SetSize(db.iconSize, db.iconSize)
		iconFrame:SetAlpha(db.iconAlpha)
		iconFrame:Show()
	else
		iconFrame:Hide()
	end
	iconCategory = show and cat or nil
	local changed = show ~= iconShowing
	iconShowing = show
	return changed
end

-- hidden texture used only to read the cursor picture for /dot probe
local probeTex
local function ProbeTexture()
	if not probeTex then
		probeTex = UIParent:CreateTexture(nil, "BACKGROUND")
		probeTex:Hide()
	end
	return probeTex
end

-- one line about what you look at, for /dot probe watch
local function ProbeLine()
	local guid = SoftInteractGUID()
	if not guid then return "nothing under the reticle" end
	local t = ReadCursorTexture(ProbeTexture())
	local cat, grey = ClassifyTexture(t)
	return string.format("%s [%s] cursor=%s -> %s%s",
		tostring(UnitName("softinteract")), guid:match("^(%a+)") or "?", tostring(t),
		cat or "unknown", grey and " (grey/out of range)" or "")
end

local function CheckProbeWatch()
	if not probeWatch then return end
	local guid = SoftInteractGUID()
	if guid ~= lastWatchGUID then
		lastWatchGUID = guid
		Print("probe: " .. ProbeLine())
	end
end

-- runs only while there is something to watch (no OnUpdate when idle)
local driver = CreateFrame("Frame")
driver:Hide()
local function UpdateDriver()
	if not db then return end
	local wanted = (db.hoverIcons and IconSupported()) or probeWatch
	-- with the change event we only poll while something is under the reticle (grey -> in range);
	-- without it we have to poll all the time while the feature is on
	local need = wanted and (not hasSoftEvent or SoftInteractGUID() ~= nil or iconShowing)
	driver:SetShown(need and true or false)
end
local elapsedSince = 0
driver:SetScript("OnUpdate", function(self, elapsed)
	elapsedSince = elapsedSince + elapsed
	if elapsedSince < 0.1 then return end
	elapsedSince = 0
	CheckProbeWatch()
	if UpdateIcon() then ApplyDot() end
	UpdateDriver()
end)

---------------------------------------------------------------------------
-- Apply everything
---------------------------------------------------------------------------

local function Apply()
	if not db then return end
	UpdateIcon()
	ApplyDot()
	UpdateDriver()
end

local function FillDefaults(t)
	for k, v in pairs(defaults) do
		if t[k] == nil then t[k] = v end
	end
end

-- switch between the shared settings and this character's own. The first time a
-- character gets its own they start as a copy of the shared ones; both are kept.
local function SetOwnSettings(own)
	local char = ControllerDotCharDB
	char.own = own and true or false
	if own then
		if not char.settings then
			char.settings = {}
			for k in pairs(defaults) do char.settings[k] = ControllerDotDB[k] end
		end
		FillDefaults(char.settings)
		db = char.settings
	else
		db = ControllerDotDB
	end
end

-- restore all styling; the master "reticle off" switch is left as the user set it
local function ResetSettings()
	for k, v in pairs(defaults) do
		if k ~= "hidden" then db[k] = v end
	end
end

---------------------------------------------------------------------------
-- Settings UI (shared by the small /dot window and the Blizzard options page)
---------------------------------------------------------------------------

local panel
local sets = {}          -- one widget set per UI that was built
local refreshing = false -- true while widgets are being synced from the db

local function RefreshAll()
	refreshing = true
	for _, set in ipairs(sets) do
		for _, w in pairs(set) do w:Refresh() end
	end
	refreshing = false
end

local function MakeSlider(parent, label, minV, maxV, step, key, fmt, y, x)
	x = x or 16
	local fs = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	fs:SetPoint("TOPLEFT", x, y)

	local s = CreateFrame("Slider", nil, parent)
	s:SetOrientation("HORIZONTAL")
	s:SetPoint("TOPLEFT", x, y - 16)
	s:SetSize(248, 16)
	s:SetMinMaxValues(minV, maxV)
	s:SetValueStep(step)
	if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
	s:EnableMouseWheel(true)

	local bg = s:CreateTexture(nil, "BACKGROUND")
	bg:SetPoint("LEFT"); bg:SetPoint("RIGHT")
	bg:SetHeight(6)
	bg:SetColorTexture(0.2, 0.2, 0.2, 1)
	s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")

	local function UpdateLabel(v)
		fs:SetText(label .. ": " .. string.format(fmt, v))
	end
	s:SetScript("OnValueChanged", function(self, v)
		-- round to the step and drop floating point noise (0.15000000000000002)
		v = tonumber(string.format("%.4f", math.floor(v / step + 0.5) * step))
		UpdateLabel(v)
		if refreshing then return end
		db[key] = v
		Apply()
	end)
	s:SetScript("OnMouseWheel", function(self, d)
		self:SetValue(self:GetValue() + d * step)
	end)
	s.Refresh = function(self)
		self:SetValue(db[key])
		UpdateLabel(db[key])
	end
	return s
end

local function MakeCheck(parent, label, key, y, x, size)
	local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	c:SetPoint("TOPLEFT", x or 12, y)
	if size then c:SetSize(size, size) end
	local fs = c.Text or c.text or c:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	fs:ClearAllPoints()
	fs:SetPoint("LEFT", c, "RIGHT", 2, 0)
	fs:SetText(label)
	c:SetScript("OnClick", function(self)
		db[key] = self:GetChecked() and true or false
		Apply()
	end)
	c.Refresh = function(self) self:SetChecked(db[key]) end
	return c
end

-- button that cycles through a list of values (left-click next, right-click previous)
local function MakeCycle(parent, key, list, names, x, y, width)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetPoint("TOPLEFT", x, y)
	b:SetSize(width, 22)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnClick", function(self, button)
		local idx = 1
		for i, v in ipairs(list) do
			if v == db[key] then idx = i end
		end
		idx = idx + (button == "RightButton" and -1 or 1)
		if idx < 1 then idx = #list elseif idx > #list then idx = 1 end
		db[key] = list[idx]
		self:Refresh()
		Apply()
	end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Left-click: next, right-click: previous")
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b.Refresh = function(self) self:SetText(names[db[key]] or db[key]) end
	return b
end

local function OpenColorPicker()
	local oldR, oldG, oldB = db.r, db.g, db.b
	local function OnChange()
		db.r, db.g, db.b = ColorPickerFrame:GetColorRGB()
		RefreshAll()
		Apply()
	end
	local function OnCancel()
		db.r, db.g, db.b = oldR, oldG, oldB
		RefreshAll()
		Apply()
	end
	if ColorPickerFrame.SetupColorPickerAndShow then
		ColorPickerFrame:SetupColorPickerAndShow({
			r = oldR, g = oldG, b = oldB,
			hasOpacity = false,
			swatchFunc = OnChange,
			cancelFunc = OnCancel,
		})
	else
		ColorPickerFrame.hasOpacity = false
		ColorPickerFrame.func = OnChange
		ColorPickerFrame.cancelFunc = OnCancel
		ColorPickerFrame.previousValues = { oldR, oldG, oldB }
		ColorPickerFrame:SetColorRGB(oldR, oldG, oldB)
		ColorPickerFrame:Hide()
		ColorPickerFrame:Show()
	end
end

-- dot controls; y0 is the y offset of the first row
local function BuildContent(parent, y0)
	local w = {}
	sets[#sets + 1] = w

	w.hidden = MakeCheck(parent, "Turn reticle off", "hidden", y0)

	-- shape + color
	local shapeLabel = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	shapeLabel:SetPoint("TOPLEFT", 16, y0 - 36)
	shapeLabel:SetText("Shape")
	w.shape = MakeCycle(parent, "shape", SHAPES, SHAPE_NAMES, 14, y0 - 50, 130)

	local swatch = CreateFrame("Button", nil, parent)
	swatch:SetPoint("LEFT", w.shape, "RIGHT", 12, 0)
	swatch:SetSize(22, 22)
	local border = swatch:CreateTexture(nil, "BACKGROUND")
	border:SetAllPoints()
	border:SetColorTexture(0.6, 0.6, 0.6, 1)
	local fill = swatch:CreateTexture(nil, "ARTWORK")
	fill:SetPoint("TOPLEFT", 2, -2)
	fill:SetPoint("BOTTOMRIGHT", -2, 2)
	local swLabel = swatch:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	swLabel:SetPoint("LEFT", swatch, "RIGHT", 6, 0)
	swLabel:SetText("Color")
	swatch:SetScript("OnClick", OpenColorPicker)
	swatch.Refresh = function() fill:SetColorTexture(db.r, db.g, db.b, 1) end
	w.swatch = swatch

	-- visibility rules
	local whenLabel = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	whenLabel:SetPoint("TOPLEFT", 16, y0 - 80)
	whenLabel:SetText("Show when (only applies if the reticle is not turned off)")
	w.showWhen = MakeCycle(parent, "showWhen", SHOW_WHEN, SHOW_WHEN_NAMES, 14, y0 - 94, 190)
	w.colorByReaction = MakeCheck(parent, "Color by target (hostile / neutral / friendly)", "colorByReaction", y0 - 124)

	w.alpha = MakeSlider(parent, "Opacity", 0, 1, 0.05, "alpha", "%.2f", y0 - 158)
	w.size = MakeSlider(parent, "Size", 1, 40, 1, "size", "%d px", y0 - 200)
	w.thickness = MakeSlider(parent, "Line thickness (plus/cross/crosshair/ring)", 1, 8, 1, "thickness", "%d px", y0 - 242)
	w.outline = MakeSlider(parent, "Outline (not for Default shape)", 0, 4, 1, "outline", "%d px", y0 - 284)
	w.combatAlphaOn = MakeCheck(parent, "Other opacity in combat", "combatAlphaOn", y0 - 320)
	w.combatAlpha = MakeSlider(parent, "Opacity in combat", 0, 1, 0.05, "combatAlpha", "%.2f", y0 - 354)

	-- warning when another addon also hides the reticle
	local warn = parent:CreateFontString(nil, "ARTWORK", "GameFontRedSmall")
	warn:SetPoint("TOPLEFT", 16, y0 - 396)
	warn:SetWidth(248)
	warn:SetJustifyH("LEFT")
	warn.Refresh = function(self)
		local found = LoadedConflicts()
		if #found > 0 then
			self:SetText(table.concat(found, ", ") .. " is also enabled and hides the reticle. Disable it, or these settings will have no visible effect.")
			self:Show()
		else
			self:Hide()
		end
	end
	w.warn = warn

	local reset = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	reset:SetPoint("TOPLEFT", 16, y0 - 442)
	reset:SetSize(120, 22)
	reset:SetText("Defaults")
	reset:SetScript("OnClick", function()
		ResetSettings()
		RefreshAll()
		Apply()
	end)

	local own = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	own:SetPoint("LEFT", reset, "RIGHT", 8, 0)
	own:SetSize(24, 24)
	local ownText = own.Text or own.text or own:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	ownText:ClearAllPoints()
	ownText:SetPoint("LEFT", own, "RIGHT", 2, 0)
	ownText:SetText("This character")
	own:SetScript("OnClick", function(self)
		SetOwnSettings(self:GetChecked())
		RefreshAll()
		Apply()
	end)
	own:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Own settings for this character")
		GameTooltip:AddLine("Off: this character uses the settings shared by all your characters.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	own:SetScript("OnLeave", function() GameTooltip:Hide() end)
	own.Refresh = function(self) self:SetChecked(ControllerDotCharDB.own and true or false) end
	w.own = own

	return w
end

-- hover icon controls; x/y0 are the offsets of the first row, the header sits above it
local function BuildIconContent(parent, x, y0)
	local w = {}
	sets[#sets + 1] = w

	local head = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	head:SetPoint("TOPLEFT", x + 4, y0 + 22)
	head:SetText("Hover icons")

	w.hoverIcons = MakeCheck(parent, "Show an icon like the mouse cursor", "hoverIcons", y0, x, 24)
	w.iconHideDot = MakeCheck(parent, "Hide the dot while an icon shows", "iconHideDot", y0 - 26, x, 24)
	w.iconInRangeOnly = MakeCheck(parent, "Only in range (no grey icons)", "iconInRangeOnly", y0 - 52, x, 24)
	w.iconHideInCombat = MakeCheck(parent, "No icons in combat", "iconHideInCombat", y0 - 78, x, 24)
	w.iconSize = MakeSlider(parent, "Icon size", 16, 64, 2, "iconSize", "%d px", y0 - 114, x + 4)
	w.iconAlpha = MakeSlider(parent, "Icon opacity", 0.1, 1, 0.05, "iconAlpha", "%.2f", y0 - 156, x + 4)

	local forLabel = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	forLabel:SetPoint("TOPLEFT", x + 4, y0 - 198)
	forLabel:SetText("Show an icon for:")
	local half = math.ceil(#ICON_CATEGORIES / 2)
	for i, c in ipairs(ICON_CATEGORIES) do
		local col = (i <= half) and 0 or 1
		local row = (i - 1) % half
		w["icon_" .. c.key] = MakeCheck(parent, c.name, "icon_" .. c.key, y0 - 214 - row * 24, x + col * 134, 24)
	end

	local warn = parent:CreateFontString(nil, "ARTWORK", "GameFontRedSmall")
	warn:SetPoint("TOPLEFT", x + 4, y0 - 214 - half * 24 - 8)
	warn:SetWidth(248)
	warn:SetJustifyH("LEFT")
	warn.Refresh = function(self)
		if IconSupported() then
			self:Hide()
		else
			self:SetText("This game client has no SetUnitCursorTexture, so hover icons cannot work here.")
			self:Show()
		end
	end
	w.iconWarn = warn

	return w
end

-- small movable window (/dot): leaves the screen center free so you can see the reticle
local function BuildPanel()
	panel = CreateFrame("Frame", "ControllerDotFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	panel:SetSize(576, 514)
	panel:SetPoint("CENTER")
	panel:SetFrameStrata("DIALOG")
	panel:SetMovable(true)
	panel:EnableMouse(true)
	panel:RegisterForDrag("LeftButton")
	panel:SetScript("OnDragStart", panel.StartMoving)
	panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
	panel:SetClampedToScreen(true)
	if panel.SetBackdrop then
		panel:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8X8",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 14,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		panel:SetBackdropColor(0.05, 0.05, 0.08, 0.92)
	end
	tinsert(UISpecialFrames, "ControllerDotFrame") -- close with Escape

	local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -12)
	title:SetText("Controller Dot Customizer")

	local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)

	BuildContent(panel, -38)
	BuildIconContent(panel, 296, -38)

	panel:SetScript("OnShow", RefreshAll)
	panel:Hide()
end

local function TogglePanel()
	if not panel then BuildPanel() end
	panel:SetShown(not panel:IsShown())
end

-- pages in the Blizzard options window (Options > AddOns)
local optionsFrame, iconsFrame, category

local function BuildOptions()
	optionsFrame = CreateFrame("Frame")
	optionsFrame.name = "Controller Dot"

	local title = optionsFrame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText("Controller Dot Customizer")

	local hint = optionsFrame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	hint:SetPoint("TOPLEFT", 16, -42)
	hint:SetWidth(420)
	hint:SetJustifyH("LEFT")
	hint:SetText("The options window covers the center of the screen. Type /dot for a small movable window if you want to see the reticle while you edit.")

	BuildContent(optionsFrame, -84)
	optionsFrame:SetScript("OnShow", RefreshAll)

	iconsFrame = CreateFrame("Frame")
	iconsFrame.name = "Hover icons"
	iconsFrame.parent = optionsFrame.name
	local iconsTitle = iconsFrame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	iconsTitle:SetPoint("TOPLEFT", 16, -16)
	iconsTitle:SetText("Controller Dot: hover icons")
	BuildIconContent(iconsFrame, 12, -76)
	iconsFrame:SetScript("OnShow", RefreshAll)

	pcall(function()
		if Settings and Settings.RegisterCanvasLayoutCategory then
			category = Settings.RegisterCanvasLayoutCategory(optionsFrame, optionsFrame.name)
			if Settings.RegisterCanvasLayoutSubcategory then
				Settings.RegisterCanvasLayoutSubcategory(category, iconsFrame, iconsFrame.name)
			end
			Settings.RegisterAddOnCategory(category)
		elseif InterfaceOptions_AddCategory then
			InterfaceOptions_AddCategory(optionsFrame)
			InterfaceOptions_AddCategory(iconsFrame)
		end
	end)
end

local function OpenOptions()
	if category and Settings and Settings.OpenToCategory then
		Settings.OpenToCategory(category.GetID and category:GetID() or category.ID)
	elseif optionsFrame and InterfaceOptionsFrame_OpenToCategory then
		InterfaceOptionsFrame_OpenToCategory(optionsFrame)
		InterfaceOptionsFrame_OpenToCategory(optionsFrame)
	else
		TogglePanel()
	end
end

---------------------------------------------------------------------------
-- Probe (find out what this client supports) and debug
---------------------------------------------------------------------------

local function GetCVarSafe(name)
	local ok, v
	if C_CVar and C_CVar.GetCVar then
		ok, v = pcall(C_CVar.GetCVar, name)
	elseif GetCVar then
		ok, v = pcall(GetCVar, name)
	end
	if ok and v ~= nil then return tostring(v) end
	return "n/a"
end

local function Probe()
	local log = { date("%Y-%m-%d %H:%M:%S") }
	local function P(s) Print(s); log[#log + 1] = s end
	if GetBuildInfo then
		local v, build, _, toc = GetBuildInfo()
		P(string.format("client: %s build %s, interface %s", tostring(v), tostring(build), tostring(toc)))
	end
	local r = GamepadReticle
	P("GamepadReticle: " .. (r and ("shown=" .. tostring(r:IsShown())) or "NOT found"))
	P("SetUnitCursorTexture: " .. (IconSupported() and "available" or "MISSING"))
	P("PLAYER_SOFT_INTERACT_CHANGED: " .. (hasSoftEvent and "available" or "MISSING (polling instead)"))
	local guid = SoftInteractGUID()
	P(string.format("softinteract: guid=%s exists=%s name=%s",
		tostring(guid), tostring(UnitExists("softinteract")), tostring(UnitName("softinteract"))))
	if guid then
		local probe = ProbeTexture()
		local t = ReadCursorTexture(probe)
		local fileID = probe.GetTextureFileID and probe:GetTextureFileID()
		local cat, grey = ClassifyTexture(t)
		P(string.format("  cursor texture=%s (%s) fileID=%s -> %s%s",
			tostring(t), type(t), tostring(fileID), cat or "unknown", grey and " (grey)" or ""))
	else
		P("  look at a herb, ore vein, mailbox or NPC and run /dot probe again")
	end
	for _, name in ipairs({ "SoftTargetInteract", "SoftTargetInteractRange", "SoftTargetIconGameObject", "SoftTargetIconInteract" }) do
		P(string.format("  CVar %s = %s", name, GetCVarSafe(name)))
	end
	ControllerDotDB.lastProbe = log
	Print("saved to ControllerDotDB.lastProbe (do /reload to write it to disk)")
end

local function Debug()
	local log = { date("%Y-%m-%d %H:%M:%S") .. (InCombatLockdown() and " (in combat)" or " (not in combat)") }
	local function P(s) Print(s); log[#log + 1] = s end
	local r = GamepadReticle
	P("GamepadReticle: " .. (r and "found" or "NOT found"))
	if r then
		P(string.format("  shown=%s visible=%s alpha=%.2f hooked=%s",
			tostring(r:IsShown()), tostring(r:IsVisible()), r:GetAlpha(), tostring(hooked)))
		local icon = r.Icons and r.Icons.StandardIcon
		if icon then
			local w, h = icon:GetSize()
			P(string.format("  StandardIcon: alpha=%.2f size=%.0fx%.0f", icon:GetAlpha(), w, h))
		else
			P("  StandardIcon: NOT found")
		end
		P("  SwingTimer: " .. (r.SwingTimer and "found" or "NOT found"))
		P("  parts (key, type, visible, alpha):")
		local function Dump(obj, path, depth)
			if depth > 3 then return end
			for k, v in pairs(obj) do
				if type(k) == "string" and type(v) == "table" and v ~= obj
					and type(v.GetObjectType) == "function" and v ~= overlay then
					local ok, objType = pcall(v.GetObjectType, v)
					if ok then
						local vis = v.IsVisible and v:IsVisible()
						local a = v.GetAlpha and v:GetAlpha() or 1
						P(string.format("    %s.%s  %s  %s  %.2f", path, k, objType, tostring(vis), a))
						Dump(v, path .. "." .. k, depth + 1)
					end
				end
			end
		end
		Dump(r, "R", 1)
	end
	P(string.format("  settings: hidden=%s showWhen=%s colorByReaction=%s shape=%s alpha=%.2f size=%d outline=%d",
		tostring(db.hidden), db.showWhen, tostring(db.colorByReaction), db.shape, db.alpha, db.size, db.outline))
	P(string.format("  combat opacity: on=%s value=%.2f, own character settings=%s",
		tostring(db.combatAlphaOn), db.combatAlpha, tostring(ControllerDotCharDB.own)))
	P(string.format("  state: inCombat=%s hasTarget=%s shouldHide=%s",
		tostring(inCombat), tostring(HasTarget()), tostring(ShouldHide())))
	P(string.format("  hover icons: on=%s supported=%s softEvent=%s showing=%s category=%s",
		tostring(db.hoverIcons), tostring(IconSupported()), tostring(hasSoftEvent),
		tostring(iconShowing), tostring(iconCategory)))
	local found = LoadedConflicts()
	P("  conflicting addons: " .. (#found > 0 and table.concat(found, ", ") or "none"))
	ControllerDotDB.lastDebug = log
	Print("saved to ControllerDotDB.lastDebug (do /reload to write it to disk)")
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

SLASH_CONTROLLERDOT1 = "/dot"
SLASH_CONTROLLERDOT2 = "/controllerdot"
SlashCmdList.CONTROLLERDOT = function(msg)
	msg = (msg or ""):lower():match("^%s*(.-)%s*$")
	local cmd, arg = msg:match("^(%S*)%s*(.-)$")
	local say

	if cmd == "off" then
		db.hidden = true
		say = "reticle off."
	elseif cmd == "on" then
		db.hidden = false
		say = "reticle on."
	elseif cmd == "toggle" then
		db.hidden = not db.hidden
		say = db.hidden and "reticle off." or "reticle on."
	elseif cmd == "reset" then
		ResetSettings()
		say = "settings reset (reticle stays " .. (db.hidden and "off" or "on") .. ")."
	elseif cmd == "show" then
		if SHOW_WHEN_NAMES[arg] then
			db.showWhen = arg
			say = "show when: " .. SHOW_WHEN_NAMES[arg]:lower() .. "."
		else
			Print("current: " .. (SHOW_WHEN_NAMES[db.showWhen] or db.showWhen)
				.. ". Usage: /dot show " .. table.concat(SHOW_WHEN, "|"))
			return
		end
	elseif cmd == "icons" then
		if arg == "on" then
			db.hoverIcons = true
		elseif arg == "off" then
			db.hoverIcons = false
		else
			db.hoverIcons = not db.hoverIcons
		end
		say = "hover icons " .. (db.hoverIcons and "on" or "off") .. "."
		if db.hoverIcons and not IconSupported() then
			say = say .. " This client has no SetUnitCursorTexture, so nothing will show."
		end
	elseif cmd == "char" then
		local own = not ControllerDotCharDB.own
		if arg == "on" then own = true elseif arg == "off" then own = false end
		SetOwnSettings(own)
		say = own and "this character now has its own settings." or "this character now uses the shared settings."
	elseif cmd == "probe" then
		if arg == "watch" then
			probeWatch = not probeWatch
			lastWatchGUID = nil
			UpdateDriver()
			Print("probe watch " .. (probeWatch and "on: look at things to see what the game reports." or "off."))
		else
			Probe()
		end
		return
	elseif cmd == "debug" then
		Debug()
		return
	elseif cmd == "options" then
		OpenOptions()
		return
	elseif cmd == "help" then
		Print("/dot - small settings window, /dot options - Blizzard options page")
		Print("/dot on|off|toggle, /dot show " .. table.concat(SHOW_WHEN, "|") .. ", /dot reset, /dot debug")
		Print("/dot char on|off - own settings for this character")
		Print("/dot icons on|off - hover icons, /dot probe [watch] - show what the game reports under the reticle")
		return
	else
		TogglePanel()
		return
	end

	Apply()
	RefreshAll()
	Print(say)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("PLAYER_REGEN_DISABLED")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:RegisterEvent("PLAYER_TARGET_CHANGED")
-- not present on every client
for _, ev in ipairs({ "GAME_PAD_ACTIVE_CHANGED", "PLAYER_SOFT_ENEMY_CHANGED", "PLAYER_SOFT_FRIEND_CHANGED" }) do
	pcall(f.RegisterEvent, f, ev)
end
hasSoftEvent = pcall(f.RegisterEvent, f, "PLAYER_SOFT_INTERACT_CHANGED")

f:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 == ADDON then
			ControllerDotDB = ControllerDotDB or {}
			ControllerDotCharDB = ControllerDotCharDB or {}
			FillDefaults(ControllerDotDB)
			SetOwnSettings(ControllerDotCharDB.own)
			BuildOptions()
		end
		return
	end
	if not db then return end

	if event == "PLAYER_LOGIN" then
		local found = LoadedConflicts()
		if #found > 0 then
			Print("|cffff5555" .. table.concat(found, ", ") .. " is also enabled and hides the reticle. Disable it, or ControllerDot's settings will have no visible effect.|r")
		end
	elseif event == "PLAYER_SOFT_INTERACT_CHANGED" then
		CheckProbeWatch()
		if UpdateIcon() then ApplyDot() end
		UpdateDriver()
	elseif event == "PLAYER_REGEN_DISABLED" then
		inCombat = true
		Apply()
	elseif event == "PLAYER_REGEN_ENABLED" then
		inCombat = false
		Apply()
	elseif event == "PLAYER_TARGET_CHANGED" or event:find("^PLAYER_SOFT_") then
		if db.colorByReaction or db.showWhen == "target" then Apply() end
	else
		-- PLAYER_ENTERING_WORLD, GAME_PAD_ACTIVE_CHANGED
		inCombat = UnitAffectingCombat("player") and true or false
		Apply()
		-- in case the reticle is created a bit later
		C_Timer.After(2, Apply)
	end
end)
