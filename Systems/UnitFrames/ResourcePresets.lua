-- Systems/UnitFrames/ResourcePresets.lua
-- Seed profiles/templates for WoWX resource bars and pips.

WoWXSystems = WoWXSystems or {}

local Presets = {}
WoWXSystems.ResourcePresets = Presets

local function deepCopy(source)
    if type(source) ~= "table" then
        return source
    end
    local copy = {}
    for key, value in pairs(source) do
        copy[deepCopy(key)] = deepCopy(value)
    end
    return setmetatable(copy, getmetatable(source))
end

local presetCatalog = {
    {
        id = "mana_bar",
        label = "Mana Bar",
        category = "engine-bar",
        definition = {
            id = "mana_bar",
            label = "Mana",
            enabled = true,
            displayType = "bar",
            unit = "player",
            engineResource = "mana",
            minValue = 0,
            startsAtZero = true,
            textureStyle = "blue_steel_bar",
            color = { r = 0.18, g = 0.48, b = 1.0 },
        },
    },
    {
        id = "rage_bar",
        label = "Rage Bar",
        category = "engine-bar",
        definition = {
            id = "rage_bar",
            label = "Rage",
            enabled = true,
            displayType = "bar",
            unit = "player",
            engineResource = "rage",
            minValue = 0,
            startsAtZero = true,
            textureStyle = "blue_steel_bar",
            color = { r = 0.88, g = 0.22, b = 0.18 },
        },
    },
    {
        id = "energy_bar",
        label = "Energy Bar",
        category = "engine-bar",
        definition = {
            id = "energy_bar",
            label = "Energy",
            enabled = true,
            displayType = "bar",
            unit = "player",
            engineResource = "energy",
            minValue = 0,
            startsAtZero = true,
            textureStyle = "blue_steel_bar",
            color = { r = 0.98, g = 0.86, b = 0.18 },
        },
    },
    {
        id = "runic_power_bar",
        label = "Runic Power Bar",
        category = "engine-bar",
        definition = {
            id = "runic_power_bar",
            label = "Runic Power",
            enabled = true,
            displayType = "bar",
            unit = "player",
            engineResource = "runic_power",
            minValue = 0,
            startsAtZero = true,
            textureStyle = "blue_steel_bar",
            color = { r = 0.32, g = 0.9, b = 1.0 },
        },
    },
    {
        id = "combo_points_pips",
        label = "Combo Point Pips",
        category = "engine-pips",
        definition = {
            id = "combo_points_pips",
            label = "Combo Points",
            enabled = true,
            displayType = "pips",
            unit = "target",
            engineResource = "combo_points",
            maxValue = 5,
            minValue = 0,
            startsAtZero = true,
            pipShape = "square_glow",
            color = { r = 1.0, g = 0.22, b = 0.4 },
        },
    },
    {
        id = "custom_bar_template",
        label = "Custom Resource Bar Template",
        category = "template",
        definition = {
            id = "custom_bar_template",
            label = "Custom Resource",
            enabled = true,
            displayType = "bar",
            unit = "player",
            engineResource = nil,
            minValue = 0,
            maxValue = 100,
            startsAtZero = true,
            auraID = nil,
            spellID = nil,
            textureStyle = "blue_steel_bar",
            color = { r = 0.2, g = 0.7, b = 1.0 },
        },
    },
    {
        id = "custom_pips_template",
        label = "Custom Pips Template",
        category = "template",
        definition = {
            id = "custom_pips_template",
            label = "Custom Pips",
            enabled = true,
            displayType = "pips",
            unit = "player",
            maxValue = 5,
            minValue = 0,
            startsAtZero = true,
            auraID = nil,
            spellID = nil,
            pipShape = "square_glow",
            color = { r = 0.96, g = 0.8, b = 0.22 },
        },
    },
    {
        id = "custom_fragments_template",
        label = "Custom Fragments Template",
        category = "template",
        definition = {
            id = "custom_fragments_template",
            label = "Custom Fragments",
            enabled = true,
            displayType = "fragments",
            unit = "player",
            maxValue = 5,
            minValue = 0,
            startsAtZero = true,
            auraID = nil,
            spellID = nil,
            fragmentSpellID = nil,
            fragmentCount = 3,
            pipShape = "square_glow",
            color = { r = 0.55, g = 0.84, b = 1.0 },
        },
    },
    {
        id = "reaper_souls_template",
        label = "Reaper Souls Template",
        category = "coa-template",
        definition = {
            id = "reaper_souls_template",
            label = "Souls",
            enabled = true,
            displayType = "fragments",
            unit = "player",
            gameType = "conquest_of_azeroth",
            maxValue = 5,
            minValue = 0,
            startsAtZero = true,
            auraID = nil,
            spellID = nil,
            fragmentSpellID = nil,
            fragmentCount = 3,
            pipShape = "square_glow",
            textureStyle = "blue_steel_glow",
            color = { r = 0.44, g = 0.76, b = 1.0 },
            notes = "Fill in the actual soul and fragment spell/aura IDs from Ascension debug tools.",
        },
    },
}

