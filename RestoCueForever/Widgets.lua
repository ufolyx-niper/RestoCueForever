-- SPDX-License-Identifier: GPL-2.0-only
-- The few controls the settings window needs, drawn from flat colours. A control shows what get() returns whenever its
-- Update() runs and writes only through set(), on a click or a drag.
local _, ns = ...
local W = {}
ns.Widgets = W

W.colours = {
    accent = { 0.20, 0.78, 0.72 }, window = { 0.03, 0.03, 0.04, 0.96 }, nav = { 0.05, 0.05, 0.06, 1 },
    card = { 0.085, 0.09, 0.105, 1 }, button = { 0.15, 0.155, 0.175, 1 }, hover = { 0.21, 0.22, 0.25, 1 },
    track = { 0.02, 0.02, 0.025, 1 }, edge = { 0, 0, 0, 1 }, knob = { 0.90, 0.92, 0.94, 1 }, knobOff = { 0.50, 0.52, 0.56, 1 },
    text = { 0.90, 0.91, 0.93 }, dim = { 0.62, 0.64, 0.68 }, warn = { 0.95, 0.72, 0.30 },
}
local C = W.colours

local function Fill(texture, c, alpha) texture:SetColorTexture(c[1], c[2], c[3], alpha or c[4] or 1) end

local function Flat(frame, layer, c, alpha)
    local t = frame:CreateTexture(nil, layer)
    Fill(t, c, alpha)
    return t
end
W.Flat = Flat

function W.Paint(text, c) text:SetTextColor(c[1], c[2], c[3]) end

function W.Text(parent, text, c, font)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    fs:SetJustifyH("LEFT")
    fs:SetText(text or "")
    W.Paint(fs, c or C.text)
    return fs
end

-- A flat panel with a one pixel black edge behind it.
function W.Panel(parent, c, name)
    local f = CreateFrame("Frame", name, parent)
    local edge = Flat(f, "BACKGROUND", C.edge)
    edge:SetPoint("TOPLEFT", f, "TOPLEFT", -1, 1)
    edge:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 1, -1)
    Flat(f, "BORDER", c):SetAllPoints(f)
    return f
end

function W.Button(parent, text, w, fn)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 26)
    local rim = Flat(b, "BACKGROUND", C.edge)
    rim:SetPoint("TOPLEFT", b, "TOPLEFT", -1, 1)
    rim:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 1, -1)
    local face = Flat(b, "BORDER", C.button)
    face:SetAllPoints(b)
    b.label = W.Text(b, text)
    b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
    b:SetScript("OnEnter", function() Fill(rim, C.accent); Fill(face, C.hover) end)
    b:SetScript("OnLeave", function() Fill(rim, C.edge); Fill(face, C.button) end)
    b:SetScript("OnClick", fn)
    return b
end

-- One entry of the navigation; the chosen one has an accent bar.
function W.Tab(parent, text, w, fn)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 32)
    local back = Flat(b, "BACKGROUND", { 1, 1, 1 }, 0)
    back:SetAllPoints(b)
    local bar = Flat(b, "ARTWORK", C.accent)
    bar:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    bar:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
    bar:SetWidth(3)
    b.label = W.Text(b, text)
    b.label:SetPoint("LEFT", b, "LEFT", 14, 0)
    function b.Select(on)
        b.chosen = on
        bar:SetShown(on)
        Fill(back, { 1, 1, 1 }, on and 0.08 or 0)
        W.Paint(b.label, on and C.text or C.dim)
    end
    b:SetScript("OnEnter", function() if not b.chosen then Fill(back, { 1, 1, 1 }, 0.05) end end)
    b:SetScript("OnLeave", function() if not b.chosen then Fill(back, { 1, 1, 1 }, 0) end end)
    b:SetScript("OnClick", fn)
    return b
end

-- The whole row (w x h) is the click area; the switch sits at its right end.
function W.Switch(parent, w, h, get, set)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    local over = Flat(b, "BACKGROUND", { 1, 1, 1 }, 0)
    over:SetAllPoints(b)
    local track = Flat(b, "ARTWORK", C.track)
    track:SetSize(34, 18)
    track:SetPoint("RIGHT", b, "RIGHT", -14, 0)
    local knob = Flat(b, "OVERLAY", C.knob)
    knob:SetSize(14, 14)
    function b.Update()
        local on = get() == true
        b.on = on
        Fill(track, on and C.accent or C.track)
        Fill(knob, on and C.knob or C.knobOff)
        knob:ClearAllPoints()
        knob:SetPoint(on and "RIGHT" or "LEFT", track, on and "RIGHT" or "LEFT", on and -2 or 2, 0)
    end
    b:SetScript("OnClick", function() set(not b.on); b.Update() end)
    b:SetScript("OnEnter", function() Fill(over, { 1, 1, 1 }, 0.04) end)
    b:SetScript("OnLeave", function() Fill(over, { 1, 1, 1 }, 0) end)
    return b
end

-- A percentage. The number shows the saved value as it is; a drag or the wheel moves it along the steps.
function W.Slider(parent, w, low, high, step, get, set)
    local s = CreateFrame("Slider", nil, parent)
    s:SetSize(w, 20)
    s:SetOrientation("HORIZONTAL")
    s:EnableMouse(true)
    s:EnableMouseWheel(true)
    local track = Flat(s, "BACKGROUND", C.track)
    track:SetPoint("LEFT", s, "LEFT", 0, 0)
    track:SetSize(w, 6)
    local fill = Flat(s, "BORDER", C.accent)
    fill:SetPoint("LEFT", s, "LEFT", 0, 0)
    local thumb = Flat(s, "OVERLAY", C.knob)
    thumb:SetSize(10, 18)
    s:SetThumbTexture(thumb)
    s.value = W.Text(parent, "")
    s.value:SetPoint("LEFT", s, "RIGHT", 12, 0)
    local painting = false
    -- The range comes after the handler's guard: setting it moves the thumb and fires the handler.
    s:SetScript("OnValueChanged", function(_, v) if not painting then s.Change(v) end end)
    function s.Update()
        local v = get()
        painting = true
        s:SetValue(v)
        painting = false
        fill:SetSize(math.max(1, (v - low) / (high - low) * w), 6)
        s.value:SetText(string.format("%g%%", v))
    end
    function s.Change(v)
        v = math.max(low, math.min(high, math.floor(v / step + 0.5) * step))
        if v ~= get() then set(v) end
        s.Update()
    end
    painting = true
    s:SetMinMaxValues(low, high)
    painting = false
    s:SetScript("OnMouseWheel", function(_, delta) s.Change(get() + delta * step) end)
    return s
end
