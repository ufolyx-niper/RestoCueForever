-- SPDX-License-Identifier: GPL-2.0-only
-- The settings window, the bar shown while the row is being moved, and the entry in the game's settings list.
local _, ns = ...
local T, W = ns.T, ns.Widgets
local C = W.colours

local WIDTH, HEIGHT, TOP, NAV = 600, 470, 36, 132
local CARD, EDGE = 440, 14               -- width of a card, its distance from the edge of the page
local win, bar
local pages, updates = {}, {}

------------------------------------------------------------------ settings

function ns.Apply()
    ns.Display.Layout()                  -- waits for the end of combat by itself
    ns.Display.Refresh()
end

local function Repaint()
    if win and win:IsShown() then for _, update in ipairs(updates) do update() end end
end

-- The only way a setting is written.
function ns.Set(key, value)
    if not ns.Valid(key, value) then return false end
    ns.db[key] = value
    ns.Apply()
    Repaint()
    return true
end

function ns.ResetAll()
    ns.Display.SetEditing(false)
    for key, default in pairs(ns.defaults) do ns.db[key] = default end
    ns.Apply()
    Repaint()
    ns.Say(T.resetDone)
end

------------------------------------------------------------------ moving the row

function ns.ToggleMove()
    if ns.Display.SetEditing(not ns.Display.editing) and ns.Display.editing and win then win:Hide() end
end

-- Called by the display whenever moving starts or ends, for whatever reason.
function ns.ShowMoveBar(on)
    if on and not bar then
        bar = W.Panel(UIParent, C.window)
        bar:SetSize(236, 42)
        bar:SetPoint("TOP", UIParent, "TOP", 0, -60)
        bar:SetFrameStrata("FULLSCREEN_DIALOG")
        W.Button(bar, T.doneButton, 106, function() ns.Display.SetEditing(false) end):SetPoint("LEFT", bar, "LEFT", 8, 0)
        W.Button(bar, T.settingsButton, 106, function()
            ns.Display.SetEditing(false)
            ns.OpenOptions()
        end):SetPoint("RIGHT", bar, "RIGHT", -8, 0)
        ns.moveBar = bar
    end
    if bar then bar:SetShown(on) end
end

------------------------------------------------------------------ building blocks of a page

local function Card(page, height)
    local f = W.Panel(page, C.card)
    f:SetSize(CARD, height)
    f:SetPoint("TOPLEFT", page, "TOPLEFT", EDGE, -page.y)
    page.y = page.y + height + 10
    return f
end

-- Title and description at the left of a row; room is what the control at the right needs.
local function Describe(row, left, room, title, text)
    local head = W.Text(row, title, C.text, "GameFontHighlight")
    head:SetPoint("TOPLEFT", row, "TOPLEFT", left, -11)
    local body = W.Text(row, text, C.dim)
    body:SetPoint("TOPLEFT", row, "TOPLEFT", left, -31)
    body:SetWidth(CARD - left - room)
end

