-- SPDX-License-Identifier: GPL-2.0-only
-- One row with three fixed places: Water Shield, Riptide, Mana Tide Totem.
local _, ns = ...

local SMALL, BIG, GAP, PAD = 40, 56, 8, 10
local WIDTH = SMALL + GAP + BIG + GAP + SMALL
local SIDE = BIG / 2 + GAP + SMALL / 2          -- centre of a small icon from the centre of the row
local GUARDED = "DisableUntrustedLayoutScriptsTemplate"
local ORDER = { "shield", "riptide", "tide" }
local PLACE = { shield = { SMALL, -SIDE }, riptide = { BIG, 0 }, tide = { SMALL, SIDE } }

local D = { health = {} }                       -- health: what works on this client, for /rcf status
ns.Display = D

------------------------------------------------------------------ parts

local function Art(parent, key)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetAllPoints(parent)
    t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    t:SetTexture(ns.Icon(key))
    return t
end

local function Cell(parent, key, template)
    local size, x = PLACE[key][1], PLACE[key][2]
    local f = CreateFrame("Frame", nil, parent, template)
    f:SetSize(size, size)
    f:SetPoint("CENTER", parent, "CENTER", x, 0)
    return f
end

-- The game's own proc glow; a plain gold edge where its template is missing.
local function Glow(parent, size)
    local ok = pcall(function()
        local g = CreateFrame("Frame", nil, parent, "ActionButtonSpellAlertTemplate")
        g:Hide()
        g:EnableMouse(false)
        g:SetSize(size * 1.4, size * 1.4)
        g:SetPoint("CENTER", parent, "CENTER", 0, 0)
        g.ProcStartFlipbook:Hide()
        g.ProcAltGlow:Hide()
        g:SetScript("OnShow", function(self) self.ProcLoop:Play() end)
        g:SetScript("OnHide", function(self) self.ProcLoop:Stop() end)
        g:Show()
    end)
    if ok then return end
    local edge = parent:CreateTexture(nil, "BACKGROUND")
    edge:SetColorTexture(1, 0.78, 0.2, 1)
    edge:SetPoint("TOPLEFT", parent, "TOPLEFT", -3, 3)
    edge:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 3, -3)
end

------------------------------------------------------------------ Water Shield

-- Two separate aura containers on the same spot, so that a fault in one cannot take the other with it. Nothing is read back.
-- Missing: the container holds one empty button. It is 61 px wide while the shield is up and 1 px while it is missing; the
-- glowing icon behind the clip frame at its right edge is then in view.
-- Present: the button carries the icon and the number of globes.
-- Both cells are hidden while they are built and shown afterwards: the container takes up its events when it is shown.
local W, H = SMALL + 2 * PAD + 1, SMALL + 2 * PAD

local function ShieldCell(row, level, dress)
    local cell = Cell(row, "shield", GUARDED)
    cell:Hide()
    cell:SetFrameLevel(row:GetFrameLevel() + level)
    local box = CreateFrame("AuraContainer", nil, cell, "CustomAuraContainerTemplate")
    box:SetPoint("TOPLEFT", cell, "TOPLEFT", -PAD, PAD)
    box:AddAuraGroup("water-shield", "HELPFUL", {
        candidateFilters = { includeSpellIDs = { [ns.ranks.shield[1]] = true } },
        maxFrameCount = 1,
        layout = { elementWidth = W, elementHeight = H },
        initializeFrame = function(button)
            button:SetSize(W, H)
            button:SetMouseClickEnabled(false)
            button:EnableMouseMotion(false)
            if dress then dress(button) end
        end,
    })
    box:SetUnit("player")
    box:SetEnabled(true)
    cell.box = box
    return cell
end

local function BuildMissing(row)
    local cell = ShieldCell(row, 1)
    local clip = CreateFrame("Frame", nil, cell, GUARDED)
    clip:SetFrameLevel(cell:GetFrameLevel() + 1)
    clip:SetClipsChildren(true)
    clip:SetPoint("TOPLEFT", cell.box, "TOPRIGHT", -1, 0)
    clip:SetPoint("BOTTOMRIGHT", cell, "BOTTOMRIGHT", PAD, -PAD)
    local missing = CreateFrame("Frame", nil, clip, GUARDED)
    missing:SetAllPoints(cell)
    Art(missing, "shield")
    Glow(missing, SMALL)
    return cell
end

local function Globes(button, icon)
    local layer = CreateFrame("Frame", nil, button)
    layer:SetAllPoints(icon)
    local text = layer:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    local path = text:GetFont()
    if path then text:SetFont(path, 18, "OUTLINE") end
    text:SetTextColor(1, 1, 1)
    text:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -1, 1)
    -- Without a formatter the game leaves out a count of 1.
    local options = {}
    pcall(function()
        local f = C_StringUtil.CreateNumericRuleFormatter()
        f:SetBreakpoints({ { threshold = 0, format = "%d", step = 1, rounding = Enum.NumericRuleFormatRounding.Down } })
        options.formatter = f
    end)
    button:SetApplicationCount(text, options)
end

