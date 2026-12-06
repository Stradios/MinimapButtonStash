----------------------------------------------------------------------
-- Minimap Button Stash  (WoW 3.3.5 / Interface 30300)
-- Collects addon minimap buttons into one dropdown:
--   [icon] Addon name
-- Slash: /mbs  (rescan | show | hide | reset)
----------------------------------------------------------------------

local ADDON = "MinimapButtonStash"

MinimapButtonStashDB = MinimapButtonStashDB or {}
local DB

local captured = {}      -- [frame] = true
local hooked = {}        -- [frame] = true
local entries = {}       -- sorted list for the menu
local released = false   -- /mbs show -> stop hiding buttons

-- Blizzard / non-addon frames we never touch
local EXCLUDE = {
    ["MinimapZoomIn"] = true, ["MinimapZoomOut"] = true,
    ["MiniMapTracking"] = true, ["MiniMapTrackingButton"] = true,
    ["MiniMapMailFrame"] = true, ["MiniMapBattlefieldFrame"] = true,
    ["MiniMapWorldMapButton"] = true, ["GameTimeFrame"] = true,
    ["MinimapZoneTextButton"] = true, ["MiniMapLFGFrame"] = true,
    ["MiniMapVoiceChatFrame"] = true, ["MinimapBackdrop"] = true,
    ["MiniMapInstanceDifficulty"] = true, ["MiniMapRecordingButton"] = true,
    ["TimeManagerClockButton"] = true, ["MinimapToggleButton"] = true,
    ["MinimapNorthTag"] = true, ["MinimapCompassTexture"] = true,
    ["MiniMapPing"] = true, ["MinimapPing"] = true,
    ["MinimapButtonStashLauncher"] = true, ["MinimapButtonStashMenu"] = true,
}

local function Lower(s) return s and string.lower(s) or "" end

----------------------------------------------------------------------
-- Helpers: name + icon extraction
----------------------------------------------------------------------
local function GetDisplayName(f)
    local n
    local obj = f.dataObject
    if type(obj) == "table" then
        n = obj.label or obj.text
    end
    if not n or n == "" then
        n = f:GetName()
        if n then
            n = n:gsub("^LibDBIcon10_", "")
            n = n:gsub("MinimapButton", "")
            n = n:gsub("MiniMapButton", "")
            n = n:gsub("Minimap", "")
            n = n:gsub("MiniMap", "")
            n = n:gsub("Button", "")
            n = n:gsub("Icon", "")
            n = n:gsub("Frame", "")
            n = n:gsub("_", " ")
            n = n:gsub("(%l)(%u)", "%1 %2")
            n = n:gsub("^%s+", ""):gsub("%s+$", "")
        end
    end
    if not n or n == "" then n = "Unknown" end
    return n
end

local function GetIcon(f)
    -- LibDBIcon style
    if f.icon and f.icon.GetTexture then
        local t = f.icon:GetTexture()
        if t then return t, { f.icon:GetTexCoord() } end
    end
    if type(f.dataObject) == "table" and f.dataObject.icon then
        return f.dataObject.icon
    end
    -- scan regions
    local regions = { f:GetRegions() }
    for _, r in ipairs(regions) do
        if r.GetObjectType and r:GetObjectType() == "Texture" then
            local t = r:GetTexture()
            if type(t) == "number" then
                -- file IDs have no name to filter on; skip the border/highlight layers
                local layer = r.GetDrawLayer and r:GetDrawLayer()
                if layer ~= "OVERLAY" and layer ~= "HIGHLIGHT" then
                    return t, { r:GetTexCoord() }
                end
            elseif type(t) == "string" then
                local lt = Lower(t)
                if not lt:find("border") and not lt:find("background")
                   and not lt:find("highlight") and not lt:find("ping")
                   and not lt:find("overlay") then
                    return t, { r:GetTexCoord() }
                end
            end
        end
    end
    local nt = f.GetNormalTexture and f:GetNormalTexture()
    if nt and nt:GetTexture() then return nt:GetTexture() end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

