-- SPDX-License-Identifier: GPL-2.0-only
-- Start-up, events and the slash command.
local _, ns = ...

local events = CreateFrame("Frame")
ns.events = events
local TICK, SAMPLE = 0.2, 1
local sinceTick, sinceSample = 0, 0

local function OnUpdate(_, elapsed)
    sinceTick, sinceSample = sinceTick + elapsed, sinceSample + elapsed
    if sinceTick >= TICK then sinceTick = 0; ns.Display.Tick() end
    if sinceSample >= SAMPLE then sinceSample = 0; ns.RecordSample() end
end

local function SetCombat(on)
    ns.inCombat = on
    events:SetScript("OnUpdate", on and OnUpdate or nil)
end

local function Learn()
    ns.ReadKnown()
    ns.ReadBase()
    ns.Apply()
end

local on = {
    PLAYER_ENTERING_WORLD = function()
        SetCombat(ns.Read(UnitAffectingCombat, "player") == true)
        Learn()
    end,
    PLAYER_REGEN_DISABLED = function()
        SetCombat(true)
        if ns.Display.editing then ns.Display.SetEditing(false) else ns.Display.Refresh() end
    end,
    PLAYER_REGEN_ENABLED = function()
        SetCombat(false)
        Learn()
    end,
    UNIT_SPELLCAST_SUCCEEDED = function(_, _, id)
        if ns.IsSecret(id) then ns.NoteUnknownCast(); return end
        local key = ns.keyOf[id]
        if key ~= "riptide" and key ~= "tide" then return end
        local gap = ns.NoteCast(key)
        if key == "riptide" then ns.RecordRiptide(gap) end
        ns.Display.Refresh()
    end,
    SPELL_UPDATE_COOLDOWN = function() if ns.inCombat then ns.Display.Refresh() end end,
}
for _, name in ipairs({ "SPELLS_CHANGED", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED", "CHARACTER_POINTS_CHANGED" }) do
    on[name] = Learn
end
for _, name in ipairs({ "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_UPDATE_RESTING" }) do
    on[name] = function() ns.Display.Refresh() end
end
for _, name in ipairs({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
    on[name] = function() ns.Apply() end
end

local function Command(text)
    local word = string.lower(string.match(text or "", "^%s*(%S*)") or "")
    if word == "move" then ns.ToggleMove()
    elseif word == "reset" then ns.ResetAll()
    elseif word == "status" then ns.PrintStatus()
    else ns.OpenOptions() end
end

local function Start()
    local _, class = UnitClass("player")
    local _, _, _, build = GetBuildInfo()
    if class ~= "SHAMAN" or build < 16001 or build > 19999 then return end
    RestoCueForeverDB = ns.LoadSettings(RestoCueForeverDB)
    RestoCueForeverLog = ns.LoadLog(RestoCueForeverLog)
    ns.db, ns.log = RestoCueForeverDB, RestoCueForeverLog
    ns.InitOptions()
    SLASH_RESTOCUEFOREVER1 = "/rcf"
    SlashCmdList.RESTOCUEFOREVER = Command
    for name in pairs(on) do
        if name == "UNIT_SPELLCAST_SUCCEEDED" then events:RegisterUnitEvent(name, "player")
        else pcall(events.RegisterEvent, events, name) end
    end
    on.PLAYER_ENTERING_WORLD()
end

events:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then Start() elseif on[event] then on[event](...) end
end)
events:RegisterEvent("PLAYER_LOGIN")