local function BuildPresent(row)
    return ShieldCell(row, 10, function(button)
        local icon = button:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", button, "TOPLEFT", PAD, -PAD)
        icon:SetSize(SMALL, SMALL)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:SetTexture(ns.Icon("shield"))
        if not pcall(Globes, button, icon) then D.health.count = false end      -- the game makes several buttons at once
    end)
end

local function BuildShield(row)
    pcall(C_AddOns.LoadAddOn, "Blizzard_AuraContainer")
    local ok, cell = pcall(BuildMissing, row)
    D.missing, D.health.shield = ok and cell or nil, ok
    D.health.count = true
    ok, cell = pcall(BuildPresent, row)
    D.present = ok and cell or nil
    if not ok then D.health.count = false end
end

-- For the status page: shown or not, and both container widths ("s" when protected).
function D.ShieldProbe()
    local function Width(cell)
        if not cell then return "-" end
        local w, how = ns.Read(cell.box.GetWidth, cell.box)
        return how == "secret" and "s" or type(w) == "number" and tostring(math.floor(w + 0.5)) or "?"
    end
    return (D.health.shieldOn and "on" or "off") .. " " .. Width(D.missing) .. " " .. Width(D.present)
end

------------------------------------------------------------------ Riptide

local function BuildRiptide(row)
    local cell = Cell(row, "riptide")
    cell:Hide()
    cell.art = Art(cell, "riptide")
    local cd = CreateFrame("Cooldown", nil, cell, "CooldownFrameTemplate")
    cd:SetAllPoints(cell)
    cd:SetDrawEdge(false)
    cd:SetDrawBling(false)
    cd:SetHideCountdownNumbers(false)
    cd:SetScript("OnCooldownDone", function() D.Tick() end)
    cell.cd = cd
    pcall(function()
        local text = cd:GetCountdownFontString()
        text:SetFont(text:GetFont(), 24, "OUTLINE")
    end)
    return cell
end

-- The sweep and the grey always come from the same source. When the game refuses either one, both use the addon's own timer
-- for the rest of the session.
local ownTimer = false
local function RiptideState() return ns.CooldownState("riptide", ownTimer) end

local greyCurve
local function Grey(art, state, object)
    if state == "object" then
        local ok = pcall(function()
            if not greyCurve then
                local c = C_CurveUtil.CreateCurve()
                c:SetType(Enum.LuaCurveType.Step)
                c:AddPoint(0, 0)
                c:AddPoint(0.001, 1)
                greyCurve = c
            end
            art:SetDesaturation(object:EvaluateRemainingDuration(greyCurve, 0))     -- may be protected: passed on, not looked at
        end)
        D.health.grey, D.health.greyTry, D.health.greyAt = ok, ok, GetTime()
        if ok then return true end
        ownTimer = true
        return false
    end
    if ownTimer or not (state == "ready" and object) then D.health.grey = false end      -- the game gave nothing to draw from
    art:SetDesaturation(state == "timer" and 1 or 0)
    return true
end

-- Runs on cooldown events and when the source changes, not on every tick, so a running sweep is not restarted.
local function Sweep(cell)
    local cd = cell.cd
    local state, a, b = RiptideState()
    if state == "object" then
        if pcall(cd.SetCooldownFromDurationObject, cd, a) then cell.start, cell.source = nil, state; return end
        ownTimer = true
        state, a, b = RiptideState()
    end
    cell.source = state
    if state == "timer" then
        if cell.start ~= a then cell.start = a; cd:SetCooldown(a, b) end
    else
        cell.start = nil
        cd:Clear()
    end
end

------------------------------------------------------------------ Mana Tide Totem

-- Two nested frames: the outer one is opaque while mana is low, the inner one while the totem is ready. Both must be.
local function BuildTide(row)
    local cell = Cell(row, "tide")
    cell:Hide()
    cell.ready = CreateFrame("Frame", nil, cell)
    cell.ready:SetAllPoints(cell)
    cell.art = Art(cell.ready, "tide")
    Glow(cell.ready, SMALL)
    return cell
end

local manaCurve, manaCurveFor
local function LowMana(cell, limit)
    local now, most = ns.Read(UnitPower, "player", 0), ns.Read(UnitPowerMax, "player", 0)
    if type(now) == "number" and type(most) == "number" and most > 0 then
        cell:SetAlpha(now / most * 100 < limit and 1 or 0)
        return true
    end
    return (pcall(function()
        if manaCurveFor ~= limit then
            local c = C_CurveUtil.CreateColorCurve()
            c:SetType(Enum.LuaCurveType.Step)
            c:AddPoint(0, CreateColor(1, 1, 1, 1))
            c:AddPoint(limit / 100, CreateColor(1, 1, 1, 0))
            manaCurve, manaCurveFor = c, limit
        end
        local _, _, _, alpha = UnitPowerPercent("player", 0, false, manaCurve):GetRGBA()
        cell:SetAlpha(alpha)                    -- may be protected: passed on, not looked at
    end))
end