----------------------------------------------------------------------
-- Detecting minimap buttons
----------------------------------------------------------------------
local function IsCandidate(f, launcher)
    if f == launcher then return false end
    local ot = f.GetObjectType and f:GetObjectType()
    if ot ~= "Button" and ot ~= "Frame" then return false end
    local name = f:GetName()
    if name and EXCLUDE[name] then return false end

    -- must be clickable
    local clickable = (ot == "Button")
        or f:GetScript("OnMouseUp") or f:GetScript("OnMouseDown")
    if not clickable then return false end

    -- size check (minimap buttons are small)
    local w, h = f:GetWidth(), f:GetHeight()
    if not w or not h or w < 14 or w > 50 or h < 14 or h > 50 then return false end

    -- LibDBIcon buttons always qualify
    if type(f.dataObject) == "table" then return true end

    if not name then return false end
    local ln = Lower(name)
    -- skip map pins / blips from map addons
    if ln:find("pin") or ln:find("poi") or ln:find("blip") or ln:find("node") then
        return false
    end
    if ln:find("minimap") or ln:find("libdbicon") or ln:find("button")
       or ln:find("icon") then
        return true
    end
    return false
end

local function Capture(f)
    if captured[f] then return end
    captured[f] = true
    if not hooked[f] then
        hooked[f] = true
        hooksecurefunc(f, "Show", function(self)
            if captured[self] and not released then self:Hide() end
        end)
    end
    if not released then f:Hide() end
end

local launcher, menu

