-- WoWX player frame for the 3.3.5 client. Resource data is provided by class profiles.
if not GamePadX then return end
local GPX = GamePadX
local UnitFrames = {}
GPX.UnitFrames = UnitFrames

function UnitFrames:ApplyPortraitCamera(model)
    if model.SetCamera then pcall(model.SetCamera, model, 0) end
    if model.SetPortraitZoom then pcall(model.SetPortraitZoom, model, 1) end
    if model.SetCamDistanceScale then pcall(model.SetCamDistanceScale, model, 0.65) end
end
function UnitFrames:SetPortraitUnit(model, unit)
    model:SetUnit(unit)
    self:ApplyPortraitCamera(model)
end
function UnitFrames:UpdateChrome()
    local bar=GPX.VisualBar
    local editing=bar and bar.IsEditChromeActive and bar:IsEditChromeActive()
    local r,g,b,a
    if editing then r,g,b,a=0.96,0.8,0.22,0.96 else r,g,b,a=0.22,0.66,0.98,0.9 end
    if self.frame then
        self.frame:SetBackdropBorderColor(r,g,b,a)
        if self.frame.portraitBorder then self.frame.portraitBorder:SetBackdropBorderColor(r,g,b,a) end
    end
    if self.UpdateOtherFrameChrome then self:UpdateOtherFrameChrome(r,g,b,a) end
end

local function inCombat() return InCombatLockdown and InCombatLockdown() end
local function clamp(value, low, high) return math.max(low, math.min(high, value)) end

function UnitFrames:GetConfig()
    GPX.db.ui = GPX.db.ui or {}
    GPX.db.ui.unitFrames = GPX.db.ui.unitFrames or {}
    local cfg = GPX.db.ui.unitFrames
    if cfg.enabled == nil then cfg.enabled = false end
    return cfg
end
function UnitFrames:IsEnabled() return self:GetConfig().enabled == true end
function UnitFrames:IsNativeOathChainEnabled() return self:GetConfig().nativeOathChain ~= false end
function UnitFrames:SetNativeOathChainEnabled(enabled)
    if inCombat() then GPX:Print("Change Oath Chain placement after combat."); return false end
    self:GetConfig().nativeOathChain = enabled and true or false
    self:RefreshVisibility()
    return true
end

-- WoW 3.3.5 servers may expose a custom spell by name but omit its ID in UnitAura.
local function auraInfo(id, filter)
    if not id or not UnitAura then return 0 end
    local wanted = tonumber(id)
    local wantedName = GetSpellInfo and GetSpellInfo(wanted) or nil
    local function scan(which)
        for index = 1, 40 do
            local name, _, _, count, _, duration, expiration, _, _, _, spellID = UnitAura("player", index, which)
            if not name then break end
            if (spellID and tonumber(spellID) == wanted) or (wantedName and name == wantedName) then
                return math.max(1, tonumber(count) or 0), tonumber(duration), tonumber(expiration)
            end
        end
        return 0
    end
    if filter == "HARMFUL_OR_HELPFUL" then
        local first, firstDuration, firstExpiration = scan("HELPFUL")
        local second, secondDuration, secondExpiration = scan("HARMFUL")
        if second > first then return second, secondDuration, secondExpiration end
        return first, firstDuration, firstExpiration
    end
    return scan(filter == "HARMFUL" and "HARMFUL" or "HELPFUL")
end
local function auraCount(id, filter) return (auraInfo(id, filter)) end