function Presets:GetCatalog()
    return presetCatalog
end

function Presets:GetPreset(presetId)
    local wanted = tostring(presetId or "")
    for _, preset in ipairs(presetCatalog) do
        if preset.id == wanted then
            return deepCopy(preset)
        end
    end
    return nil
end

function Presets:BuildDefinition(presetId, overrides)
    local preset = self:GetPreset(presetId)
    if not preset then
        return nil
    end
    local definition = deepCopy(preset.definition)
    if type(overrides) == "table" then
        for key, value in pairs(overrides) do
            definition[key] = deepCopy(value)
        end
    end
    return definition
end

-- Historical CoA observations from the WoWX/XPerl work; verify against the current server.
-- These are suggestions, never overwrite a player's existing resource definitions.
local classResources = {
    TEMPLAR = {{id="templar_oath_chain", label="Oath Chain", displayType="pips", maxValue=1, auraID=704576, filter="HELPFUL", showCountdown=true, modifierAuraID=804904, modifierPerStack=5, color={r=.95,g=.76,b=.24}}},
    FLESHWARDEN = {{id="fleshwarden_demonfire", label="Demonfire", displayType="pips", maxValue=6, auraID=500906, filter="HELPFUL", useCount=true, color={r=1,g=.42,b=.08}}},
    DEMONHUNTER = {{id="demonhunter_felfury", label="Felfury", displayType="pips", maxValue=6, auraID=800058, filter="HELPFUL", useCount=true, color={r=.34,g=.92,b=.46}}},
    REAPER = {{id="reaper_souls", label="Souls", displayType="fragments", maxValue=3, auraID=500363, fragmentSpellID=805077, fragmentDivideBy=3, infusionSpellID=803031, filter="HELPFUL", useCount=true, color={r=.3,g=.8,b=1}}},
    PYROMANCER = {{id="pyromancer_embers", label="Embers", displayType="pips", maxValue=5, auraID=807533, filter="HARMFUL_OR_HELPFUL", useCount=true, color={r=1,g=.46,b=.12}}, {id="pyromancer_heat", label="Heat", displayType="bar", maxValue=100, auraID=807389, secondaryAuraID=807309, filter="HARMFUL_OR_HELPFUL", useCount=true, color={r=1,g=.34,b=.08}}},
    NECROMANCER = {{id="necromancer_lifeforce", label="Life Force", displayType="bar", maxValue=100, auraID=525004, filter="HARMFUL", useCount=true, color={r=.32,g=.82,b=.36}}},
    SUNCLERIC = {{id="suncleric_solar", label="Solar Power", displayType="bar", maxValue=20, auraID=500149, filter="HELPFUL", useCount=true, color={r=.98,g=.86,b=.24}}},
    CULTIST = {{id="cultist_insanity", label="Insanity", displayType="bar", maxValue=100, auraID=500706, filter="HARMFUL", useCount=true, color={r=.72,g=.34,b=.92}}},
    STORMBRINGER = {{id="stormbringer_static", label="Static", displayType="bar", maxValue=100, auraID=803102, filter="HARMFUL", useCount=true, color={r=.5,g=.78,b=1}}},
    RANGER = {{id="ranger_advantage", label="Advantage", displayType="pips", maxValue=5, auraID=804329, filter="HARMFUL_OR_HELPFUL", useCount=true, color={r=.22,g=.68,b=.32}}},
}
function Presets:GetClassSuggestions(classToken)
    local results = deepCopy(classResources[tostring(classToken or ""):upper()] or {})
    for _, definition in ipairs(results) do
        definition.enabled = true
        definition.unit = "player"
        definition.sourceType = "aura"
    end
    return results
end

function Presets:UpgradeKnownResources(profile)
    if not profile or profile.classToken ~= "TEMPLAR" then return end
    for _, row in ipairs(profile.resources or {}) do
        if row.id == "templar_oath_chain" and row.auraID == 704576 and row.showCountdown == nil then
            row.showCountdown = true
            row.modifierAuraID = row.modifierAuraID or 804904
            row.modifierPerStack = row.modifierPerStack or 5
        end
    end
end