-- BEGIN DEDUPE
-- Some addons own two buttons (e.g. a LibDBIcon one "Bug Tabs" and a legacy
-- frame "BugTabsMinimapButton"). Compare names ignoring case, spaces,
-- punctuation and "MinimapButton"/"Minimap"/"Button"/"Icon" suffixes.
local function NormalizeName(n)
    n = string.lower(n or "")
    n = n:gsub("[^%w]", "")
    local changed = true
    while changed do
        changed = false
        for _, suffix in ipairs({ "minimapbutton", "minimapicon", "minimap", "button", "icon" }) do
            if #n > #suffix and n:sub(-#suffix) == suffix then
                n = n:sub(1, -#suffix - 1)
                changed = true
            end
        end
    end
    return n
end

local function EntryScore(e)
    local f = e.frame
    local score = 0
    if type(f.dataObject) == "table" then score = score + 4 end          -- LibDBIcon = best
    if f.GetScript and f:GetScript("OnClick") then score = score + 2 end
    if e.name and not string.find(e.name, "Button") then score = score + 1 end
    return score
end

-- Returns a new list with only one entry per normalised name (best one kept).
local function Dedupe(list)
    local best, order = {}, {}
    for _, e in ipairs(list) do
        local key = NormalizeName(e.name)
        if key == "" then key = tostring(e.frame) end
        local cur = best[key]
        if not cur then
            best[key] = e
            order[#order + 1] = key
        elseif EntryScore(e) > EntryScore(cur) then
            best[key] = e
        end
    end
    local out = {}
    for _, key in ipairs(order) do out[#out + 1] = best[key] end
    return out
end
-- END DEDUPE

-- Look at the children of `p`; for children that are not buttons themselves
-- (e.g. Atlas keeps its button inside "AtlasButtonFrame") look one level deeper.
local function ScanChildren(p, depth)
    local kids = { p:GetChildren() }
    for _, f in ipairs(kids) do
        if f ~= launcher and f ~= menu then
            if captured[f] then
                -- already stashed
            elseif IsCandidate(f, launcher) then
                Capture(f)
            elseif depth < 2 then
                local n = f:GetName()
                if not (n and EXCLUDE[n]) then
                    ScanChildren(f, depth + 1)
                end
            end
        end
    end
end

local function Scan()
    -- Minimap replacements (DragonUI etc.) re-parent things, so check the
    -- real minimap's parent and any known replacement frames as well.
    local parents = {
        Minimap, MinimapBackdrop, MinimapCluster,
        Minimap and Minimap:GetParent(),
        _G["DragonUI_MinimapFrame"], _G["pfMinimap"], _G["SexyMapMinimapHolder"],
    }
    local done = {}
    for _, p in ipairs(parents) do
        if p and not done[p] and p ~= UIParent then
            done[p] = true
            ScanChildren(p, 1)
        end
    end

    -- rebuild sorted list
    for i = #entries, 1, -1 do entries[i] = nil end
    for f in pairs(captured) do
        local icon, tc = GetIcon(f)
        table.insert(entries, {
            frame = f,
            name = GetDisplayName(f),
            icon = icon,
            tc = tc,
        })
    end
    local unique = Dedupe(entries)
    for i = #entries, 1, -1 do entries[i] = nil end
    for i, e in ipairs(unique) do entries[i] = e end
    table.sort(entries, function(x, y) return Lower(x.name) < Lower(y.name) end)
end

----------------------------------------------------------------------
-- Dropdown menu
----------------------------------------------------------------------
local ROW_H, ICON = 22, 18
local rows = {}

local function RunClick(frame, mouseButton)
    local onClick = frame:GetScript("OnClick")
    if onClick then
        pcall(onClick, frame, mouseButton, false)
        return
    end
    local up = frame:GetScript("OnMouseUp")
    local down = frame:GetScript("OnMouseDown")
    if down then pcall(down, frame, mouseButton) end
    if up then pcall(up, frame, mouseButton) end
end

local function GetRow(i)
    local row = rows[i]
    if row then return row end

    row = CreateFrame("Button", nil, menu)
    row:SetHeight(ROW_H)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    row.hl = row:CreateTexture(nil, "HIGHLIGHT")
    row.hl:SetAllPoints()
    row.hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    row.hl:SetBlendMode("ADD")

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ICON, ICON)
    row.icon:SetPoint("LEFT", 4, 0)

    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.text:SetJustifyH("LEFT")

    row:SetScript("OnClick", function(self, btn)
        if self.target then RunClick(self.target, btn) end
        menu:Hide()
    end)
    row:SetScript("OnEnter", function(self)
        local t = self.target
        if not t then return end
        local fn = t:GetScript("OnEnter")
        if fn then
            pcall(fn, t)
            -- the original anchors to the (hidden) minimap button; re-anchor to our row
            if GameTooltip:IsShown() then
                GameTooltip:ClearAllPoints()
                GameTooltip:SetPoint("TOPRIGHT", self, "TOPLEFT", -4, 0)
            end
        else
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText(self.nameStr or "")
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function(self)
        local t = self.target
        if t then
            local fn = t:GetScript("OnLeave")
            if fn then pcall(fn, t) end
        end
        GameTooltip:Hide()
    end)

    rows[i] = row
    return row
end

local function BuildMenu()
    Scan()
    local maxW = 100
    for i, e in ipairs(entries) do
        local row = GetRow(i)
        row.target = e.frame
        row.nameStr = e.name
        row.icon:SetTexture(e.icon)
        local tc = e.tc
        if tc and #tc == 8 then
            row.icon:SetTexCoord(tc[1], tc[2], tc[3], tc[4], tc[5], tc[6], tc[7], tc[8])
        elseif tc and #tc == 4 then
            row.icon:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
        else
            row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        end
        row.text:SetText(e.name)
        local w = row.text:GetStringWidth() + ICON + 24
        if w > maxW then maxW = w end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", menu, "TOPLEFT", 6, -6 - (i - 1) * ROW_H)
        row:SetPoint("RIGHT", menu, "RIGHT", -6, 0)
        row:Show()
    end
    for i = #entries + 1, #rows do rows[i]:Hide() end

    if #entries == 0 then
        if not menu.empty then
            menu.empty = menu:CreateFontString(nil, "OVERLAY", "GameFontDisable")
            menu.empty:SetPoint("CENTER")
            menu.empty:SetText("No minimap buttons found")
        end
        menu.empty:Show()
        menu:SetSize(170, 40)
    else
        if menu.empty then menu.empty:Hide() end
        menu:SetSize(maxW + 12, #entries * ROW_H + 12)
    end
end

----------------------------------------------------------------------
-- Launcher button on the minimap
----------------------------------------------------------------------
local BASE_SIZE = 30
local settings   -- settings popup (Ctrl+Alt+Shift + click), created in CreateUI

local function Atan2(y, x)
    if math.atan2 then return math.atan2(y, x) end
    if x > 0 then return math.atan(y / x) end
    if x < 0 then return math.atan(y / x) + (y >= 0 and math.pi or -math.pi) end
    if y > 0 then return math.pi / 2 end
    if y < 0 then return -math.pi / 2 end
    return 0
end

local function EdgeRadius() return (Minimap:GetWidth() or 140) / 2 + 4 end

local function UpdateLauncherPos()
    launcher:ClearAllPoints()
    if DB.snap then
        -- snapped to the minimap's circular edge (like version 1.3)
        local a = math.rad(DB.angle or 200)
        local r = EdgeRadius()
        launcher:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
        return
    end
    if not DB.x or not DB.y then
        -- first run: start on the minimap's edge at the saved angle
        local a = math.rad(DB.angle or 200)
        local r = EdgeRadius()
        DB.x, DB.y = math.cos(a) * r, math.sin(a) * r
    end
    launcher:SetPoint("CENTER", Minimap, "CENTER", DB.x, DB.y)
end

-- switch between "snap to the minimap edge" and "free" without the button jumping
local function SetSnap(on)
    on = on and true or false
    if on and not DB.snap then
        if DB.x and DB.y then DB.angle = math.deg(Atan2(DB.y, DB.x)) end
    elseif (not on) and DB.snap then
        local a = math.rad(DB.angle or 200)
        local r = EdgeRadius()
        DB.x, DB.y = math.cos(a) * r, math.sin(a) * r
    end
    DB.snap = on
    UpdateLauncherPos()
end

local function ApplyAlpha()
    if not launcher then return end
    local a = DB.alpha or 1
    -- hovering shows the button at full strength, unless Ctrl+Alt is held
    -- (then the real opacity is shown so you can judge the change)
    if launcher:IsMouseOver() and not (IsControlKeyDown() and IsAltKeyDown()) then
        a = 1
    end
    launcher:SetAlpha(a)
end

local function ApplyScale()
    if not launcher then return end
    local sc = DB.scale or 1
    launcher:SetSize(BASE_SIZE * sc, BASE_SIZE * sc)
end

local ICON_PATH = {
    circle = "Interface\\AddOns\\MinimapButtonStash\\icon",
    square = "Interface\\AddOns\\MinimapButtonStash\\icon_square",
}

-- circle (round badge) or square (rounded square)
local function ApplyShape()
    if not launcher or not launcher.iconTex then return end
    local shape = (DB.shape == "square") and "square" or "circle"
    launcher.iconTex:SetTexture(ICON_PATH[shape])
    if shape == "square" then
        launcher:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    else
        launcher:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    end
end

-- short, colour-coded hover help: one coloured key combo per feature
local KEY_MOVE, KEY_OPACITY, KEY_SETTINGS = "|cff55ee99", "|cff66ccff", "|cffffaa33"

-- a little flavour at the bottom of the tooltip (a new one each time you hover)
local QUIPS = {
    "Hero, you forgot your map icons. Maybe look in here?",
    "Lost an addon button? Try in here, adventurer.",
    "Your minimap icons are napping in here.",
    "Psst... all the minimap clutter went this way.",
    "All your map icons, safely stashed. You're welcome.",
    "A tidy minimap is a tidy mind, hero.",
    "Looking for an icon? Check the bag.",
    "The icons were rescued from the minimap. You owe them lunch.",
}
pcall(function() if math.randomseed and time then math.randomseed(time()) end end)

local function PickQuip(self)
    local ok, q = pcall(function() return QUIPS[math.random(#QUIPS)] end)
    self.quip = (ok and q) or QUIPS[1]
end

local function ShowLauncherTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Minimap Button Stash", 1, 0.82, 0)
    GameTooltip:AddDoubleLine("Click", "Open list", 1, 1, 1, 0.8, 0.8, 0.8)
    if DB.locked then
        GameTooltip:AddDoubleLine(KEY_MOVE .. "Ctrl+Alt + drag|r", "Locked", 1, 1, 1, 1, 0.4, 0.4)
    else
        GameTooltip:AddDoubleLine(KEY_MOVE .. "Ctrl+Alt + drag|r", "Move", 1, 1, 1, 0.8, 0.8, 0.8)
    end
    GameTooltip:AddDoubleLine(KEY_OPACITY .. "Ctrl+Alt + scroll|r",
        "Opacity " .. math.floor((DB.alpha or 1) * 100 + 0.5) .. "%", 1, 1, 1, 0.8, 0.8, 0.8)
    GameTooltip:AddDoubleLine(KEY_SETTINGS .. "Ctrl+Alt+Shift + click|r", "Settings", 1, 1, 1, 0.8, 0.8, 0.8)
    if not self.quip then PickQuip(self) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(self.quip, 0.95, 0.8, 0.45, true)
    GameTooltip:Show()
end

----------------------------------------------------------------------
-- Popups (button list + settings share one look and one placement rule)
----------------------------------------------------------------------
local function SetColor(tex, r, g, b, a)
    if tex.SetColorTexture then tex:SetColorTexture(r, g, b, a) else tex:SetTexture(r, g, b, a) end
end

local function NewPopup(name)
    -- newer clients (Classic Era / Forever) need the BackdropTemplate mixin for SetBackdrop;
    -- on 3.3.5 BackdropTemplateMixin is nil and the plain frame is used
    local f = CreateFrame("Frame", name, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    f:SetBackdropColor(0, 0, 0, 0.9)
    f:Hide()
    tinsert(UISpecialFrames, name) -- Esc closes it

    -- close when clicking elsewhere
    f:SetScript("OnShow", function(self) self.t = 0 end)
    f:SetScript("OnUpdate", function(self, elapsed)
        self.t = (self.t or 0) + elapsed
        if self.t > 0.3 and not self:IsMouseOver(6, -6, -6, 6)
           and not launcher:IsMouseOver()
           and (IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton")) then
            self:Hide()
        end
    end)
    return f
end

-- open away from the screen edge (same rule for the list and the settings)
local function PlacePopup(f, anchor)
    f:ClearAllPoints()
    local x, y = anchor:GetCenter()
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local vert = (y > sh / 2) and "TOP" or "BOTTOM"
    local horiz = (x > sw / 2) and "RIGHT" or "LEFT"
    local relV = (vert == "TOP") and "BOTTOM" or "TOP"
    f:SetPoint(vert .. horiz, anchor, relV .. horiz, 0, (vert == "TOP") and -2 or 2)
end

local function ToggleMenu(anchor)
    if menu:IsShown() then
        menu:Hide()
    else
        if settings then settings:Hide() end
        BuildMenu()
        PlacePopup(menu, anchor)
        menu:Show()
    end
end

----------------------------------------------------------------------
-- Settings popup
----------------------------------------------------------------------
local function MakeCheck(parent, text, x, y, onClick)
    local cb = CreateFrame("CheckButton", nil, parent)
    cb:SetSize(22, 22)
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    cb:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
    cb:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
    cb:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD")
    cb:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
    cb.text = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cb.text:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    cb.text:SetText(text)
    cb:SetHitRectInsets(0, -(cb.text:GetStringWidth() + 6), 0, 0)
    cb:SetScript("OnClick", onClick)
    return cb
end

local function MakeSlider(parent, label, y, minV, maxV, step, onChange)
    local lbl = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lbl:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, y)
    lbl:SetText(label)
    local val = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    val:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -14, y)

    local sl = CreateFrame("Slider", nil, parent)
    sl:SetOrientation("HORIZONTAL")
    sl:SetSize(192, 16)
    sl:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, y - 16)
    sl:SetMinMaxValues(minV, maxV)
    sl:SetValueStep(step)
    if sl.SetObeyStepOnDrag then sl:SetObeyStepOnDrag(true) end
    local track = sl:CreateTexture(nil, "BACKGROUND")
    SetColor(track, 0.35, 0.35, 0.35, 0.9)
    track:SetHeight(4)
    track:SetPoint("LEFT", sl, "LEFT", 0, 0)
    track:SetPoint("RIGHT", sl, "RIGHT", 0, 0)
    sl:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    local thumb = sl:GetThumbTexture()
    if thumb then thumb:SetSize(20, 20) end
    sl:SetScript("OnValueChanged", function(self, v)
        v = math.floor(v / step + 0.5) * step
        val:SetText(v .. "%")
        if not self.refreshing then onChange(v) end
    end)
    function sl:Refresh(v)
        self.refreshing = true
        self:SetValue(v)
        self.refreshing = false
        val:SetText(v .. "%")
    end
    return sl
end

local function RefreshSettings()
    if not settings then return end
    local sq = (DB.shape == "square")
    settings.circle:SetChecked(not sq)
    settings.square:SetChecked(sq)
    settings.lock:SetChecked(DB.locked and true or false)
    settings.snap:SetChecked(DB.snap and true or false)
    settings.opacity:Refresh(math.floor((DB.alpha or 1) * 100 + 0.5))
    settings.size:Refresh(math.floor((DB.scale or 1) * 100 + 0.5))
end

local function ResetDefaults()
    DB.angle, DB.x, DB.y = 200, nil, nil
    DB.alpha, DB.scale = 1, 1
    UpdateLauncherPos()
    ApplyAlpha()
    ApplyScale()
    RefreshSettings()
end

local function CreateSettings()
    local f = NewPopup("MinimapButtonStashSettings")
    f:SetSize(220, 246)
    settings = f

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -11)
    title:SetText("Minimap Button Stash")

    local shapeLbl = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    shapeLbl:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -38)
    shapeLbl:SetText("Shape")
    f.circle = MakeCheck(f, "Circle", 62, -33, function()
        DB.shape = "circle"; ApplyShape(); RefreshSettings()
    end)
    f.square = MakeCheck(f, "Square", 130, -33, function()
        DB.shape = "square"; ApplyShape(); RefreshSettings()
    end)

    f.lock = MakeCheck(f, "Lock position", 10, -60, function(self)
        DB.locked = self:GetChecked() and true or false
    end)
    f.snap = MakeCheck(f, "Snap to minimap edge", 10, -84, function(self)
        SetSnap(self:GetChecked())
    end)

    f.opacity = MakeSlider(f, "Opacity", -118, 10, 100, 10, function(v)
        DB.alpha = v / 100
        ApplyAlpha()
    end)
    f.size = MakeSlider(f, "Size", -160, 50, 200, 10, function(v)
        DB.scale = v / 100
        ApplyScale()
    end)

    local reset = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    reset:SetSize(120, 22)
    reset:SetPoint("BOTTOM", f, "BOTTOM", 0, 12)
    reset:SetText("Reset defaults")
    reset:SetScript("OnClick", ResetDefaults)
end

local function ToggleSettings(anchor)
    if not settings then return end
    if settings:IsShown() then
        settings:Hide()
    else
        menu:Hide()
        RefreshSettings()
        PlacePopup(settings, anchor)
        settings:Show()
    end
end

----------------------------------------------------------------------
-- Launcher
----------------------------------------------------------------------
local function CreateUI()
    menu = NewPopup("MinimapButtonStashMenu")

    launcher = CreateFrame("Button", "MinimapButtonStashLauncher", Minimap)
    launcher:SetSize(BASE_SIZE, BASE_SIZE)
    launcher:SetFrameStrata("MEDIUM")
    launcher:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    -- left AND right click behave the same (accessibility / inverted mouse buttons)
    launcher:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    launcher:RegisterForDrag("LeftButton")
    launcher:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    -- custom icon (transparent TGA, already has its own gold frame)
    local icon = launcher:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(launcher)
    icon:SetTexture(ICON_PATH.circle)
    launcher.iconTex = icon

    -- size and position first: whatever happens further down, the button stays visible
    ApplyScale()
    UpdateLauncherPos()
    ApplyShape()

    CreateSettings()

    launcher:SetScript("OnClick", function(self)
        if IsControlKeyDown() and IsAltKeyDown() and IsShiftKeyDown() then
            ToggleSettings(self)
        else
            ToggleMenu(self)
        end
    end)

    launcher:SetScript("OnEnter", function(self)
        PickQuip(self)
        ShowLauncherTooltip(self)
        ApplyAlpha()
    end)
    launcher:EnableMouseWheel(true)
    launcher:SetScript("OnMouseWheel", function(self, delta)
        if IsControlKeyDown() and IsAltKeyDown() then
            local a = (DB.alpha or 1) + delta * 0.1
            if a < 0.1 then a = 0.1 elseif a > 1 then a = 1 end
            DB.alpha = math.floor(a * 10 + 0.5) / 10
            ApplyAlpha()
            ShowLauncherTooltip(self)
            if settings:IsShown() then RefreshSettings() end
        end
    end)
    launcher:SetScript("OnLeave", function() GameTooltip:Hide(); ApplyAlpha() end)

    launcher:SetScript("OnDragStart", function(self)
        -- never moves when locked; otherwise only while Ctrl+Alt is held, so a
        -- stray click in combat can never drag the button instead of targeting
        if DB.locked then return end
        if not (IsControlKeyDown() and IsAltKeyDown()) then return end
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local px, py = GetCursorPosition()
            local s = Minimap:GetEffectiveScale()
            local cx, cy = px / s - mx, py / s - my
            if DB.snap then
                DB.angle = math.deg(Atan2(cy, cx))   -- stay on the minimap edge
            else
                DB.x, DB.y = cx, cy                  -- free positioning
            end
            UpdateLauncherPos()
        end)
    end)
    launcher:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)

    ApplyScale()
    UpdateLauncherPos()
    ApplyAlpha()
    ApplyShape()
end

----------------------------------------------------------------------
-- Events / periodic rescan (addons create their buttons at different times)
----------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")

local acc = 0
ev:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        MinimapButtonStashDB = MinimapButtonStashDB or {}
        DB = MinimapButtonStashDB
        DB.angle = DB.angle or 200
        DB.alpha = DB.alpha or 1
        DB.shape = DB.shape or "circle"
        DB.scale = DB.scale or 1
        CreateUI()
    elseif event == "PLAYER_ENTERING_WORLD" then
        acc = 4 -- scan shortly after login
    end
end)
ev:SetScript("OnUpdate", function(self, elapsed)
    if not launcher then return end
    ApplyAlpha()
    acc = acc + elapsed
    if acc >= 5 then
        acc = 0
        Scan()
        if menu and menu:IsShown() then BuildMenu() end
    end
end)