function UnitFrames:GetResourceDetails(resource)
    if not resource or (not resource.showCountdown and not resource.modifierAuraID) then return "", false end
    local count, _, expiration = auraInfo(resource.auraID, resource.filter)
    if count <= 0 then return "", false end
    local parts = {}
    local modifier = auraCount(resource.modifierAuraID, resource.filter)
    if modifier > 0 and tonumber(resource.modifierPerStack) then
        parts[#parts + 1] = "+" .. tostring(math.floor(modifier * resource.modifierPerStack + .5)) .. "%"
    end
    local timed = resource.showCountdown and expiration and expiration > 0 and GetTime
    if timed then parts[#parts + 1] = tostring(math.ceil(math.max(0, expiration - GetTime()))) .. "s" end
    return table.concat(parts, "  "), timed and expiration > GetTime() or false
end

function UnitFrames:GetResourceValue(resource)
    if not resource or resource.enabled == false then return nil end
    local maxValue = tonumber(resource.maxValue) or 0
    if maxValue <= 0 then return nil end
    if resource.engineResource then
        local types = { mana = 0, rage = 1, energy = 3, runic_power = 6 }
        local power = types[resource.engineResource]
        if power and UnitPower and UnitPowerMax then
            local maximum = UnitPowerMax("player", power) or 0
            if maximum > 0 then return UnitPower("player", power) or 0, maximum end
        end
        return nil
    end
    local count = auraCount(resource.auraID, resource.filter)
    local value = resource.useCount and count or math.min(count, 1)
    if resource.secondaryAuraID then
        local alternate = auraCount(resource.secondaryAuraID, resource.filter)
        value = math.max(value, resource.useCount and alternate or math.min(alternate, 1))
    end
    if resource.displayType == "fragments" then
        local divider = math.max(1, tonumber(resource.fragmentDivideBy or resource.fragmentCount) or 3)
        value = value + auraCount(resource.fragmentSpellID, resource.filter) / divider
        if auraCount(resource.infusionSpellID, resource.filter) > 0 then value = maxValue end
    end
    return clamp(value, 0, maxValue), maxValue
end

function UnitFrames:CreateFrame()
    if self.frame or inCombat() then return end
    local frame = CreateFrame("Button", "WoWXPlayerFrame", UIParent, "SecureUnitButtonTemplate")
    frame:SetWidth(240); frame:SetHeight(58)
    frame:SetFrameStrata("MEDIUM"); frame:SetClampedToScreen(true)
    frame:EnableMouse(true); frame:SetMovable(true); frame:RegisterForDrag("LeftButton")
    frame:RegisterForClicks("AnyUp"); frame:SetAttribute("unit", "player"); frame:SetAttribute("type1", "target")
    frame:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
    frame:SetBackdropColor(0.04, 0.06, 0.10, 0.38); frame:SetBackdropBorderColor(0.22, 0.66, 0.98, 0.9)
    local portraitBackground = frame:CreateTexture(nil, "BACKGROUND")
    portraitBackground:SetPoint("TOPLEFT", frame, "TOPLEFT", 5, -5)
    portraitBackground:SetWidth(48); portraitBackground:SetHeight(48)
    portraitBackground:SetTexture("Interface\\Tooltips\\UI-Tooltip-Background")
    portraitBackground:SetVertexColor(0.06, 0.09, 0.13, 0.9)
    local portrait = CreateFrame("PlayerModel", nil, frame)
    portrait:SetAllPoints(portraitBackground); portrait:EnableMouse(false)
    pcall(portrait.SetScript, portrait, "OnModelLoaded", function(model) UnitFrames:ApplyPortraitCamera(model) end)
    self:SetPortraitUnit(portrait, "player")
    local portraitBorder = CreateFrame("Frame", nil, frame)
    portraitBorder:SetAllPoints(portraitBackground); portraitBorder:EnableMouse(false)
    portraitBorder:SetFrameLevel(portrait:GetFrameLevel() + 1)
    portraitBorder:SetBackdrop({edgeFile="Interface\\Tooltips\\UI-Tooltip-Border", edgeSize=8})
    portraitBorder:SetBackdropBorderColor(0.22, 0.66, 0.98, 0.9)
    local name = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    name:SetPoint("TOPLEFT", frame, "TOPLEFT", 60, -5); name:SetWidth(174); name:SetJustifyH("LEFT")
    local health = CreateFrame("StatusBar", nil, frame)
    health:SetPoint("TOPLEFT", frame, "TOPLEFT", 60, -22); health:SetWidth(174); health:SetHeight(14)
    health:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar"); health:SetStatusBarColor(0.18, 0.7, 0.25)
    local healthText = health:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    healthText:SetPoint("CENTER", health, "CENTER", 0, 0)
    local power = CreateFrame("StatusBar", nil, frame)
    power:SetPoint("TOPLEFT", frame, "TOPLEFT", 60, -40); power:SetWidth(174); power:SetHeight(10)
    power:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar"); power:SetStatusBarColor(0.18, 0.45, 0.92)
    local powerText = power:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    powerText:SetPoint("CENTER", power, "CENTER", 0, 0)
    local rows = {}
    for rowIndex = 1, 3 do
        local y = -5 - (rowIndex - 1) * 16
        local label = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 8, y); label:SetWidth(86); label:SetJustifyH("LEFT")
        local background = frame:CreateTexture(nil, "BACKGROUND")
        background:SetTexture("Interface\\Buttons\\WHITE8X8")
        background:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 98, y)
        background:SetWidth(138); background:SetHeight(10); background:SetVertexColor(.12,.14,.18,0)
        local bar = CreateFrame("StatusBar", nil, frame)
        bar:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 98, y); bar:SetWidth(138); bar:SetHeight(10)
        bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar"); bar:SetMinMaxValues(0, 1); bar:SetValue(0)
        local pips, backgrounds = {}, {}
        for index = 1, 10 do
            local bg = frame:CreateTexture(nil, "BACKGROUND")
            bg:SetTexture("Interface\\Buttons\\WHITE8X8"); bg:SetVertexColor(.22,.23,.26,0)
            bg:SetWidth(12); bg:SetHeight(10); bg:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 98 + (index - 1) * 14, y)
            local pip = CreateFrame("StatusBar", nil, frame)
            pip:SetWidth(12); pip:SetHeight(10); pip:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 98 + (index - 1) * 14, y)
            pip:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar"); pip:SetMinMaxValues(0, 1); pip:SetValue(0)
            pips[index], backgrounds[index] = pip, bg
        end
        local detail = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        detail:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 116, y); detail:SetWidth(115); detail:SetJustifyH("LEFT")
        rows[rowIndex] = { label=label, detail=detail, background=background, bar=bar, pips=pips, backgrounds=backgrounds }
    end
    frame.nameText, frame.health, frame.healthText, frame.power = name, health, healthText, power
    frame.portrait, frame.portraitBorder, frame.powerText = portrait, portraitBorder, powerText
    frame.resourceRows = rows
    frame.oathIcons = {}
    for index = 1, 3 do
        local icon = CreateFrame("Frame", nil, frame)
        icon:SetWidth(22); icon:SetHeight(22)
        icon:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 98 + (index - 1) * 26, -23)
        local texture = icon:CreateTexture(nil, "ARTWORK")
        texture:SetAllPoints(icon)
        local count = icon:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        count:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -1, 1)
        icon.texture, icon.count = texture, count
        icon:Hide()
        frame.oathIcons[index] = icon
    end
    frame:SetScript("OnUpdate", function(selfFrame, elapsed)
        if not selfFrame.hasTimedResource then return end
        selfFrame.timerElapsed = (selfFrame.timerElapsed or 0) + elapsed
        if selfFrame.timerElapsed >= 0.25 then
            selfFrame.timerElapsed = 0
            UnitFrames:Update()
        end
    end)
    frame:SetScript("OnDragStart", function(selfFrame)
        if not inCombat() and GPX.VisualBar and not GPX.VisualBar:IsLocked() then
            selfFrame:StartMoving(); selfFrame.moving = true
        end
    end)
    frame:SetScript("OnDragStop", function(selfFrame)
        if not selfFrame.moving then return end
        selfFrame.moving = nil; selfFrame:StopMovingOrSizing()
        local point, _, relativePoint, x, y = selfFrame:GetPoint()
        UnitFrames:GetConfig().position = {point=point, relativePoint=relativePoint, x=x, y=y}
    end)
    frame:Hide(); self.frame = frame
    self:UpdateChrome()
    local pos = self:GetConfig().position
    if pos then frame:SetPoint(pos.point or "TOPLEFT", UIParent, pos.relativePoint or "TOPLEFT", pos.x or 30, pos.y or -220)
    else frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 30, -220) end
