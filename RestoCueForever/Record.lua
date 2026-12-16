-- SPDX-License-Identifier: GPL-2.0-only
-- What could be read in which kind of place. Counters only: no names, no targets. Nothing here drives a cue.
local _, ns = ...
local T = ns.T
local SCENES = { "world", "party", "raid", "boss" }
local READS = { "qActive", "qObject", "qZero", "qGrey", "qMana", "qShield" }
local RESULTS = { { "ok", "rOk" }, { "secret", "rSecret" }, { "nil", "rNil" }, { "error", "rError" }, { "missing", "rMissing" } }

function ns.LoadLog(saved)
    local log = type(saved) == "table" and saved or {}
    if type(log.counts) ~= "table" then log.counts = {} end
    if type(log.riptideMin) ~= "number" then log.riptideMin = nil end
    return log
end

local function Scene()
    if ns.Read(IsInInstance) ~= true then return "world" end
    local _, kind = IsInInstance()
    if ns.IsSecret(kind) then return "world" end
    if kind == "raid" then
        local query = C_InstanceEncounter and C_InstanceEncounter.IsEncounterInProgress or IsEncounterInProgress
        return ns.Read(query) == true and "boss" or "raid"
    end
    return kind == "party" and "party" or "world"
end

local function Count(scene, name, how)
    local counts = ns.log.counts
    if type(counts[scene]) ~= "table" then counts[scene] = {} end
    local rows = counts[scene]
    if type(rows[name]) ~= "table" then rows[name] = {} end
    rows[name][how] = (tonumber(rows[name][how]) or 0) + 1
end

function ns.RecordSample()
    if not ns.db.record then return end
    local scene, id = Scene(), ns.known.riptide
    local _, mana = ns.Read(UnitPower, "player", 0)
    Count(scene, "qMana", mana)
    local _, shield = ns.Read(C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID, ns.ranks.shield[1])
    Count(scene, "qShield", shield)
    if not id then return end
    local active, how = ns.ActiveMark(id)
    Count(scene, "qActive", how)
    if active == false then return end
    local object, objectHow = ns.DurationObject(id)
    Count(scene, "qObject", objectHow)
    if not object then return end
    local _, zero = ns.Read(function() return object:IsZero() end)
    Count(scene, "qZero", zero)
    local h = ns.Display.health
    if ns.Display.riptide and ns.Display.riptide:IsShown() and h.greyAt and GetTime() - h.greyAt < 0.5 then
        Count(scene, "qGrey", h.greyTry and "ok" or "error")
    end
end

function ns.RecordRiptide(gap)
    if not ns.db.record or not gap or gap < 2 then return end
    if not ns.log.riptideMin or gap < ns.log.riptideMin then ns.log.riptideMin = math.floor(gap * 100 + 0.5) / 100 end
end

-- { name, value, whether it needs attention }
function ns.StatusLines()
    local h, out = ns.Display.health, {}
    local function Add(name, value, warn) out[#out + 1] = { name, value, warn } end
    local function Check(name, v)
        if v == nil then Add(name, T.waiting) else Add(name, v and T.yes or T.no, not v) end
    end
    for _, key in ipairs({ "shield", "riptide", "tide" }) do
        Add(T[key], ns.known[key] and T.learned or T.notLearned, not ns.known[key])
    end
    if h.shield == nil then Add(T.stShield, T.waiting)
    else Add(T.stShield, (h.shield and T.yes or T.no) .. "  [" .. ns.Display.ShieldProbe() .. "]", not h.shield) end
    Check(T.stCount, h.count)
    Check(T.stMana, h.mana)
    Check(T.stCooldown, h.grey)
    local base, least = ns.BaseCooldown("riptide"), ns.log.riptideMin
    Add(T.stMin, (least and least .. " s" or "-") .. "  (" .. T.stBase .. " " .. (base and base .. " s" or "-") .. ")")
    if ns.Read(GetCVar, "countdownForCooldowns") == "0" then Add(T.stNumbers, "", true) end
    return out
end

function ns.PrintStatus()
    ns.Say(T.stVersion .. " " .. ns.version)
    for _, line in ipairs(ns.StatusLines()) do print("  " .. line[1] .. (line[2] ~= "" and ": " or "") .. line[2]) end
    local any = false
    for _, scene in ipairs(SCENES) do
        local rows = ns.log.counts[scene]
        if type(rows) == "table" then
            for _, name in ipairs(READS) do
                if type(rows[name]) == "table" then
                    local parts = {}
                    for _, r in ipairs(RESULTS) do
                        if rows[name][r[1]] then parts[#parts + 1] = T[r[2]] .. " " .. tostring(rows[name][r[1]]) end
                    end
                    any = true
                    print("  " .. T[scene] .. " / " .. T[name] .. ": " .. table.concat(parts, ", "))
                end
            end
        end
    end
    if not any then print("  " .. T.recordEmpty) end
end