----------------------------------------------------------------------
-- Slash commands
----------------------------------------------------------------------
SLASH_MINIMAPBUTTONSTASH1 = "/mbs"
SlashCmdList["MINIMAPBUTTONSTASH"] = function(msg)
    msg = Lower(msg or "")
    if msg == "show" then
        released = true
        for f in pairs(captured) do f:Show() end
        print("|cff33ff99MBS:|r buttons restored to the minimap (until /reload).")
    elseif msg == "hide" then
        released = false
        for f in pairs(captured) do f:Hide() end
        print("|cff33ff99MBS:|r buttons stashed.")
    elseif msg:sub(1, 5) == "shape" then
        local arg = msg:match("^shape%s+(%a+)")
        if arg == "circle" or arg == "round" then
            DB.shape = "circle"
        elseif arg == "square" then
            DB.shape = "square"
        else
            -- no argument: toggle
            DB.shape = (DB.shape == "square") and "circle" or "square"
        end
        ApplyShape()
        print("|cff33ff99MBS:|r icon shape: " .. DB.shape .. "  (/mbs shape circle | square)")
    elseif msg == "list" then
        Scan()
        for i, e in ipairs(entries) do
            print(i .. ". " .. e.name .. "  (" .. (e.frame:GetName() or "unnamed") .. ")")
        end
    elseif msg == "reset" then
        ResetDefaults()
        print("|cff33ff99MBS:|r launcher position, opacity and size reset.")
    elseif msg == "settings" or msg == "config" then
        ToggleSettings(launcher)
    else
        Scan()
        print("|cff33ff99MBS:|r found " .. #entries .. " button(s). Commands: /mbs show | hide | list | shape | settings | reset")
    end
end