end

-- CoA already supplies the class-specific chain, including individual Oaths.
-- Anchor it to our player frame without replacing its scripts or saved position.
function UnitFrames:SetNativeOathSuppressed(suppress)
    local native = _G.CoAResourceSegmentBar
    if not native then return end
    if inCombat() and native.IsProtected and native:IsProtected() then self.pendingRefresh = true; return end
    if suppress and not self.oathVisibilityHooked and native.HookScript then
        self.oathVisibilityHooked = true
        native:HookScript("OnShow", function(chain)
            if not UnitFrames.suppressNativeOath then return end
            UnitFrames.nativeOathWasShown = true
            if inCombat() and chain.IsProtected and chain:IsProtected() then
                UnitFrames.pendingRefresh = true
            else
                chain:Hide()
            end
        end)
    end
    self.suppressNativeOath = suppress and true or false
    if suppress then
        if native:IsShown() then self.nativeOathWasShown = true; native:Hide() end
    elseif self.nativeOathWasShown then
        self.nativeOathWasShown = nil
        native:Show()
    end
end

function UnitFrames:UpdateNativeOathChain(wanted)
    if inCombat() then self.pendingRefresh = true; return end
    local native = _G.CoAResourceSegmentBar
    if not wanted or not native or not self.frame then
        if self.attachedOathChain then
            local chain, points = self.attachedOathChain, self.oathChainPoints or {}
            self.attachedOathChain, self.oathChainPoints = nil, nil
            chain:ClearAllPoints()
            for _, point in ipairs(points) do chain:SetPoint(unpack(point)) end
        end
        return
    end
    if self.attachedOathChain == native then
        local _, relative = native:GetPoint(1)
        if relative ~= self.frame then
            native:ClearAllPoints()
            native:SetPoint("TOP", self.frame, "BOTTOM", 0, -36)
        end
        return
    end
    local points = {}
    for index = 1, native:GetNumPoints() do
        points[#points + 1] = { native:GetPoint(index) }
    end
    if #points == 0 then return end
    native:ClearAllPoints()
    -- CoA's visible ornament extends above the segment bar's frame bounds.
    native:SetPoint("TOP", self.frame, "BOTTOM", 0, -36)
    self.attachedOathChain, self.oathChainPoints = native, points
    if hooksecurefunc and not self.oathChainHooked then
        self.oathChainHooked = true
        hooksecurefunc(native, "SetPoint", function(chain)
            if UnitFrames.attachedOathChain ~= chain or UnitFrames.anchoringOathChain then return end
            local _, relative = chain:GetPoint(1)
            if relative == UnitFrames.frame then return end
            if inCombat() and chain.IsProtected and chain:IsProtected() then
                UnitFrames.pendingRefresh = true
                return
            end
            UnitFrames.anchoringOathChain = true
            local ok = pcall(function()
                chain:ClearAllPoints()
                chain:SetPoint("TOP", UnitFrames.frame, "BOTTOM", 0, -36)
            end)
            UnitFrames.anchoringOathChain = false
            if not ok then UnitFrames.pendingRefresh = true end
        end)
    end
end

function UnitFrames:Update()
    local frame = self.frame
    if not frame or not frame:IsShown() then return end
    local level = UnitLevel and UnitLevel("player")
    local levelText = level and (level > 0 and tostring(level) or "??")
    frame.nameText:SetText((levelText and (levelText .. "  ") or "") .. (UnitName("player") or "Player"))
    local maxHealth = math.max(1, UnitHealthMax("player") or 1)
    local health = UnitHealth("player") or 0
    frame.health:SetMinMaxValues(0, maxHealth); frame.health:SetValue(health)
    frame.healthText:SetText(tostring(health) .. " / " .. tostring(maxHealth))
    local maxPower = math.max(1, UnitManaMax("player") or 1)
    local currentPower = UnitMana("player") or 0
    frame.power:SetMinMaxValues(0, maxPower); frame.power:SetValue(currentPower)
    frame.powerText:SetText(tostring(currentPower) .. " / " .. tostring(maxPower))
    local powerType = UnitPowerType and UnitPowerType("player") or 0
    local colours = {[0]={0.18,0.45,0.92},[1]={0.9,0.18,0.18},[2]={1,0.5,0.2},[3]={0.95,0.8,0.15},[6]={0.2,0.8,0.95}}
    local colour = colours[powerType] or colours[0]; frame.power:SetStatusBarColor(colour[1], colour[2], colour[3])
    local profile = GPX:GetActiveClassProfile()
    local detectedClass = GPX.SettingsUI and GPX.SettingsUI.GetDetectedResourceClass and GPX.SettingsUI:GetDetectedResourceClass()
    local isTemplar = profile and profile.classToken == "TEMPLAR" and (not detectedClass or detectedClass == "TEMPLAR")
    local useNativeChain = isTemplar and self:IsNativeOathChainEnabled()
    if (useNativeChain and not self.attachedOathChain) or (not useNativeChain and self.attachedOathChain) then
        self:UpdateNativeOathChain(useNativeChain)
    end
    local suppressNative = isTemplar and not self:IsNativeOathChainEnabled()
    if (self.suppressNativeOath and true or false) ~= (suppressNative and true or false) then
        self:SetNativeOathSuppressed(suppressNative)
    end
    local resources = {}
    for _, resource in ipairs(profile and profile.resources or {}) do
        if not (self.attachedOathChain and resource.id == "templar_oath_chain")
            and resource.enabled ~= false and (resource.displayType == "pips" or resource.displayType == "fragments" or resource.displayType == "bar") then
            resources[#resources + 1] = resource
        end
    end
    frame.hasTimedResource = false
    for rowIndex, row in ipairs(frame.resourceRows) do
        local resource = resources[rowIndex]
        local value, maximum = self:GetResourceValue(resource)
        local isBar = value and resource.displayType == "bar"
        local c = resource and resource.color or {}
        local label = value and tostring(resource.label or resource.id or "Resource") or ""
        local detail, timed = self:GetResourceDetails(resource)
        if resource and resource.id == "templar_oath_chain" and not self.attachedOathChain then
            -- The chain aura counts all Oaths; individual Oath buffs are not
            -- interchangeable and may have different effects.
            local count, _, expiration = auraInfo(resource.auraID, resource.filter)
            if count > 0 then
                detail = tostring(count) .. " Oath" .. (count == 1 and "" or "s")
                timed = resource.showCountdown and expiration and expiration > GetTime() or false
                if timed then detail = detail .. "  " .. tostring(math.ceil(expiration - GetTime())) .. "s" end
            else
                detail, timed = "", false
            end
        end
        if maximum ~= 1 and detail ~= "" then
            local room = math.max(0, 12 - #detail)
            label = room > 0 and (string.sub(label, 1, room) .. " " .. detail) or detail
        end
        row.label:SetText(#label > 13 and (string.sub(label, 1, 11) .. "..") or label)
        row.detail:SetText(maximum == 1 and detail or "")
        frame.hasTimedResource = frame.hasTimedResource or timed
        row.background:SetVertexColor(.12, .14, .18, isBar and .9 or 0)
        row.bar:SetMinMaxValues(0, maximum or 1); row.bar:SetValue(isBar and value or 0)
        row.bar:SetStatusBarColor(c.r or .8, c.g or .75, c.b or .3, isBar and 1 or 0)
        for index, pip in ipairs(row.pips) do
            local visible = value and not isBar and index <= math.min(10, maximum)
            row.backgrounds[index]:SetVertexColor(.22, .23, .26, visible and .9 or 0)
            pip:SetStatusBarColor(c.r or .8, c.g or .75, c.b or .3, visible and 1 or 0)
            pip:SetValue(visible and clamp(value - (index - 1), 0, 1) or 0)
        end
    end
    local oaths = {}
    if isTemplar and not self.attachedOathChain and UnitAura then
        for index = 1, 40 do
            local name, _, icon, count, _, _, _, _, _, _, spellID = UnitAura("player", index, "HELPFUL")
            if not name then break end
            if string.match(name, "^Oath:%s*") then
                oaths[#oaths + 1] = {name=name, icon=icon, count=tonumber(count) or 0, id=tonumber(spellID) or 0}
            end
        end
        table.sort(oaths, function(a, b) if a.id == b.id then return a.name < b.name end return a.id < b.id end)
    end
    for index, icon in ipairs(frame.oathIcons) do
        local oath = oaths[index]
        if oath then
            icon.texture:SetTexture(oath.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            icon.count:SetText(oath.count > 1 and tostring(oath.count) or "")
            icon:Show()
        else
            icon:Hide()
        end
    end
end

function UnitFrames:SetPosition(position)
    if type(position) ~= "table" then return end
    self:GetConfig().position = {point=position.point, relativePoint=position.relativePoint, x=position.x, y=position.y}
    if inCombat() then self.pendingPosition = true; return end
    self.pendingPosition = nil
    if self.frame then
        self.frame:ClearAllPoints()
        self.frame:SetPoint(position.point or "TOPLEFT", UIParent, position.relativePoint or "TOPLEFT", position.x or 30, position.y or -220)
    end
end

function UnitFrames:RefreshVisibility()
    if not GPX.db then return end
    if inCombat() then self.pendingRefresh = true; return end
    self.pendingRefresh = nil
    if self.pendingPosition then self:SetPosition(self:GetConfig().position) end
    local enabled = self:IsEnabled() and GPX.db.enabled
    if enabled then
        local presets = WoWXSystems and WoWXSystems.ResourcePresets
        if presets and presets.UpgradeKnownResources then presets:UpgradeKnownResources(GPX:GetActiveClassProfile()) end
        self:CreateFrame()
        if self.frame then
            self:SetPortraitUnit(self.frame.portrait, "player")
            self.frame:Show()
        end
        if PlayerFrame and PlayerFrame:IsShown() then self.restoreBlizzard = true; PlayerFrame:Hide() end
        self:Update()
    else
        self:SetNativeOathSuppressed(false)
        self:UpdateNativeOathChain(false)
        if self.frame then self.frame:Hide() end
        if self.restoreBlizzard and PlayerFrame then PlayerFrame:Show(); self.restoreBlizzard = nil end
    end
end
function UnitFrames:SetEnabled(enabled)
    if inCombat() then GPX:Print("Change player frame settings after combat."); return false end
    self:GetConfig().enabled = enabled and true or false
    if enabled and GPX.SettingsUI and GPX.SettingsUI.SyncSelectedClassProfileToPlayer then
        if not GPX:GetActiveClassProfileId() then
            GPX.SettingsUI:SyncSelectedClassProfileToPlayer(true)
        else
            local detected = GPX.SettingsUI:GetDetectedResourceClass()
            if detected and detected ~= GPX:GetActiveClassProfileId() then
                GPX:Print("Player frame uses " .. tostring(GPX:GetActiveClassProfileId()) .. "; detected " .. detected .. ". Review Classes if needed.")
            end
        end
    end
    self:RefreshVisibility()
    if self.RefreshOtherFrames then self:RefreshOtherFrames() end
    return true
end

local events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_LEVEL_UP", "UNIT_LEVEL", "UNIT_PORTRAIT_UPDATE", "UNIT_MODEL_CHANGED", "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_MANA", "UNIT_MAXMANA", "UNIT_RAGE", "UNIT_MAXRAGE", "UNIT_ENERGY", "UNIT_MAXENERGY", "UNIT_RUNIC_POWER", "UNIT_MAXRUNIC_POWER", "UNIT_DISPLAYPOWER", "UNIT_AURA"}) do pcall(events.RegisterEvent, events, event) end
events:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_REGEN_ENABLED" then
        UnitFrames:RefreshVisibility()
    elseif unit == "player" or event == "PLAYER_LEVEL_UP" then
        if (event == "UNIT_PORTRAIT_UPDATE" or event == "UNIT_MODEL_CHANGED") and UnitFrames.frame then
            UnitFrames:SetPortraitUnit(UnitFrames.frame.portrait, "player")
        end
        UnitFrames:Update()
    end
end)
