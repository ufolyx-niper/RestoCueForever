-- SPDX-License-Identifier: GPL-2.0-only
-- Saved settings, guarded reads, known spells.
local _, ns = ...
ns.version = "0.1.2"

ns.defaults = {
    enabled = true, shield = true, riptide = true, tide = true, record = true,
    mana = 70, scale = 100, x = 0, y = -180,
}
ns.bounds = { mana = { 30, 95 }, scale = { 60, 200 }, x = { -4000, 4000 }, y = { -4000, 4000 } }

-- Highest rank first. IDs: WoWSims Forever 5bb3c72, sim/shaman/spell_data_auto_gen.go.
ns.ranks = {
    shield = { 408510 },
    riptide = { 1239243, 1239242, 408521 },
    tide = { 1325256, 17359, 17354, 16190 },
}
ns.keyOf = {}
for key, ids in pairs(ns.ranks) do
    for _, id in ipairs(ids) do ns.keyOf[id] = key end
end

function ns.IsSecret(v) return issecretvalue ~= nil and issecretvalue(v) == true end

-- The value when it can be used in Lua, else nil; and how the read ended:
-- "ok", "secret", "nil", "error" or "missing".
function ns.Read(fn, ...)
    if type(fn) ~= "function" then return nil, "missing" end
    local ok, v = pcall(fn, ...)
    if not ok then return nil, "error" end
    if ns.IsSecret(v) then return nil, "secret" end
    if v == nil then return nil, "nil" end
    return v, "ok"
end

function ns.Valid(key, v)
    local b = ns.bounds[key]
    if v == nil or type(v) ~= type(ns.defaults[key]) then return false end
    return b == nil or (v == v and v >= b[1] and v <= b[2])
end

function ns.LoadSettings(saved)
    local db = type(saved) == "table" and saved or {}
    for key, default in pairs(ns.defaults) do
        if not ns.Valid(key, db[key]) then db[key] = default end
    end
    return db
end

ns.known = {}
function ns.ReadKnown()
    for key, ids in pairs(ns.ranks) do
        ns.known[key] = nil
        for _, id in ipairs(ids) do
            if ns.Read(IsPlayerSpell, id) == true then ns.known[key] = id; break end
        end
    end
end

function ns.Icon(key)
    local id = ns.known[key] or ns.ranks[key][1]
    return ns.Read(C_Spell and C_Spell.GetSpellTexture, id) or 134400
end

function ns.Locked() return InCombatLockdown() == true end

function ns.Say(text) print("|cff5fc9e8" .. ns.T.title .. "|r  " .. text) end