local function SwitchRow(card, y, height, key, title, text, icon)
    local row = W.Switch(card, CARD, height, function() return ns.db[key] end, function(v) ns.Set(key, v) end)
    row:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -y)
    local left = 14
    if icon then
        local art = row:CreateTexture(nil, "ARTWORK")
        art:SetSize(38, 38)
        art:SetPoint("LEFT", row, "LEFT", 14, 0)
        art:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        updates[#updates + 1] = function() art:SetTexture(ns.Icon(key)) end
        left = 64
    end
    Describe(row, left, 62, title, text)
    updates[#updates + 1] = row.Update
    ns.controls[key] = row
end

local function SliderRow(card, y, key, title)
    local name = W.Text(card, title)
    name:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -y - 10)
    local b = ns.bounds[key]
    local s = W.Slider(card, 230, b[1], b[2], 5, function() return ns.db[key] end, function(v) ns.Set(key, v) end)
    s:SetPoint("TOPLEFT", card, "TOPLEFT", 140, -y - 6)
    updates[#updates + 1] = s.Update
    ns.controls[key] = s
end

local function ButtonRow(card, y, title, text, label, fn)
    local row = CreateFrame("Frame", nil, card)
    row:SetSize(CARD, 66)
    row:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -y)
    Describe(row, 14, 140, title, text)
    local b = W.Button(row, label, 112, fn)
    b:SetPoint("RIGHT", row, "RIGHT", -14, 0)
    return b
end

------------------------------------------------------------------ the pages

local function Cues(page)
    SwitchRow(Card(page, 60), 0, 60, "enabled", T.setEnabled, T.setEnabledTip)
    local shield, riptide, tide = Card(page, 76), Card(page, 76), Card(page, 116)
    SwitchRow(shield, 0, 76, "shield", T.setShield, T.setShieldTip, true)
    SwitchRow(riptide, 0, 76, "riptide", T.setRiptide, T.setRiptideTip, true)
    SwitchRow(tide, 0, 76, "tide", T.setTide, T.setTideTip, true)
    SliderRow(tide, 76, "mana", T.setMana)
    updates[#updates + 1] = function()
        for _, card in ipairs({ shield, riptide, tide }) do card:SetAlpha(ns.db.enabled and 1 or 0.45) end
    end
end

local function Look(page)
    local card = Card(page, 168)
    W.Text(card, T.preview, C.dim):SetPoint("TOPLEFT", card, "TOPLEFT", 14, -12)
    local sample = ns.Display.Sample(card)
    sample:SetPoint("CENTER", card, "CENTER", 0, -8)
    updates[#updates + 1] = function() sample.Update(); sample:SetScale(ns.db.scale / 100) end
    ns.controls.sample = sample
    card = Card(page, 66)
    SliderRow(card, 4, "scale", T.setScale)
    W.Text(card, T.setScaleTip, C.dim):SetPoint("TOPLEFT", card, "TOPLEFT", 14, -42)
    ns.controls.move = ButtonRow(Card(page, 66), 0, T.move, T.moveTip, T.moveButton, ns.ToggleMove)
end

local function Status(page)
    local card = Card(page, 196)
    local rows = {}
    for i = 1, 9 do
        local name, value = W.Text(card, "", C.dim), W.Text(card, "")
        name:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -12 - (i - 1) * 20)
        value:SetPoint("TOPLEFT", card, "TOPLEFT", 190, -12 - (i - 1) * 20)
        rows[i] = { name, value }
    end
    local function Show()
        local lines = ns.StatusLines()
        for i, row in ipairs(rows) do
            local line = lines[i]
            row[1]:SetText(line and line[1] or "")
            row[2]:SetText(line and line[2] or "")
            W.Paint(row[1], line and line[2] == "" and C.warn or C.dim)
            W.Paint(row[2], line and line[3] and C.warn or C.text)
        end
    end
    updates[#updates + 1] = Show
    local since = 0
    page:SetScript("OnUpdate", function(_, elapsed)      -- runs only while this page is in view
        since = since + elapsed
        if since >= 1 then since = 0; Show() end
    end)
    SwitchRow(Card(page, 66), 0, 66, "record", T.setRecord, T.setRecordTip)
    card = Card(page, 132)
    ButtonRow(card, 0, T.print, T.printTip, T.printButton, function() ns.PrintStatus() end)
    local armed, reset = false, nil
    reset = ButtonRow(card, 66, T.reset, T.resetTip, T.resetButton, function()
        if armed then page.Leave(); ns.ResetAll(); return end
        armed = true
        reset.label:SetText(T.resetConfirm)
        W.Paint(reset.label, C.warn)
    end)
    function page.Leave()
        armed = false
        reset.label:SetText(T.resetButton)
        W.Paint(reset.label, C.text)
    end
    ns.controls.reset = reset
end

------------------------------------------------------------------ the window

local function Open(index)
    for i, page in ipairs(pages) do
        if page.Leave then page.Leave() end
        page:SetShown(i == index)
        page.tab.Select(i == index)
    end
    Repaint()
end

local function Build()
    ns.controls = {}
    win = W.Panel(UIParent, C.window, "RestoCueForeverWindow")
    win:Hide()
    win:SetSize(WIDTH, HEIGHT)
    win:SetFrameStrata("DIALOG")
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:SetScript("OnHide", function() for _, page in ipairs(pages) do if page.Leave then page.Leave() end end end)
    UISpecialFrames[#UISpecialFrames + 1] = "RestoCueForeverWindow"      -- Escape closes it

    local nav = W.Flat(win, "ARTWORK", C.nav)
    nav:SetPoint("TOPLEFT", win, "TOPLEFT", 0, -TOP)
    nav:SetSize(NAV, HEIGHT - TOP)
    local top = CreateFrame("Frame", nil, win)
    top:SetPoint("TOPLEFT", win, "TOPLEFT", 0, 0)
    top:SetSize(WIDTH - TOP, TOP)
    top:EnableMouse(true)
    top:RegisterForDrag("LeftButton")
    top:SetScript("OnDragStart", function() win:StartMoving() end)
    top:SetScript("OnDragStop", function() win:StopMovingOrSizing(); win:SetUserPlaced(false) end)
    local title = W.Text(top, T.title, C.text, "GameFontNormal")
    title:SetPoint("LEFT", top, "LEFT", 14, 0)
    W.Text(top, ns.version, C.dim):SetPoint("LEFT", title, "RIGHT", 10, 0)
    local close = W.Button(win, "\195\151", 24, function() win:Hide() end)
    close:SetPoint("TOPRIGHT", win, "TOPRIGHT", -6, -5)

    for i, entry in ipairs({ { T.pageCues, Cues }, { T.pageLook, Look }, { T.pageStatus, Status } }) do
        local page = CreateFrame("Frame", nil, win)
        page:SetPoint("TOPLEFT", win, "TOPLEFT", NAV, -TOP)
        page:SetSize(WIDTH - NAV, HEIGHT - TOP)
        page.y = 12
        page.tab = W.Tab(win, entry[1], NAV - 12, function() Open(i) end)
        page.tab:SetPoint("TOPLEFT", win, "TOPLEFT", 6, -TOP - 12 - (i - 1) * 36)
        pages[i] = page
        entry[2](page)
    end
    ns.window, ns.pages = win, pages
    Open(1)
end

function ns.OpenOptions()
    if ns.Display.editing then ns.Display.SetEditing(false) end
    if not win then Build() end
    win:SetScale(math.min(1, (UIParent:GetWidth() - 24) / WIDTH, (UIParent:GetHeight() - 24) / HEIGHT))
    win:ClearAllPoints()
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    win:Show()
    win:Raise()
    Repaint()
end

-- A page in the game's own list that leads to the window.
function ns.InitOptions()
    local ok, err = pcall(function()
        local panel = CreateFrame("Frame")
        panel:Hide()
        W.Text(panel, T.title, C.text, "GameFontNormalLarge"):SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)
        W.Text(panel, T.launcherText):SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -46)
        W.Button(panel, T.launcherButton, 130, function()
            -- In combat the game does not let an addon close its panel; the window then opens above it.
            if SettingsPanel and SettingsPanel:IsShown() and not ns.Locked() then pcall(HideUIPanel, SettingsPanel) end
            ns.OpenOptions()
        end):SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -74)
        ns.launcher = panel
        Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel, T.title))
    end)
    if not ok then ns.optionsError = err end
end