local function TotemReady(cell)
    local state, object = ns.CooldownState("tide")
    if state == "object" then
        if pcall(function() cell.ready:SetAlphaFromBoolean(object:IsZero(), 1, 0) end) then return end
        state = ns.CooldownState("tide", true)
    end
    cell.ready:SetAlpha(state == "ready" and 1 or 0)
end

------------------------------------------------------------------ the row

local row, mover, pending
local shieldTried = false

local function Place(f)
    local s = ns.db.scale / 100
    local mx = math.max(0, (UIParent:GetWidth() - WIDTH * s) / 2)
    local my = math.max(0, (UIParent:GetHeight() - BIG * s) / 2)
    f:SetScale(s)
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER", math.max(-mx, math.min(mx, ns.db.x)) / s, math.max(-my, math.min(my, ns.db.y)) / s)
end

-- Creation, place and size. Never during combat lockdown: the aura container belongs to the game.
function D.Layout()
    if ns.Locked() then pending = true; return end
    pending = false
    if not row then
        row = CreateFrame("Frame", "RestoCueForeverRow", UIParent)
        row:SetSize(WIDTH, BIG)
        row:EnableMouse(false)
        D.row, D.riptide, D.tide = row, BuildRiptide(row), BuildTide(row)
    end
    if not shieldTried and ns.known.shield then
        shieldTried = true
        BuildShield(row)
        if not D.health.shield then ns.Say(ns.T.stShield .. ": " .. ns.T.no) end
    end
    D.riptide.art:SetTexture(ns.Icon("riptide"))
    D.tide.art:SetTexture(ns.Icon("tide"))
    Place(row)
    if mover and not mover.dragging then Place(mover) end
end
function D.LayoutPending() return pending == true end

local function Wanted(key)
    return ns.db.enabled and ns.db[key] and ns.known[key] ~= nil and not D.editing
        and ns.Read(UnitIsDeadOrGhost, "player") ~= true
end

-- Colours and opacities; cheap enough to repeat a few times a second in combat.
function D.Tick()
    if not row then return end
    if D.riptide:IsShown() then
        local state, object = RiptideState()
        if not Grey(D.riptide.art, state, object) then state, object = RiptideState() end
        if state ~= D.riptide.source then
            Sweep(D.riptide)
            state, object = RiptideState()
            Grey(D.riptide.art, state, object)
        end
    end
    if D.tide:IsShown() then
        D.health.mana = LowMana(D.tide, ns.db.mana)
        if not D.health.mana then D.tide:SetAlpha(0) end
        TotemReady(D.tide)
    end
end

function D.Refresh()
    if not row then return end
    D.riptide:SetShown(Wanted("riptide") and ns.inCombat == true)
    D.tide:SetShown(Wanted("tide") and ns.inCombat == true)
    Sweep(D.riptide)
    D.Tick()
    local quiet = not ns.inCombat and ns.Read(IsResting) == true
    local on = Wanted("shield") and not quiet
    D.health.shieldOn = on
    if D.missing then pcall(D.missing.SetShown, D.missing, on) end
    if D.present then pcall(D.present.SetShown, D.present, on) end
end

------------------------------------------------------------------ moving the row

local function SaveDrag(f)
    f:StopMovingOrSizing()
    f:SetUserPlaced(false)
    f.dragging = false
    local x, y = f:GetCenter()
    local ux, uy = UIParent:GetCenter()
    if not (x and y and ux and uy) then return end
    local s = ns.db.scale / 100
    ns.Set("x", math.floor(x * s - ux + 0.5))
    ns.Set("y", math.floor(y * s - uy + 0.5))
end

-- The three icons as plain pictures, for the settings window and for moving.
function D.Sample(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(WIDTH, BIG)
    local art = {}
    for _, key in ipairs(ORDER) do art[key] = Art(Cell(f, key), key) end
    function f.Update() for key, t in pairs(art) do t:SetTexture(ns.Icon(key)) end end
    return f
end

local function BuildMover()
    local f = D.Sample(UIParent)
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self.dragging = true; self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        if self.dragging then SaveDrag(self) end
    end)
    f:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then D.SetEditing(false) end end)
    local back = f:CreateTexture(nil, "BACKGROUND")
    back:SetColorTexture(0.03, 0.05, 0.07, 0.7)
    back:SetPoint("TOPLEFT", f, "TOPLEFT", -10, 10)
    back:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 10, -42)
    for _, key in ipairs(ORDER) do
        local name = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        name:SetPoint("TOP", f, "BOTTOM", PLACE[key][2], -3)
        name:SetText(ns.T[key])
    end
    local hint = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hint:SetPoint("TOP", f, "BOTTOM", 0, -22)
    hint:SetText(ns.T.hint)
    return f
end

function D.SetEditing(on)
    if on and (ns.Locked() or ns.inCombat) then ns.Say(ns.T.combatBlocked); return false end
    if on and not mover then mover = BuildMover(); D.mover = mover end
    if mover then
        if not on and mover.dragging then SaveDrag(mover) end
        mover.Update()
        mover:SetShown(on)
    end
    ns.ShowMoveBar(on)
    D.editing = on
    D.Layout()
    D.Refresh()
    return true
end
