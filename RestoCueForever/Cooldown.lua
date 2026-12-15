-- SPDX-License-Identifier: GPL-2.0-only
-- Where a spell's cooldown stands. The game's own duration object is preferred: it can be protected in instances, so it is
-- handed to the game for drawing and never compared here. The addon's own timing of the player's casts is the fallback.
local _, ns = ...

local casts = {}     -- key -> start of the fallback timer
local last = {}      -- key -> time of the last own cast, for the record only
local seenReady = {} -- key -> the game said "not on cooldown" since the last own cast
local castAt = {}    -- key -> time of the last cast that was, or may have been, this spell
local base = {}      -- key -> base cooldown in seconds
local SETTLE = 1     -- for this long after a cast, "not on cooldown" may be an old answer

function ns.ReadBase()
    for _, key in ipairs({ "riptide", "tide" }) do
        local id = ns.known[key]
        local ms = id and ns.Read(GetSpellBaseCooldown, id)
        if type(ms) == "number" and ms > 0 then base[key] = ms / 1000 end
    end
end
function ns.BaseCooldown(key) return base[key] end

function ns.NoteCast(key)
    local now, before = GetTime(), last[key]
    casts[key], castAt[key], last[key], seenReady[key] = now, now, now, nil
    if not base[key] then ns.ReadBase() end
    return before and now - before
end
-- A cast whose spell cannot be told may have been any that was ready: what was known about those is void.
function ns.NoteUnknownCast()
    local now = GetTime()
    for _, key in ipairs({ "riptide", "tide" }) do
        local running = casts[key] and base[key] and now < casts[key] + base[key]
        if not running then casts[key], seenReady[key], castAt[key] = nil, nil, now end
    end
end

-- The "on cooldown" mark. It is also true during the global cooldown.
function ns.ActiveMark(id)
    local info, how = ns.Read(C_Spell and C_Spell.GetSpellCooldown, id)
    if type(info) ~= "table" then return nil, how end
    return ns.Read(function() return info.isActive end)
end

function ns.DurationObject(id)
    -- true: without the global cooldown
    return ns.Read(C_Spell and C_Spell.GetSpellCooldownDuration, id, true)
end

-- "ready", true when the game said so | "object", object | "timer", start, duration | "unknown"
function ns.CooldownState(key, skipObject)
    local id, now, cast, at = ns.known[key], GetTime(), casts[key], castAt[key]
    if not id then return "unknown" end
    if ns.ActiveMark(id) == false and not (at and now - at < SETTLE) then
        casts[key], seenReady[key] = nil, true
        return "ready", true
    end
    if not skipObject then
        local object = ns.DurationObject(id)
        if object then return "object", object end
    end
    if cast and base[key] then
        if now < cast + base[key] then return "timer", cast, base[key] end
        return "ready"
    end
    -- The mark is up, which may be the global cooldown alone.
    return seenReady[key] and "ready" or "unknown"
end
