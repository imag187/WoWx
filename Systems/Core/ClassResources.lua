-- Generic class/resource profile storage. This service does not own realm detection or paging.
WoWXSystems = WoWXSystems or {}
local DB = {}
WoWXSystems.GameTypeDB = DB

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

local SPELLDB_SHARE_HEADER = "WOWX_SPELLDB_V1"

local function sortKeys(source)
    local keys = {}
    for key in pairs(source or {}) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    return keys
end

local function escapeField(value)
    local text = tostring(value or "")
    text = string.gsub(text, "\\", "\\\\")
    text = string.gsub(text, "\t", "\\t")
    text = string.gsub(text, "\r", "\\r")
    text = string.gsub(text, "\n", "\\n")
    return text
end

local function unescapeField(value)
    local text = tostring(value or "")
    local out = {}
    local i = 1
    while i <= string.len(text) do
        local char = string.sub(text, i, i)
        if char == "\\" and i < string.len(text) then
            local nxt = string.sub(text, i + 1, i + 1)
            if nxt == "t" then
                out[#out + 1] = "\t"
            elseif nxt == "r" then
                out[#out + 1] = "\r"
            elseif nxt == "n" then
                out[#out + 1] = "\n"
            else
                out[#out + 1] = nxt
            end
            i = i + 2
        else
            out[#out + 1] = char
            i = i + 1
        end
    end
    return table.concat(out, "")
end

local function splitTabFields(line)
    local parts = {}
    local startPos = 1
    while true do
        local tabPos = string.find(line, "\t", startPos, true)
        if not tabPos then
            parts[#parts + 1] = string.sub(line, startPos)
            break
        end
        parts[#parts + 1] = string.sub(line, startPos, tabPos - 1)
        startPos = tabPos + 1
    end
    for i = 1, #parts do
        parts[i] = unescapeField(parts[i])
    end
    return parts
end

local function maybeNumber(value)
    local text = tostring(value or "")
    if text == "" then
        return nil
    end
    return tonumber(text)
end

local function optionalText(value)
    if value == nil or value == "" then return nil end
    return tostring(value)
end

local function optionalBoolean(value)
    if value == "1" then return true end
    if value == "0" then return false end
    return nil
end

local function encodeBoolean(value)
    if value == nil then return "" end
    return value and "1" or "0"
end

local function getDB()
    if not GamePadX or not GamePadX.db then
        return nil
    end
    GamePadX.db.ui = GamePadX.db.ui or {}
    GamePadX.db.ui.gameTypeDB = GamePadX.db.ui.gameTypeDB or {
        mode = "auto",
        manualDescriptor = nil,
        pagerRules = {},
        resourceDefinitions = {},
        classProfiles = nil,
        activeProfileId = nil,
    }
    return GamePadX.db.ui.gameTypeDB
end

local function sameData(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= "table" then return a == b end
    for key, value in pairs(a) do if not sameData(value, b[key]) then return false end end
    for key in pairs(b) do if a[key] == nil then return false end end
    return true
end

local function ensureClassProfileStore()
    local config = getDB()
    if not config then return nil end
    WoWXProfilesDB = WoWXProfilesDB or {}
    WoWXProfilesDB.classResources = WoWXProfilesDB.classResources or {}
    local library = WoWXProfilesDB.classResources
    library.classProfiles = library.classProfiles or {}
    if not config.classLibraryMigrated then
        for id, profile in pairs(type(config.classProfiles) == "table" and config.classProfiles or {}) do
            local existing = library.classProfiles[id]
            if existing == nil then
                library.classProfiles[id] = deepCopy(profile)
            elseif not sameData(existing, profile) then
                -- Different characters can have different old profiles with the same ID.
                -- Keep both rather than choosing one silently.
                local character = (UnitName and UnitName("player")) or "CHARACTER"
                local realm = (GetRealmName and GetRealmName()) or "REALM"
                local suffix = string.upper(tostring(character) .. "_" .. tostring(realm)):gsub("[^%w]", "_")
                local base = tostring(id) .. "_" .. suffix
                local copyId, index = base, 2
                while library.classProfiles[copyId] and not sameData(library.classProfiles[copyId], profile) do
                    copyId = base .. "_" .. index; index = index + 1
                end
                if not library.classProfiles[copyId] then
                    local copy = deepCopy(profile)
                    copy.id = copyId
                    copy.displayName = tostring(copy.displayName or id) .. " (" .. tostring(character) .. ")"
                    library.classProfiles[copyId] = copy
                end
                if config.activeProfileId == id then config.activeProfileId = copyId end
            end
        end
        config.classLibraryMigrated = true
    end
    config.classProfiles = library.classProfiles
    return config
end

function DB:GetClassProfiles()
    local config = ensureClassProfileStore(self)
    if not config then
        return {}
    end
    return config.classProfiles
end

function DB:GetClassProfile(profileId)
    local profiles = self:GetClassProfiles()
    return profiles[tostring(profileId or "")]
end

function DB:SetClassProfile(profileId, profile)
    local config = ensureClassProfileStore(self)
    if not config then
        return false
    end
    local key = tostring(profileId or "")
    if key == "" then
        return false
    end
    config.classProfiles[key] = deepCopy(profile or {})
    config.classProfiles[key].id = key
    config.classProfiles[key].classToken = config.classProfiles[key].classToken or key
    config.classProfiles[key].displayName = config.classProfiles[key].displayName or key
    config.classProfiles[key].resources = config.classProfiles[key].resources or {}
    config.classProfiles[key].reactiveSpells = config.classProfiles[key].reactiveSpells or {}
    return true
end

function DB:EnsureClassProfile(profileId, displayName, classToken)
    local key = string.upper(tostring(profileId or ""))
    if key == "" then
        return false
    end

    local profile = self:GetClassProfile(key)
    if profile then
        return true
    end

    profile = {
        id = key,
        classToken = string.upper(tostring(classToken or key)),
        displayName = tostring(displayName or key),
        lockedResourceIDs = false,
        resources = {},
        reactiveSpells = {},
    }
    return self:SetClassProfile(key, profile)
end

function DB:GetActiveClassProfileId()
    local config = ensureClassProfileStore(self)
    if not config then
        return nil
    end
    return config.activeProfileId
end

function DB:SetActiveClassProfileId(profileId)
    local config = ensureClassProfileStore(self)
    if not config then
        return false
    end
    local key = tostring(profileId or "")
    if key == "" then
        return false
    end
    config.activeProfileId = key
    return true
end

function DB:GetActiveClassProfile()
    local config = ensureClassProfileStore(self)
    if not config then
        return nil
    end
    return config.classProfiles[config.activeProfileId]
end

function DB:SetClassProfileDisplayName(profileId, displayName)
    local profile = self:GetClassProfile(profileId)
    if not profile then
        profile = {
            id = tostring(profileId or ""),
            classToken = tostring(profileId or ""),
            resources = {},
            reactiveSpells = {},
        }
        self:SetClassProfile(profileId, profile)
        profile = self:GetClassProfile(profileId)
    end
    profile.displayName = tostring(displayName or profile.displayName or profile.classToken or profile.id or "Class")
    return true
end

function DB:AddClassProfileReactiveSpell(profileId, spellID)
    local profile = self:GetClassProfile(profileId)
    if not profile then
        return false
    end
    profile.reactiveSpells = profile.reactiveSpells or {}
    local id = tonumber(spellID)
    if not id then
        return false
    end
    for _, entry in ipairs(profile.reactiveSpells) do
        if tonumber(entry.spellID) == id then
            return true
        end
    end
    profile.reactiveSpells[#profile.reactiveSpells + 1] = { spellID = id }
    return true
end

function DB:UpdateClassProfileReactiveSpell(profileId, index, spellID)
    local profile = self:GetClassProfile(profileId)
    if not profile then
        return false
    end
    profile.reactiveSpells = profile.reactiveSpells or {}
    local row = tonumber(index)
    local id = tonumber(spellID)
    if not row or row < 1 or row > #profile.reactiveSpells or not id then
        return false
    end
    profile.reactiveSpells[row].spellID = id
    return true
end

function DB:RemoveClassProfileReactiveSpell(profileId, index)
    local profile = self:GetClassProfile(profileId)
    if not profile then
        return false
    end
    profile.reactiveSpells = profile.reactiveSpells or {}
    local row = tonumber(index)
    if not row or row < 1 or row > #profile.reactiveSpells then
        return false
    end
    table.remove(profile.reactiveSpells, row)
    return true
end

function DB:AddClassProfileResource(profileId, definition)
    local profile = self:GetClassProfile(profileId)
    if not profile then
        return false
    end
    profile.resources = profile.resources or {}
    profile.resources[#profile.resources + 1] = deepCopy(definition or {})
    return true
end

function DB:RemoveClassProfileResource(profileId, index)
    local profile = self:GetClassProfile(profileId)
    if not profile then
        return false
    end
    profile.resources = profile.resources or {}
    local row = tonumber(index)
    if not row or row < 1 or row > #profile.resources then
        return false
    end
    table.remove(profile.resources, row)
    return true
end

function DB:UpdateClassProfileResource(profileId, index, definition)
    local profile = self:GetClassProfile(profileId)
    if not profile then
        return false
    end

    profile.resources = profile.resources or {}
    local row = tonumber(index)
    if not row or row < 1 or row > #profile.resources then
        return false
    end

    local nextValue = deepCopy(definition or {})
    if type(nextValue) ~= "table" then
        return false
    end

    local nextId = tostring(nextValue.id or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if nextId == "" then
        nextValue.id = profile.resources[row].id or (tostring(profile.id or "class") .. "_resource_" .. tostring(row))
    else
        nextValue.id = nextId
    end
    nextValue.label = tostring(nextValue.label or nextValue.id or "Resource"):gsub("^%s+", ""):gsub("%s+$", "")
    nextValue.displayType = tostring(nextValue.displayType or "bar"):gsub("^%s+", ""):gsub("%s+$", "")
    nextValue.sourceType = tostring(nextValue.sourceType or "custom"):gsub("^%s+", ""):gsub("%s+$", "")

    profile.resources[row] = nextValue
    return true
end

function DB:IsSpellReactiveForActiveProfile(spellID)
    local id = tonumber(spellID)
    if not id then
        return false
    end
    local profile = self:GetActiveClassProfile()
    if not profile or type(profile.reactiveSpells) ~= "table" then
        return false
    end
    for _, entry in ipairs(profile.reactiveSpells) do
        if tonumber(entry.spellID) == id then
            return true
        end
    end
    return false
end

function DB:ExportSpellDBText()
    local profiles = self:GetClassProfiles() or {}
    local lines = { SPELLDB_SHARE_HEADER }

    for _, profileId in ipairs(sortKeys(profiles)) do
        local profile = profiles[profileId] or {}
        lines[#lines + 1] = table.concat({
            "profile",
            escapeField(profileId),
            escapeField(profile.classToken or profileId),
            escapeField(profile.displayName or profileId),
            escapeField(profile.icon or ""),
            escapeField(profile.lockedResourceIDs and "1" or "0"),
        }, "\t")

        for _, resource in ipairs(profile.resources or {}) do
            local color = resource.color or {}
            lines[#lines + 1] = table.concat({
                "resource",
                escapeField(profileId),
                escapeField(resource.id or ""),
                escapeField(resource.label or ""),
                escapeField(resource.displayType or ""),
                escapeField(resource.sourceType or ""),
                escapeField(resource.engineResource or ""),
                escapeField(resource.auraID or ""),
                escapeField(resource.secondaryAuraID or ""),
                escapeField(resource.filter or ""),
                escapeField(resource.maxValue or ""),
                escapeField(resource.useCount and "1" or "0"),
                escapeField(resource.fragmentSpellID or ""),
                escapeField(resource.fragmentDivideBy or ""),
                escapeField(resource.infusionSpellID or ""),
                escapeField(color.r or ""),
                escapeField(color.g or ""),
                escapeField(color.b or ""),
                escapeField(resource.unit or ""),
                escapeField(resource.minValue or ""),
                encodeBoolean(resource.enabled),
                encodeBoolean(resource.startsAtZero),
                escapeField(resource.spellID or ""),
                escapeField(resource.resourceSpellID or ""),
                escapeField(resource.fragmentCount or ""),
                escapeField(resource.textureStyle or ""),
                escapeField(resource.pipShape or ""),
                escapeField(resource.gameType or ""),
                escapeField(resource.notes or ""),
                encodeBoolean(resource.showCountdown),
                escapeField(resource.modifierAuraID or ""),
                escapeField(resource.modifierPerStack or ""),
            }, "\t")
        end

        for _, reactive in ipairs(profile.reactiveSpells or {}) do
            lines[#lines + 1] = table.concat({
                "reactive",
                escapeField(profileId),
                escapeField(reactive.spellID or ""),
                escapeField(reactive.label or ""),
            }, "\t")
        end
    end

    local activeId = self:GetActiveClassProfileId()
    if activeId and activeId ~= "" then
        lines[#lines + 1] = table.concat({ "active", escapeField(activeId) }, "\t")
    end

    return table.concat(lines, "\n")
end

function DB:ImportSpellDBText(text, mode)
    local raw = tostring(text or "")
    if raw == "" then
        return false, "No SpellDB text provided."
    end

    local parsedProfiles = {}
    local parsedActiveId = nil
    local started = false

    for line in string.gmatch(raw, "[^\r\n]+") do
        local trimmed = tostring(line or "")
        if not started then
            if trimmed == SPELLDB_SHARE_HEADER then
                started = true
            end
        else
            if trimmed ~= "" then
                local fields = splitTabFields(trimmed)
                local tag = fields[1]

                if tag == "profile" then
                    local profileId = tostring(fields[2] or "")
                    if profileId ~= "" then
                        parsedProfiles[profileId] = parsedProfiles[profileId] or {
                            id = profileId,
                            classToken = profileId,
                            displayName = profileId,
                            lockedResourceIDs = false,
                            resources = {},
                            reactiveSpells = {},
                        }
                        local profile = parsedProfiles[profileId]
                        profile.classToken = tostring(fields[3] or profile.classToken or profileId)
                        profile.displayName = tostring(fields[4] or profile.displayName or profileId)
                        profile.icon = tostring(fields[5] or "")
                        profile.lockedResourceIDs = tostring(fields[6] or "0") == "1"
                    end

                elseif tag == "resource" then
                    local profileId = tostring(fields[2] or "")
                    if profileId ~= "" then
                        parsedProfiles[profileId] = parsedProfiles[profileId] or {
                            id = profileId,
                            classToken = profileId,
                            displayName = profileId,
                            lockedResourceIDs = false,
                            resources = {},
                            reactiveSpells = {},
                        }
                        local resource = {
                            id = tostring(fields[3] or ""),
                            label = tostring(fields[4] or ""),
                            displayType = tostring(fields[5] or ""),
                            sourceType = tostring(fields[6] or ""),
                            engineResource = optionalText(fields[7]),
                            auraID = maybeNumber(fields[8]),
                            secondaryAuraID = maybeNumber(fields[9]),
                            filter = optionalText(fields[10]),
                            maxValue = maybeNumber(fields[11]),
                            useCount = tostring(fields[12] or "0") == "1",
                            fragmentSpellID = maybeNumber(fields[13]),
                            fragmentDivideBy = maybeNumber(fields[14]),
                            infusionSpellID = maybeNumber(fields[15]),
                            unit = optionalText(fields[19]),
                            minValue = maybeNumber(fields[20]),
                            enabled = optionalBoolean(fields[21]),
                            startsAtZero = optionalBoolean(fields[22]),
                            spellID = maybeNumber(fields[23]),
                            resourceSpellID = maybeNumber(fields[24]),
                            fragmentCount = maybeNumber(fields[25]),
                            textureStyle = optionalText(fields[26]),
                            pipShape = optionalText(fields[27]),
                            gameType = optionalText(fields[28]),
                            notes = optionalText(fields[29]),
                            showCountdown = optionalBoolean(fields[30]),
                            modifierAuraID = maybeNumber(fields[31]),
                            modifierPerStack = maybeNumber(fields[32]),
                        }
                        local r = maybeNumber(fields[16])
                        local g = maybeNumber(fields[17])
                        local b = maybeNumber(fields[18])
                        if r or g or b then
                            resource.color = {
                                r = r or 1,
                                g = g or 1,
                                b = b or 1,
                            }
                        end
                        parsedProfiles[profileId].resources[#parsedProfiles[profileId].resources + 1] = resource
                    end

                elseif tag == "reactive" then
                    local profileId = tostring(fields[2] or "")
                    local spellID = maybeNumber(fields[3])
                    if profileId ~= "" and spellID then
                        parsedProfiles[profileId] = parsedProfiles[profileId] or {
                            id = profileId,
                            classToken = profileId,
                            displayName = profileId,
                            lockedResourceIDs = false,
                            resources = {},
                            reactiveSpells = {},
                        }
                        parsedProfiles[profileId].reactiveSpells[#parsedProfiles[profileId].reactiveSpells + 1] = {
                            spellID = spellID,
                            label = tostring(fields[4] or ""),
                        }
                    end

                elseif tag == "active" then
                    parsedActiveId = tostring(fields[2] or "")
                end
            end
        end
    end

    if not started then
        return false, "SpellDB header not found."
    end

    local importedCount = 0
    for _ in pairs(parsedProfiles) do
        importedCount = importedCount + 1
    end
    if importedCount == 0 then
        return false, "No profiles found in SpellDB text."
    end

    local config = ensureClassProfileStore(self)
    if not config then
        return false, "GameTypeDB store unavailable."
    end

    local normalizedMode = tostring(mode or "merge")
    if normalizedMode ~= "replace" then
        normalizedMode = "merge"
    end

    if normalizedMode == "replace" then
        config.classProfiles = {}
        WoWXProfilesDB.classResources.classProfiles = config.classProfiles
    end

    config.classProfiles = config.classProfiles or {}
    for profileId, profile in pairs(parsedProfiles) do
        local existing = config.classProfiles[profileId]
        if normalizedMode == "merge" and existing then
            existing.resources = existing.resources or {}
            existing.reactiveSpells = existing.reactiveSpells or {}
            for _, incoming in ipairs(profile.resources or {}) do
                local matched
                if incoming.id and incoming.id ~= "" then
                    for _, current in ipairs(existing.resources) do
                        if current.id == incoming.id then matched = current; break end
                    end
                end
                if matched then
                    for key, value in pairs(incoming) do matched[key] = deepCopy(value) end
                    if incoming.sourceType == "aura" then matched.engineResource = nil end
                else
                    existing.resources[#existing.resources + 1] = deepCopy(incoming)
                end
            end
            for _, incoming in ipairs(profile.reactiveSpells or {}) do
                local matched
                for _, current in ipairs(existing.reactiveSpells) do
                    if tonumber(current.spellID) == tonumber(incoming.spellID) then matched = current; break end
                end
                if matched then
                    for key, value in pairs(incoming) do matched[key] = deepCopy(value) end
                else
                    existing.reactiveSpells[#existing.reactiveSpells + 1] = deepCopy(incoming)
                end
            end
        else
            config.classProfiles[profileId] = deepCopy(profile)
        end
    end

    if normalizedMode == "replace" and parsedActiveId ~= "" and config.classProfiles[parsedActiveId] then
        config.activeProfileId = parsedActiveId
    elseif config.activeProfileId and not config.classProfiles[config.activeProfileId] then
        config.activeProfileId = nil
    end

    return true, {
        mode = normalizedMode,
        importedProfiles = importedCount,
        activeProfileId = config.activeProfileId,
    }
end
