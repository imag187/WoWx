if not GamePadX then return end

local GPX = GamePadX
local UI = {}

local function SetFrameShown(frame, shown)
    if shown then
        frame:Show()
    else
        frame:Hide()
    end
end

local function SetFrameEnabled(frame, enabled)
    if enabled then
        frame:Enable()
    else
        frame:Disable()
    end
end

GPX.SettingsUI = UI

local function createBackdrop(frame, borderR, borderG, borderB, borderA)
    frame:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true,
        tileSize = 16,
        edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    frame:SetBackdropColor(0.04, 0.05, 0.08, 0.96)
    frame:SetBackdropBorderColor(borderR or 0.22, borderG or 0.66, borderB or 0.98, borderA or 0.85)
end

local function addHelp(control, title, description)
    control:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 0.82, 0)
        GameTooltip:AddLine(description, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    control:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

local function normalizeKey(key)
    if not key then
        return nil
    end

    local normalized = string.upper(key)
    local aliases = {
        LSHIFT = "SHIFT",
        RSHIFT = "SHIFT",
        LALT = "ALT",
        RALT = "ALT",
        LCTRL = "CTRL",
        RCTRL = "CTRL",
    }
    return aliases[normalized] or normalized
end

local function getActionCommandForField(field)
    local actionSlot = tonumber((field or ""):match("^action(%d+)$") or "")
    if actionSlot and actionSlot >= 1 and actionSlot <= 12 then
        return "ACTIONBUTTON" .. actionSlot
    end
    return nil
end

local function getActionSlotForField(field)
    return tonumber((field or ""):match("^action(%d+)$") or "")
end

local function trimText(value)
    local text = tostring(value or "")
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function toNumberOrNil(value)
    local text = trimText(value)
    if text == "" then
        return nil
    end
    return tonumber(text)
end

local function getAuraStackByID(unit, auraID, filter)
    local id = tonumber(auraID)
    if not UnitAura or not id then
        return 0, nil
    end

    local unitToken = unit or "player"
    local function scan(oneFilter)
        for index = 1, 40 do
            local name, _, icon, count, _, _, _, _, _, _, spellID = UnitAura(unitToken, index, oneFilter)
            if not name then
                break
            end
            if tonumber(spellID) == id then
                local stacks = tonumber(count) or 0
                if stacks < 1 then
                    stacks = 1
                end
                return stacks, icon
            end
        end
        return 0, nil
    end

    local auraFilter = trimText(filter):upper()
    if auraFilter == "HARMFUL_OR_HELPFUL" then
        local helpfulCount, helpfulIcon = scan("HELPFUL")
        local harmfulCount, harmfulIcon = scan("HARMFUL")
        if harmfulCount > helpfulCount then
            return harmfulCount, harmfulIcon
        end
        return helpfulCount, helpfulIcon
    end

    local mode = auraFilter == "HARMFUL" and "HARMFUL" or "HELPFUL"
    return scan(mode)
end

local systemSpecs = {
    { id = "core", label = "Core Runtime", hint = "Required for all WoWX behavior.", locked = true },
    { id = "ui", label = "Control Center UI", hint = "Settings and navigation surfaces.", locked = true },
    { id = "transport", label = "Action Transport", hint = "Click/proxy action execution layer.", locked = true },
    { id = "gamepad", label = "Gamepad Input", hint = "Controller mappings and mouselook tools." },
    { id = "keyboard", label = "Keyboard Input", hint = "Keyboard-focused mapping surfaces." },
    { id = "bags", label = "Bags System", hint = "WoWX bag action button and bag window." },
    { id = "spellgrid", label = "Spell Grid", hint = "Gridbook and spell-ring assignment surfaces." },
    { id = "cues", label = "Combat Cues", hint = "Dispel prompts and unit frame cue overlays." },

}

function UI:GetSystemSpecs()
    return systemSpecs
end

function UI:ApplySystemToggle(systemId, enabled)
    if not GPX or not GPX.SetSystemEnabled then
        return
    end

    local ok = GPX:SetSystemEnabled(systemId, enabled)
    if not ok then
        GPX:Print("Unable to apply system toggle: " .. tostring(systemId))
        return
    end

    if systemId == "core" or systemId == "ui" or systemId == "transport" then
        GPX:Print("System setting saved for " .. tostring(systemId) .. ". Reload recommended for full effect.")
    else
        GPX:Print("System " .. tostring(systemId) .. ": " .. (enabled and "enabled" or "disabled"))
    end

    self:Refresh()
end

function UI:ScheduleBindingRefresh(delaySeconds)
    if not GPX or not GPX.db then
        return
    end

    self.pendingBindingRefreshAt = GetTime() + (delaySeconds or 0.35)

    if self.bindingRefreshTicker then
        return
    end

    self.bindingRefreshTicker = CreateFrame("Frame")
    self.bindingRefreshTicker:SetScript("OnUpdate", function(frame)
        if not UI.pendingBindingRefreshAt then
            frame:SetScript("OnUpdate", nil)
            UI.bindingRefreshTicker = nil
            return
        end

        if GetTime() < UI.pendingBindingRefreshAt then
            return
        end

        UI.pendingBindingRefreshAt = nil
        frame:SetScript("OnUpdate", nil)
        UI.bindingRefreshTicker = nil
        if GPX.db and GPX.db.enabled then
            GPX:ClearBindings(true)
            GPX:ApplyBindings(true)
        end
        if UI.frame and UI.frame:IsShown() then
            UI:Refresh()
        end
    end)
end

function UI:CreateFrame()
    if self.frame then
        return
    end

    local frame = CreateFrame("Frame", "WoWXSettingsFrame", UIParent)
    frame:SetWidth(930)
    frame:SetHeight(720)
    local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
    if screenWidth and screenHeight and screenWidth > 0 and screenHeight > 0 then
        frame:SetScale(math.min(1, screenWidth / 950, screenHeight / 760))
    end
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    frame:SetScript("OnHide", function()
        UI.captureField = nil
        if UI.frame and UI.frame.keyCapture then
            UI.frame.keyCapture:EnableKeyboard(false)
        end
        if GPX.UIMode and GPX.UIMode.activeContext == "settings" then
            GPX.UIMode:Exit()
        end
    end)
    createBackdrop(frame)
    frame:Hide()

    local closeButton = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    closeButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -5, -5)

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", 24, -18)
    title:SetText(GPX.brand .. " Control Center")
    title:SetTextColor(0.95, 0.97, 1.0)

    local subtitle = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    subtitle:SetWidth(600)
    subtitle:SetJustifyH("LEFT")
    subtitle:SetText("Configure your bar, keyboard mappings, controller labels and class resources.")

    local setTab

    local tabProfiles = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    tabProfiles:SetWidth(92)
    tabProfiles:SetHeight(22)
    tabProfiles:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -116)
    tabProfiles:SetText("Profiles")
    tabProfiles:SetScript("OnClick", function()
        if setTab then
            setTab("profiles")
        end
    end)

    local tabGeneral = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    tabGeneral:SetWidth(92)
    tabGeneral:SetHeight(22)
    tabGeneral:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -80)
    tabGeneral:SetText("General")
    tabGeneral:SetScript("OnClick", function()
        if setTab then
            setTab("general")
        end
    end)

    local tabClasses = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    tabClasses:SetWidth(92)
    tabClasses:SetHeight(22)
    tabClasses:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -152)
    tabClasses:SetText("Classes")
    tabClasses:SetScript("OnClick", function()
        if setTab then
            setTab("classes")
        end
    end)

    local tabController = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    tabController:SetWidth(92)
    tabController:SetHeight(22)
    tabController:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -188)
    tabController:SetText("Keybinds")
    tabController:SetScript("OnClick", function()
        if setTab then
            setTab("controller")
        end
    end)

    frame.tabProfiles = tabProfiles
    frame.tabGeneral = tabGeneral
    frame.tabClasses = tabClasses
    frame.tabController = tabController
    frame.navOrder = {}
    local tabUnits = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    tabUnits:SetWidth(92); tabUnits:SetHeight(22)
    tabUnits:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -224)
    tabUnits:SetText("Unit Frames")
    tabUnits:SetScript("OnClick", function() if setTab then setTab("units") end end)
    frame.tabUnits = tabUnits
    local unitPanel = CreateFrame("Frame", nil, frame)
    unitPanel:SetWidth(510); unitPanel:SetHeight(250)
    unitPanel:SetPoint("TOPLEFT", frame, "TOPLEFT", 150, -76)
    createBackdrop(unitPanel, 0.18, 0.3, 0.5, 0.8)
    unitPanel:SetBackdropColor(0.06, 0.08, 0.12, 0.92)
    local unitTitle = unitPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    unitTitle:SetPoint("TOPLEFT", unitPanel, "TOPLEFT", 14, -14)
    unitTitle:SetText("Unit Frames")
    local unitHint = unitPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    unitHint:SetPoint("TOPLEFT", unitPanel, "TOPLEFT", 14, -39)
    unitHint:SetWidth(465); unitHint:SetJustifyH("LEFT")
    unitHint:SetText("Choose which WoWX frames to show. Turn on Layout Edit to drag them; changes to these options require leaving combat.")
    frame.unitButtons = {}
    for index, spec in ipairs({{key="target",label="Target"},{key="targettarget",label="Target of Target"},{key="focus",label="Focus"}}) do
        local button = CreateFrame("Button", nil, unitPanel, "UIPanelButtonTemplate")
        button:SetWidth(180); button:SetHeight(26)
        button:SetPoint("TOPLEFT", unitPanel, "TOPLEFT", 14, -82 - (index-1)*38)
        button.unitKey, button.unitLabel = spec.key, spec.label
        button:SetScript("OnClick", function(selfButton)
            local units=GPX.UnitFrames
            if units and units.SetOtherFrameEnabled then units:SetOtherFrameEnabled(selfButton.unitKey, not units:IsOtherFrameEnabled(selfButton.unitKey)) end
            UI:Refresh()
        end)
        frame.unitButtons[spec.key]=button
        frame.navOrder[#frame.navOrder+1]=button
    end

    local systemsPanel = CreateFrame("Frame", nil, frame)
    systemsPanel:SetWidth(214)
    systemsPanel:SetHeight(540)
    systemsPanel:SetPoint("TOPLEFT", frame, "TOPLEFT", 692, -76)
    createBackdrop(systemsPanel, 0.18, 0.3, 0.5, 0.8)
    systemsPanel:SetBackdropColor(0.06, 0.08, 0.12, 0.92)

    local systemsTitle = systemsPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    systemsTitle:SetPoint("TOPLEFT", systemsPanel, "TOPLEFT", 12, -12)
    systemsTitle:SetText("Systems")

    local systemsHint = systemsPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    systemsHint:SetPoint("TOPLEFT", systemsTitle, "BOTTOMLEFT", 0, -6)
    systemsHint:SetWidth(190)
    systemsHint:SetJustifyH("LEFT")
    systemsHint:SetText("Enable or disable WoWX subsystems. Core/UI/Transport are required and locked.")

    local systemsStatus = systemsPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    systemsStatus:SetPoint("BOTTOMLEFT", systemsPanel, "BOTTOMLEFT", 12, 12)
    systemsStatus:SetWidth(190)
    systemsStatus:SetJustifyH("LEFT")
    systemsStatus:SetText("")

    frame.systemsPanel = systemsPanel
    frame.systemsStatus = systemsStatus
    frame.systemCheckboxes = {}

    local systemTop = -78
    for index, spec in ipairs(self:GetSystemSpecs()) do
        local y = systemTop - ((index - 1) * 48)

        local check = CreateFrame("CheckButton", nil, systemsPanel, "UICheckButtonTemplate")
        check:SetWidth(22)
        check:SetHeight(22)
        check:SetPoint("TOPLEFT", systemsPanel, "TOPLEFT", 10, y)
        check.systemId = spec.id
        check.locked = spec.locked == true

        local label = systemsPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        label:SetPoint("LEFT", check, "RIGHT", 6, 0)
        label:SetText(spec.label)
        check.label = label

        local hint = systemsPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        hint:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -2)
        hint:SetWidth(178)
        hint:SetJustifyH("LEFT")
        hint:SetText(spec.hint or "")
        check.hint = hint

        check:SetScript("OnClick", function(btn)
            UI:ApplySystemToggle(btn.systemId, btn:GetChecked() == 1)
        end)

        frame.systemCheckboxes[spec.id] = check
        frame.navOrder[#frame.navOrder + 1] = check
    end

    local statusPanel = CreateFrame("Frame", nil, frame)
    statusPanel:SetWidth(510)
    statusPanel:SetHeight(226)
    statusPanel:SetPoint("TOPLEFT", frame, "TOPLEFT", 150, -76)
    createBackdrop(statusPanel, 0.18, 0.3, 0.5, 0.8)
    statusPanel:SetBackdropColor(0.07, 0.09, 0.14, 0.92)

    local statusTitle = statusPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    statusTitle:SetPoint("TOPLEFT", statusPanel, "TOPLEFT", 14, -14)
    statusTitle:SetText("Current State")

    local statusText = statusPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    statusText:SetPoint("TOPLEFT", statusTitle, "BOTTOMLEFT", 0, -10)
    statusText:SetWidth(480)
    statusText:SetJustifyH("LEFT")

    local actionPanel = CreateFrame("Frame", nil, frame)
    actionPanel:SetWidth(510)
    actionPanel:SetHeight(286)
    actionPanel:SetPoint("TOPLEFT", statusPanel, "BOTTOMLEFT", 0, -18)
    createBackdrop(actionPanel, 0.18, 0.3, 0.5, 0.8)
    actionPanel:SetBackdropColor(0.06, 0.08, 0.12, 0.92)

    local actionTitle = actionPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    actionTitle:SetPoint("TOPLEFT", actionPanel, "TOPLEFT", 14, -14)
    actionTitle:SetText("Actions")

    local bindingPanel = CreateFrame("Frame", nil, frame)
    bindingPanel:SetWidth(510)
    bindingPanel:SetHeight(180)
    bindingPanel:SetPoint("TOPLEFT", actionPanel, "BOTTOMLEFT", 0, -16)
    createBackdrop(bindingPanel, 0.18, 0.3, 0.5, 0.8)
    bindingPanel:SetBackdropColor(0.06, 0.08, 0.12, 0.92)

    local bindingTitle = bindingPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    bindingTitle:SetPoint("TOPLEFT", bindingPanel, "TOPLEFT", 14, -14)
    bindingTitle:SetText("Current Bindings")

    local bindingScroll = CreateFrame("ScrollFrame", "WoWXBindingSummaryScroll", bindingPanel, "UIPanelScrollFrameTemplate")
    bindingScroll:SetPoint("TOPLEFT", bindingPanel, "TOPLEFT", 14, -38)
    bindingScroll:SetWidth(456)
    bindingScroll:SetHeight(130)
    local bindingContent = CreateFrame("Frame", nil, bindingScroll)
    bindingContent:SetWidth(445)
    bindingContent:SetHeight(400)
    bindingScroll:SetScrollChild(bindingContent)
    local bindingText = bindingContent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bindingText:SetPoint("TOPLEFT", bindingContent, "TOPLEFT", 0, 0)
    bindingText:SetWidth(440)
    bindingText:SetJustifyH("LEFT")

    local utilityPanel = CreateFrame("Frame", nil, frame)
    utilityPanel:SetWidth(510)
    utilityPanel:SetHeight(108)
    utilityPanel:SetPoint("TOPLEFT", frame, "TOPLEFT", 150, -76)
    createBackdrop(utilityPanel, 0.18, 0.3, 0.5, 0.8)
    utilityPanel:SetBackdropColor(0.06, 0.08, 0.12, 0.92)

    local utilityTitle = utilityPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    utilityTitle:SetPoint("TOPLEFT", utilityPanel, "TOPLEFT", 14, -12)
    utilityTitle:SetText("Controller Integration")

    local utilityHint = utilityPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    utilityHint:SetPoint("TOPLEFT", utilityTitle, "BOTTOMLEFT", 0, -6)
    utilityHint:SetWidth(320)
    utilityHint:SetJustifyH("LEFT")
    utilityHint:SetText("Controller tools are optional. Use them to verify AntiMicroX keys and choose label style shown on the WoWX bar.")

    local inputPanel = CreateFrame("Frame", nil, frame)
    inputPanel:SetWidth(510)
    inputPanel:SetHeight(232)
    inputPanel:SetPoint("TOPLEFT", utilityPanel, "BOTTOMLEFT", 0, -14)
    createBackdrop(inputPanel, 0.18, 0.3, 0.5, 0.8)
    inputPanel:SetBackdropColor(0.06, 0.08, 0.12, 0.92)

    local inputTitle = inputPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    inputTitle:SetPoint("TOPLEFT", inputPanel, "TOPLEFT", 14, -12)
    inputTitle:SetText("Input Mapping (Optional Override Capture)")

    local inputHint = inputPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    inputHint:SetPoint("TOPLEFT", inputTitle, "BOTTOMLEFT", 0, -6)
    inputHint:SetWidth(480)
    inputHint:SetJustifyH("LEFT")
    inputHint:SetText("Click a mapping field, then press a key to update WoWX mapping labels and optional session overrides.")

    local profilePanel = CreateFrame("Frame", nil, frame)
    profilePanel:SetWidth(510)
    profilePanel:SetHeight(250)
    profilePanel:SetPoint("TOPLEFT", utilityPanel, "BOTTOMLEFT", 0, -14)
    createBackdrop(profilePanel, 0.18, 0.3, 0.5, 0.8)
    profilePanel:SetBackdropColor(0.06, 0.08, 0.12, 0.92)

    local profileTitle = profilePanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    profileTitle:SetPoint("TOPLEFT", profilePanel, "TOPLEFT", 14, -12)
    profileTitle:SetText("Layout Profiles")

    local profileHint = profilePanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    profileHint:SetPoint("TOPLEFT", profileTitle, "BOTTOMLEFT", 0, -6)
    profileHint:SetWidth(480)
    profileHint:SetJustifyH("LEFT")
    profileHint:SetText("Layout profiles save sizing and placement. Class definitions are shared; each character chooses its own profile.")

    local profileNameLabel = profilePanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    profileNameLabel:SetPoint("TOPLEFT", profileHint, "BOTTOMLEFT", 0, -14)
    profileNameLabel:SetText("Profile Name")

    local profileNameBox = CreateFrame("EditBox", "WoWXSettings_profileNameBox", profilePanel, "InputBoxTemplate")
    profileNameBox:SetWidth(160)
    profileNameBox:SetHeight(20)
    profileNameBox:SetPoint("LEFT", profileNameLabel, "RIGHT", 10, 0)
    profileNameBox:SetAutoFocus(false)
    profileNameBox:SetTextColor(1.0, 0.92, 0.58)
    profileNameBox:SetScript("OnTextChanged", function()
        if UI.frame and UI.frame.profileButtons then UI:RefreshProfilePanel() end
    end)
    local layoutDropdown
    if UIDropDownMenu_Initialize and UIDropDownMenu_CreateInfo then
        layoutDropdown = CreateFrame("Frame", "WoWXLayoutProfileSelector", profilePanel, "UIDropDownMenuTemplate")
        layoutDropdown:SetPoint("LEFT", profileNameBox, "RIGHT", -4, -2)
        UIDropDownMenu_SetWidth(layoutDropdown, 145)
        UIDropDownMenu_Initialize(layoutDropdown, function()
            local bar = GPX.VisualBar
            for _, name in ipairs(bar and bar:GetLayoutProfileNames() or {}) do
                local info = UIDropDownMenu_CreateInfo()
                info.text = name
                info.checked = profileNameBox:GetText() == name
                info.func = function()
                    profileNameBox:SetText(name)
                    UIDropDownMenu_SetText(layoutDropdown, name)
                    UI:RefreshProfilePanel()
                end
                UIDropDownMenu_AddButton(info)
            end
        end)
        UIDropDownMenu_SetText(layoutDropdown, "Choose saved")
    end

    local currentProfileText = profilePanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    currentProfileText:SetPoint("TOPLEFT", profileNameLabel, "BOTTOMLEFT", 0, -14)
    currentProfileText:SetWidth(480)
    currentProfileText:SetHeight(16)
    currentProfileText:SetJustifyH("LEFT")

    local profileClassText = profilePanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    profileClassText:SetPoint("TOPLEFT", currentProfileText, "BOTTOMLEFT", 0, -10)
    profileClassText:SetWidth(480)
    profileClassText:SetHeight(16)
    profileClassText:SetJustifyH("LEFT")

    local profileClassPrev = CreateFrame("Button", nil, profilePanel, "UIPanelButtonTemplate")
    profileClassPrev:SetWidth(64)
    profileClassPrev:SetHeight(22)
    profileClassPrev:SetPoint("TOPLEFT", profileClassText, "BOTTOMLEFT", 0, -6)
    profileClassPrev:SetText("< Prev")

    local profileClassNext = CreateFrame("Button", nil, profilePanel, "UIPanelButtonTemplate")
    profileClassNext:SetWidth(64)
    profileClassNext:SetHeight(22)
    profileClassNext:SetPoint("LEFT", profileClassPrev, "RIGHT", 8, 0)
    profileClassNext:SetText("Next >")

    local profileClassUsePlayer = CreateFrame("Button", nil, profilePanel, "UIPanelButtonTemplate")
    profileClassUsePlayer:SetWidth(96)
    profileClassUsePlayer:SetHeight(22)
    profileClassUsePlayer:SetPoint("LEFT", profileClassNext, "RIGHT", 8, 0)
    profileClassUsePlayer:SetText("Use Player")

    local profileClassOpenClasses = CreateFrame("Button", nil, profilePanel, "UIPanelButtonTemplate")
    profileClassOpenClasses:SetWidth(120)
    profileClassOpenClasses:SetHeight(22)
    profileClassOpenClasses:SetPoint("LEFT", profileClassUsePlayer, "RIGHT", 8, 0)
    profileClassOpenClasses:SetText("Open Classes")

    local profileButtons = {
        { key = "saveProfile", label = "Save", x = 14, y = -186, width = 92 },
        { key = "loadProfile", label = "Load", x = 114, y = -186, width = 92 },
        { key = "newProfile", label = "New From Current", x = 214, y = -186, width = 132 },
        { key = "deleteProfile", label = "Delete", x = 354, y = -186, width = 92 },
    }

    frame.profilePanel = profilePanel
    frame.profileNameBox = profileNameBox
    frame.layoutDropdown = layoutDropdown
    frame.currentProfileText = currentProfileText
    frame.profileClassText = profileClassText
    frame.profileClassPrev = profileClassPrev
    frame.profileClassNext = profileClassNext
    frame.profileClassUsePlayer = profileClassUsePlayer
    frame.profileClassOpenClasses = profileClassOpenClasses
    frame.profileButtons = {}

    local classesPanel = CreateFrame("Frame", nil, frame)
    classesPanel:SetWidth(510)
    classesPanel:SetHeight(1275)
    classesPanel:SetPoint("TOPLEFT", frame, "TOPLEFT", 150, -76)
    createBackdrop(classesPanel, 0.18, 0.3, 0.5, 0.8)
    classesPanel:SetBackdropColor(0.06, 0.08, 0.12, 0.92)

    local classesTitle = classesPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    classesTitle:SetPoint("TOPLEFT", classesPanel, "TOPLEFT", 14, -12)
    classesTitle:SetText("Classes and Resources")

    local classesHint = classesPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    classesHint:SetPoint("TOPLEFT", classesTitle, "BOTTOMLEFT", 0, -6)
    classesHint:SetWidth(480)
    classesHint:SetJustifyH("LEFT")
    classesHint:SetText("Select a class to edit its resources. My Class selects and applies your character's detected class.")

    local classesStateText = classesPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    classesStateText:SetPoint("TOPLEFT", classesHint, "BOTTOMLEFT", 0, -10)
    classesStateText:SetWidth(480)
    classesStateText:SetJustifyH("LEFT")

    local classNameLabel = classesPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    classNameLabel:SetPoint("TOPLEFT", classesStateText, "BOTTOMLEFT", 0, -14)
    classNameLabel:SetText("Display Name")

    local classNameBox = CreateFrame("EditBox", "WoWXSettings_classNameBox", classesPanel, "InputBoxTemplate")
    classNameBox:SetWidth(172)
    classNameBox:SetHeight(20)
    classNameBox:SetPoint("LEFT", classNameLabel, "RIGHT", 10, 0)
    classNameBox:SetAutoFocus(false)
    classNameBox:SetTextColor(1.0, 0.92, 0.58)

    local classSaveName = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    classSaveName:SetWidth(92)
    classSaveName:SetHeight(22)
    classSaveName:SetPoint("LEFT", classNameBox, "RIGHT", 10, 0)
    classSaveName:SetText("Save Name")

    local classPrevProfile = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    classPrevProfile:SetWidth(64)
    classPrevProfile:SetHeight(22)
    classPrevProfile:SetPoint("TOPLEFT", classNameLabel, "BOTTOMLEFT", 0, -10)
    classPrevProfile:SetText("< Prev")

    local classNextProfile = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    classNextProfile:SetWidth(64)
    classNextProfile:SetHeight(22)
    classNextProfile:SetPoint("LEFT", classPrevProfile, "RIGHT", 8, 0)
    classNextProfile:SetText("Next >")

    local classProfileLabel = classesPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    classProfileLabel:SetPoint("LEFT", classNextProfile, "RIGHT", 12, 0)
    classProfileLabel:SetWidth(320)
    classProfileLabel:SetJustifyH("LEFT")

    local classDropdown
    if UIDropDownMenu_Initialize and UIDropDownMenu_CreateInfo then
        classDropdown = CreateFrame("Frame", "WoWXClassProfileSelector", classesPanel, "UIDropDownMenuTemplate")
        -- The 3.3.5 dropdown template extends left of its frame anchor.
        classDropdown:SetPoint("LEFT", classNextProfile, "RIGHT", 28, -2)
        UIDropDownMenu_SetWidth(classDropdown, 175)
        UIDropDownMenu_Initialize(classDropdown, function()
            for _, id in ipairs(UI:GetClassProfileOrder()) do
                local profile = (GPX:GetClassProfiles() or {})[id]
                local info = UIDropDownMenu_CreateInfo()
                info.text = tostring(profile and profile.displayName or id) .. " (" .. id .. ")"
                info.checked = UI:GetSelectedClassProfileId() == id
                info.func = function() UI:SelectClassProfile(id); UI:RefreshProfilePanel() end
                UIDropDownMenu_AddButton(info)
            end
        end)
        classProfileLabel:Hide()
    end

    local classUsePlayerButton = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    classUsePlayerButton:SetWidth(96)
    classUsePlayerButton:SetHeight(22)
    classUsePlayerButton:SetPoint("TOPLEFT", classPrevProfile, "BOTTOMLEFT", 0, -8)
    classUsePlayerButton:SetText("My Class")

    local classNewTokenBox = CreateFrame("EditBox", "WoWXSettings_classNewTokenBox", classesPanel, "InputBoxTemplate")
    classNewTokenBox:SetWidth(120)
    classNewTokenBox:SetHeight(20)
    classNewTokenBox:SetPoint("LEFT", classUsePlayerButton, "RIGHT", 8, 0)
    classNewTokenBox:SetAutoFocus(false)
    classNewTokenBox:SetTextColor(1.0, 0.92, 0.58)
    classNewTokenBox:SetText("")

    local classAddButton = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    classAddButton:SetWidth(88)
    classAddButton:SetHeight(22)
    classAddButton:SetPoint("LEFT", classNewTokenBox, "RIGHT", 8, 0)
    classAddButton:SetText("Add Class")

    local classAddHint = classesPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    classAddHint:SetPoint("LEFT", classAddButton, "RIGHT", 8, 0)
    classAddHint:SetWidth(160)
    classAddHint:SetJustifyH("LEFT")
    classAddHint:SetText("Token")

    local resourcesHeader = classesPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    resourcesHeader:SetPoint("TOPLEFT", classUsePlayerButton, "BOTTOMLEFT", 0, -14)
    resourcesHeader:SetText("Resources")

    local resourcesText = classesPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    resourcesText:SetPoint("TOPLEFT", resourcesHeader, "BOTTOMLEFT", 0, -6)
    resourcesText:SetWidth(236)
    resourcesText:SetJustifyH("LEFT")

    local resourceEditorBorder = CreateFrame("Frame", nil, classesPanel)
    resourceEditorBorder:SetPoint("TOPLEFT", resourcesHeader, "TOPLEFT", 244, 0)
    resourceEditorBorder:SetWidth(236)
    resourceEditorBorder:SetHeight(148)
    createBackdrop(resourceEditorBorder, 0.18, 0.3, 0.5, 0.8)
    resourceEditorBorder:SetBackdropColor(0.05, 0.08, 0.14, 0.9)

    local resourceEditorTitle = resourceEditorBorder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    resourceEditorTitle:SetPoint("TOPLEFT", resourceEditorBorder, "TOPLEFT", 8, -8)
    resourceEditorTitle:SetText("Resource Inspector")

    local resourceIcon = resourceEditorBorder:CreateTexture(nil, "ARTWORK")
    resourceIcon:SetWidth(20)
    resourceIcon:SetHeight(20)
    resourceIcon:SetPoint("TOPLEFT", resourceEditorTitle, "BOTTOMLEFT", 0, -4)
    resourceIcon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    resourceIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local resourcePickText = resourceEditorBorder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    resourcePickText:SetPoint("LEFT", resourceIcon, "RIGHT", 6, 0)
    resourcePickText:SetWidth(132)
    resourcePickText:SetJustifyH("LEFT")

    local resourcePrevButton = CreateFrame("Button", nil, resourceEditorBorder, "UIPanelButtonTemplate")
    resourcePrevButton:SetWidth(28)
    resourcePrevButton:SetHeight(18)
    resourcePrevButton:SetPoint("LEFT", resourcePickText, "RIGHT", 2, 0)
    resourcePrevButton:SetText("<")

    local resourceNextButton = CreateFrame("Button", nil, resourceEditorBorder, "UIPanelButtonTemplate")
    resourceNextButton:SetWidth(28)
    resourceNextButton:SetHeight(18)
    resourceNextButton:SetPoint("LEFT", resourcePrevButton, "RIGHT", 2, 0)
    resourceNextButton:SetText(">")

    local resourceIdBox = CreateFrame("EditBox", "WoWXSettings_resourceIdBox", resourceEditorBorder, "InputBoxTemplate")
    resourceIdBox:SetWidth(108)
    resourceIdBox:SetHeight(18)
    resourceIdBox:SetPoint("TOPLEFT", resourceIcon, "BOTTOMLEFT", 0, -6)
    resourceIdBox:SetAutoFocus(false)

    local resourceAuraBox = CreateFrame("EditBox", "WoWXSettings_resourceAuraBox", resourceEditorBorder, "InputBoxTemplate")
    resourceAuraBox:SetWidth(58)
    resourceAuraBox:SetHeight(18)
    resourceAuraBox:SetPoint("LEFT", resourceIdBox, "RIGHT", 6, 0)
    resourceAuraBox:SetAutoFocus(false)

    local resourceMaxBox = CreateFrame("EditBox", "WoWXSettings_resourceMaxBox", resourceEditorBorder, "InputBoxTemplate")
    resourceMaxBox:SetWidth(38)
    resourceMaxBox:SetHeight(18)
    resourceMaxBox:SetPoint("LEFT", resourceAuraBox, "RIGHT", 6, 0)
    resourceMaxBox:SetAutoFocus(false)

    local resourceFragmentBox = CreateFrame("EditBox", "WoWXSettings_resourceFragmentBox", resourceEditorBorder, "InputBoxTemplate")
    resourceFragmentBox:SetWidth(58)
    resourceFragmentBox:SetHeight(18)
    resourceFragmentBox:SetPoint("TOPLEFT", resourceIdBox, "BOTTOMLEFT", 0, -6)
    resourceFragmentBox:SetAutoFocus(false)

    local resourceInfusionBox = CreateFrame("EditBox", "WoWXSettings_resourceInfusionBox", resourceEditorBorder, "InputBoxTemplate")
    resourceInfusionBox:SetWidth(58)
    resourceInfusionBox:SetHeight(18)
    resourceInfusionBox:SetPoint("LEFT", resourceFragmentBox, "RIGHT", 6, 0)
    resourceInfusionBox:SetAutoFocus(false)

    local resourceDivideBox = CreateFrame("EditBox", "WoWXSettings_resourceDivideBox", resourceEditorBorder, "InputBoxTemplate")
    resourceDivideBox:SetWidth(38)
    resourceDivideBox:SetHeight(18)
    resourceDivideBox:SetPoint("LEFT", resourceInfusionBox, "RIGHT", 6, 0)
    resourceDivideBox:SetAutoFocus(false)

    local resourceUseCountCheck = CreateFrame("CheckButton", nil, resourceEditorBorder, "UICheckButtonTemplate")
    resourceUseCountCheck:SetPoint("TOPLEFT", resourceFragmentBox, "BOTTOMLEFT", -2, -4)
    if resourceUseCountCheck.text then
        resourceUseCountCheck.text:SetText("Count")
    end

    local resourcePipCheck = CreateFrame("CheckButton", nil, resourceEditorBorder, "UICheckButtonTemplate")
    resourcePipCheck:SetPoint("LEFT", resourceUseCountCheck, "RIGHT", 54, 0)
    if resourcePipCheck.text then
        resourcePipCheck.text:SetText("Pips")
    end

    local resourceFragmentsCheck = CreateFrame("CheckButton", nil, resourceEditorBorder, "UICheckButtonTemplate")
    resourceFragmentsCheck:SetPoint("LEFT", resourcePipCheck, "RIGHT", 52, 0)
    if resourceFragmentsCheck.text then
        resourceFragmentsCheck.text:SetText("Fragments")
    end

    local resourceSaveButton = CreateFrame("Button", nil, resourceEditorBorder, "UIPanelButtonTemplate")
    resourceSaveButton:SetWidth(64)
    resourceSaveButton:SetHeight(18)
    resourceSaveButton:SetPoint("TOPRIGHT", resourceEditorBorder, "TOPRIGHT", -8, -8)
    resourceSaveButton:SetText("Save")

    local resourceEditorLegend = resourceEditorBorder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    resourceEditorLegend:SetPoint("TOPLEFT", resourceUseCountCheck, "BOTTOMLEFT", 2, -2)
    resourceEditorLegend:SetWidth(220)
    resourceEditorLegend:SetJustifyH("LEFT")
    resourceEditorLegend:SetText("ID | Aura | Max | Frag | Infuse | /")

    local resourcePreviewText = classesPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    resourcePreviewText:SetPoint("TOPLEFT", resourcesText, "BOTTOMLEFT", 0, -40)
    resourcePreviewText:SetWidth(480)
    resourcePreviewText:SetJustifyH("LEFT")

    local addManaButton = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    addManaButton:SetWidth(74)
    addManaButton:SetHeight(22)
    addManaButton:SetPoint("TOPLEFT", resourcesText, "BOTTOMLEFT", 0, -8)
    addManaButton:SetText("+ Mana")

    local addRageButton = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    addRageButton:SetWidth(74)
    addRageButton:SetHeight(22)
    addRageButton:SetPoint("LEFT", addManaButton, "RIGHT", 6, 0)
    addRageButton:SetText("+ Rage")

    local addEnergyButton = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    addEnergyButton:SetWidth(74)
    addEnergyButton:SetHeight(22)
    addEnergyButton:SetPoint("LEFT", addRageButton, "RIGHT", 6, 0)
    addEnergyButton:SetText("+ Energy")

    local addRunicButton = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    addRunicButton:SetWidth(84)
    addRunicButton:SetHeight(22)
    addRunicButton:SetPoint("LEFT", addEnergyButton, "RIGHT", 6, 0)
    addRunicButton:SetText("+ Runic")

    local removeResourceButton = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    removeResourceButton:SetWidth(110)
    removeResourceButton:SetHeight(22)
    removeResourceButton:SetPoint("LEFT", addRunicButton, "RIGHT", 6, 0)
    removeResourceButton:SetText("Remove Selected")

    local reactivesHeader = classesPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    reactivesHeader:SetPoint("TOPLEFT", resourcePreviewText, "BOTTOMLEFT", 0, -16)
    reactivesHeader:SetText("Reactive Spells")

    local reactiveInput = CreateFrame("EditBox", "WoWXSettings_reactiveInput", classesPanel, "InputBoxTemplate")
    reactiveInput:SetWidth(124)
    reactiveInput:SetHeight(20)
    reactiveInput:SetPoint("TOPLEFT", reactivesHeader, "BOTTOMLEFT", 0, -8)
    reactiveInput:SetAutoFocus(false)
    reactiveInput:SetTextColor(1.0, 0.92, 0.58)

    local reactiveAddButton = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    reactiveAddButton:SetWidth(94)
    reactiveAddButton:SetHeight(22)
    reactiveAddButton:SetPoint("LEFT", reactiveInput, "RIGHT", 8, 0)
    reactiveAddButton:SetText("Add Reactive")

    local reactiveEditHint = classesPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    reactiveEditHint:SetPoint("LEFT", reactiveAddButton, "RIGHT", 10, 0)
    reactiveEditHint:SetWidth(250)
    reactiveEditHint:SetJustifyH("LEFT")
    reactiveEditHint:SetText("")

    local reactiveRows = {}
    for row = 1, 4 do
        local rowFrame = CreateFrame("Frame", nil, classesPanel)
        rowFrame:SetWidth(480)
        rowFrame:SetHeight(24)
        rowFrame:SetPoint("TOPLEFT", reactiveInput, "BOTTOMLEFT", 0, -8 - ((row - 1) * 26))

        local iconButton = CreateFrame("Button", nil, rowFrame)
        iconButton:SetWidth(20)
        iconButton:SetHeight(20)
        iconButton:SetPoint("LEFT", rowFrame, "LEFT", 0, 0)
        local icon = iconButton:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints(iconButton)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        rowFrame.iconButton = iconButton
        rowFrame.icon = icon

        local spellText = rowFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        spellText:SetPoint("LEFT", iconButton, "RIGHT", 8, 0)
        spellText:SetWidth(250)
        spellText:SetJustifyH("LEFT")
        rowFrame.spellText = spellText

        local editButton = CreateFrame("Button", nil, rowFrame, "UIPanelButtonTemplate")
        editButton:SetWidth(54)
        editButton:SetHeight(20)
        editButton:SetPoint("LEFT", spellText, "RIGHT", 6, 0)
        editButton:SetText("Edit")
        rowFrame.editButton = editButton

        local deleteButton = CreateFrame("Button", nil, rowFrame, "UIPanelButtonTemplate")
        deleteButton:SetWidth(54)
        deleteButton:SetHeight(20)
        deleteButton:SetPoint("LEFT", editButton, "RIGHT", 6, 0)
        deleteButton:SetText("Delete")
        rowFrame.deleteButton = deleteButton

        reactiveRows[row] = rowFrame
    end

    local spellDBHeader = classesPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    spellDBHeader:SetPoint("TOPLEFT", reactiveRows[4], "BOTTOMLEFT", 0, -14)
    spellDBHeader:SetText("SpellDB Share")

    local spellDBHint = classesPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    spellDBHint:SetPoint("TOPLEFT", spellDBHeader, "BOTTOMLEFT", 0, -6)
    spellDBHint:SetWidth(480)
    spellDBHint:SetJustifyH("LEFT")
    spellDBHint:SetText("Use this box for copy/paste export/import in-game. Slash commands remain optional.")

    local spellDBExportButton = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    spellDBExportButton:SetWidth(92)
    spellDBExportButton:SetHeight(22)
    spellDBExportButton:SetPoint("TOPLEFT", spellDBHint, "BOTTOMLEFT", 0, -8)
    spellDBExportButton:SetText("Export")

    local spellDBImportMergeButton = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    spellDBImportMergeButton:SetWidth(110)
    spellDBImportMergeButton:SetHeight(22)
    spellDBImportMergeButton:SetPoint("LEFT", spellDBExportButton, "RIGHT", 6, 0)
    spellDBImportMergeButton:SetText("Import Merge")

    local spellDBImportReplaceButton = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    spellDBImportReplaceButton:SetWidth(114)
    spellDBImportReplaceButton:SetHeight(22)
    spellDBImportReplaceButton:SetPoint("LEFT", spellDBImportMergeButton, "RIGHT", 6, 0)
    spellDBImportReplaceButton:SetText("Import Replace")

    local spellDBOutputButton = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    spellDBOutputButton:SetWidth(66)
    spellDBOutputButton:SetHeight(22)
    spellDBOutputButton:SetPoint("LEFT", spellDBImportReplaceButton, "RIGHT", 6, 0)
    spellDBOutputButton:SetText("Output")

    local spellDBLoadButton = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    spellDBLoadButton:SetWidth(76)
    spellDBLoadButton:SetHeight(22)
    spellDBLoadButton:SetPoint("LEFT", spellDBOutputButton, "RIGHT", 6, 0)
    spellDBLoadButton:SetText("Load Out")

    local spellDBStatus = classesPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    spellDBStatus:SetPoint("TOPLEFT", spellDBExportButton, "BOTTOMLEFT", 0, -4)
    spellDBStatus:SetWidth(480)
    spellDBStatus:SetJustifyH("LEFT")
    spellDBStatus:SetText("")

    local spellDBBorder = CreateFrame("Frame", nil, classesPanel)
    spellDBBorder:SetPoint("TOPLEFT", spellDBStatus, "BOTTOMLEFT", 0, -4)
    spellDBBorder:SetWidth(480)
    spellDBBorder:SetHeight(92)
    createBackdrop(spellDBBorder, 0.18, 0.3, 0.5, 0.8)
    spellDBBorder:SetBackdropColor(0.04, 0.06, 0.1, 0.92)

    local spellDBScroll = CreateFrame("ScrollFrame", nil, spellDBBorder, "UIPanelScrollFrameTemplate")
    spellDBScroll:SetPoint("TOPLEFT", spellDBBorder, "TOPLEFT", 8, -8)
    spellDBScroll:SetPoint("BOTTOMRIGHT", spellDBBorder, "BOTTOMRIGHT", -28, 8)

    local spellDBEdit = CreateFrame("EditBox", nil, spellDBScroll)
    spellDBEdit:SetMultiLine(true)
    spellDBEdit:SetAutoFocus(false)
    spellDBEdit:EnableMouse(true)
    spellDBEdit:SetFontObject(ChatFontNormal)
    spellDBEdit:SetWidth(440)
    spellDBEdit:SetTextInsets(4, 4, 4, 4)
    spellDBEdit:SetText("")
    spellDBEdit:SetScript("OnEscapePressed", function(selfEdit)
        selfEdit:ClearFocus()
    end)
    spellDBEdit:SetScript("OnTextChanged", function(selfEdit)
        local text = selfEdit:GetText() or ""
        local lineCount = 1
        for _ in string.gmatch(text, "\n") do
            lineCount = lineCount + 1
        end
        local _, fontHeight = selfEdit:GetFont()
        local rowHeight = tonumber(fontHeight) or 12
        selfEdit:SetHeight((lineCount * rowHeight) + 24)
    end)
    spellDBScroll:SetScrollChild(spellDBEdit)

    frame.classesPanel = classesPanel
    frame.classesStateText = classesStateText
    frame.classNameBox = classNameBox
    frame.classSaveName = classSaveName
    frame.classPrevProfile = classPrevProfile
    frame.classNextProfile = classNextProfile
    frame.classProfileLabel = classProfileLabel
    frame.classDropdown = classDropdown
    frame.classUsePlayerButton = classUsePlayerButton
    frame.classNewTokenBox = classNewTokenBox
    frame.classAddButton = classAddButton
    frame.classAddHint = classAddHint
    frame.resourcesText = resourcesText
    frame.resourceInspector = {
        icon = resourceIcon,
        pickText = resourcePickText,
        prev = resourcePrevButton,
        next = resourceNextButton,
        idBox = resourceIdBox,
        auraBox = resourceAuraBox,
        maxBox = resourceMaxBox,
        fragmentBox = resourceFragmentBox,
        infusionBox = resourceInfusionBox,
        divideBox = resourceDivideBox,
        useCountCheck = resourceUseCountCheck,
        pipCheck = resourcePipCheck,
        fragmentsCheck = resourceFragmentsCheck,
        saveButton = resourceSaveButton,
        previewText = resourcePreviewText,
    }
    local addCustomButton = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    addCustomButton:SetWidth(120)
    addCustomButton:SetHeight(22)
    addCustomButton:SetText("+ Custom Aura")
    addCustomButton:SetScript("OnClick", function()
        local id = UI:GetSelectedClassProfileId()
        local profile = UI:GetSelectedClassProfile()
        if not id or not profile then return end
        local index = #(profile.resources or {}) + 1
        if GPX:AddClassProfileResource(id, { id = string.lower(id) .. "_resource_" .. index,
            label = "Custom Resource " .. index, sourceType = "aura", displayType = "pips",
            unit = "player", filter = "HELPFUL", maxValue = 5, useCount = true }) then
            UI.selectedResourceIndex = index
            UI:RefreshClassesPanel()
        end
    end)

    frame.resourceButtons = {
        addCustom = addCustomButton,
        addMana = addManaButton,
        addRage = addRageButton,
        addEnergy = addEnergyButton,
        addRunic = addRunicButton,
        removeLast = removeResourceButton,
    }
    frame.reactiveInput = reactiveInput
    frame.reactiveAddButton = reactiveAddButton
    frame.reactiveEditHint = reactiveEditHint
    frame.reactiveRows = reactiveRows
    frame.spellDBShareButtons = {
        export = spellDBExportButton,
        importMerge = spellDBImportMergeButton,
        importReplace = spellDBImportReplaceButton,
        output = spellDBOutputButton,
        loadOutput = spellDBLoadButton,
    }
    frame.spellDBShareEdit = spellDBEdit
    frame.spellDBShareStatus = spellDBStatus

    for _, spec in ipairs(profileButtons) do
        local button = CreateFrame("Button", nil, profilePanel, "UIPanelButtonTemplate")
        button:SetWidth(spec.width)
        button:SetHeight(24)
        button:SetPoint("TOPLEFT", profilePanel, "TOPLEFT", spec.x, spec.y)
        button:SetText(spec.label)
        frame.profileButtons[spec.key] = button
    end

    -- The class tool is taller than the viewport; scrolling keeps every control reachable.
    local classesScroll = CreateFrame("ScrollFrame", "WoWXClassesScroll", frame, "UIPanelScrollFrameTemplate")
    classesScroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 150, -76)
    classesScroll:SetWidth(510)
    classesScroll:SetHeight(600)
    classesScroll:EnableMouseWheel(true)
    classesScroll:SetScript("OnMouseWheel", function(scroll, delta)
        local offset = scroll:GetVerticalScroll() or 0
        local maximum = scroll:GetVerticalScrollRange() or 0
        scroll:SetVerticalScroll(math.max(0, math.min(maximum, offset - delta * 48)))
    end)
    classesPanel:ClearAllPoints()
    classesScroll:SetScrollChild(classesPanel)
    frame.classesScroll = classesScroll

    local function place(object, parent, x, y)
        object:ClearAllPoints()
        object:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    end
    place(classesTitle, classesPanel, 14, -14)
    place(classesHint, classesPanel, 14, -38)
    place(classesStateText, classesPanel, 14, -75)
    place(classNameLabel, classesPanel, 14, -145)
    place(classPrevProfile, classesPanel, 14, -178)
    place(classUsePlayerButton, classesPanel, 14, -212)
    place(resourcesHeader, classesPanel, 14, -252)
    place(resourcesText, classesPanel, 14, -276)
    resourcesText:SetWidth(470)
    place(addManaButton, classesPanel, 14, -323)
    place(addCustomButton, classesPanel, 14, -355)
    place(resourceEditorBorder, classesPanel, 14, -391)
    resourceEditorBorder:SetWidth(470)
    resourceEditorBorder:SetHeight(270)
    place(resourceEditorTitle, resourceEditorBorder, 10, -10)
    place(resourceIcon, resourceEditorBorder, 10, -35)
    resourcePickText:SetWidth(76)
    place(resourcePickText, resourceEditorBorder, 36, -39)
    place(resourcePrevButton, resourceEditorBorder, 120, -35)
    place(resourceNextButton, resourceEditorBorder, 152, -35)
    resourceSaveButton:ClearAllPoints()
    resourceSaveButton:SetPoint("TOPRIGHT", resourceEditorBorder, "TOPRIGHT", -10, -10)
    local colors = {
        {name="Gold", r=.95, g=.76, b=.24}, {name="Blue", r=.3, g=.65, b=1},
        {name="Green", r=.3, g=.85, b=.4}, {name="Red", r=.9, g=.22, b=.18},
        {name="Orange", r=1, g=.48, b=.12}, {name="Purple", r=.68, g=.35, b=.9},
        {name="White", r=.95, g=.95, b=.95},
    }
    local colorButton = CreateFrame("Button", nil, resourceEditorBorder, "UIPanelButtonTemplate")
    colorButton:SetWidth(135); colorButton:SetHeight(20)
    place(colorButton, resourceEditorBorder, 195, -35)
    colorButton:SetScript("OnClick", function(selfButton)
        selfButton.colorIndex = (selfButton.colorIndex or 0) % #colors + 1
        local choice = colors[selfButton.colorIndex]
        selfButton.color = {r=choice.r,g=choice.g,b=choice.b}
        selfButton:SetText("Color: " .. choice.name)
    end)
    function colorButton:LoadColor(color)
        self.colorIndex = 0
        self.color = color and {r=color.r,g=color.g,b=color.b} or nil
        for index, choice in ipairs(colors) do
            if color and math.abs((tonumber(color.r) or 0)-choice.r)<.001
                and math.abs((tonumber(color.g) or 0)-choice.g)<.001
                and math.abs((tonumber(color.b) or 0)-choice.b)<.001 then
                self.colorIndex = index; break
            end
        end
        self:SetText(self.colorIndex > 0 and ("Color: " .. colors[self.colorIndex].name) or (color and "Color: Custom" or "Color: Default"))
    end
    frame.resourceInspector.colorButton = colorButton
    frame.navOrder[#frame.navOrder + 1] = colorButton
    local function fieldLabel(label, box, x, y, width)
        local text = resourceEditorBorder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        text:SetPoint("TOPLEFT", resourceEditorBorder, "TOPLEFT", x, y)
        text:SetText(label)
        place(box, resourceEditorBorder, x + 4, y - 17)
        box:SetWidth(width)
    end
    fieldLabel("Resource ID", resourceIdBox, 12, -62, 130)
    fieldLabel("Aura ID", resourceAuraBox, 160, -62, 90)
    fieldLabel("Maximum", resourceMaxBox, 270, -62, 64)
    fieldLabel("Fragment spell", resourceFragmentBox, 12, -108, 100)
    fieldLabel("Infusion spell", resourceInfusionBox, 130, -108, 100)
    fieldLabel("Fragments / pip", resourceDivideBox, 248, -108, 72)
    resourceUseCountCheck:SetWidth(22); resourceUseCountCheck:SetHeight(22)
    resourcePipCheck:SetWidth(22); resourcePipCheck:SetHeight(22)
    resourceFragmentsCheck:SetWidth(22); resourceFragmentsCheck:SetHeight(22)
    if resourceUseCountCheck.text then resourceUseCountCheck.text:SetText("") end
    if resourcePipCheck.text then resourcePipCheck.text:SetText("") end
    if resourceFragmentsCheck.text then resourceFragmentsCheck.text:SetText("") end
    place(resourceUseCountCheck, resourceEditorBorder, 345, -60)
    place(resourcePipCheck, resourceEditorBorder, 345, -91)
    place(resourceFragmentsCheck, resourceEditorBorder, 345, -122)
    resourceEditorLegend:Hide()
    local function checkLabel(check, value)
        local label = resourceEditorBorder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("LEFT", check, "RIGHT", 1, 0)
        label:SetText(value)
    end
    checkLabel(resourceUseCountCheck, "Stacks")
    checkLabel(resourcePipCheck, "Pips")
    checkLabel(resourceFragmentsCheck, "Fragments")
    local resourceNameBox = CreateFrame("EditBox", "WoWXSettings_resourceNameBox", resourceEditorBorder, "InputBoxTemplate")
    resourceNameBox:SetHeight(18); resourceNameBox:SetAutoFocus(false)
    fieldLabel("Display name", resourceNameBox, 12, -154, 140)
    local filterButton = CreateFrame("Button", nil, resourceEditorBorder, "UIPanelButtonTemplate")
    filterButton:SetWidth(150); filterButton:SetHeight(22)
    place(filterButton, resourceEditorBorder, 177, -169)
    filterButton:SetScript("OnClick", function(selfButton)
        local nextFilter = { HELPFUL = "HARMFUL", HARMFUL = "HARMFUL_OR_HELPFUL", HARMFUL_OR_HELPFUL = "HELPFUL" }
        selfButton.filter = nextFilter[selfButton.filter or "HELPFUL"]
        local names = { HELPFUL = "Helpful", HARMFUL = "Harmful", HARMFUL_OR_HELPFUL = "Both" }
        selfButton:SetText("Aura: " .. (names[selfButton.filter] or "Helpful"))
    end)
    local secondaryAuraBox = CreateFrame("EditBox", "WoWXSettings_secondaryAuraBox", resourceEditorBorder, "InputBoxTemplate")
    secondaryAuraBox:SetHeight(18); secondaryAuraBox:SetAutoFocus(false)
    fieldLabel("Alt Aura ID", secondaryAuraBox, 345, -154, 90)
    local modifierAuraBox = CreateFrame("EditBox", "WoWXSettings_modifierAuraBox", resourceEditorBorder, "InputBoxTemplate")
    modifierAuraBox:SetHeight(18); modifierAuraBox:SetAutoFocus(false)
    fieldLabel("Bonus Aura ID", modifierAuraBox, 12, -200, 130)
    local modifierPercentBox = CreateFrame("EditBox", "WoWXSettings_modifierPercentBox", resourceEditorBorder, "InputBoxTemplate")
    modifierPercentBox:SetHeight(18); modifierPercentBox:SetAutoFocus(false)
    fieldLabel("Bonus / Stack (%)", modifierPercentBox, 160, -200, 100)
    local countdownCheck = CreateFrame("CheckButton", nil, resourceEditorBorder, "UICheckButtonTemplate")
    countdownCheck:SetWidth(22); countdownCheck:SetHeight(22)
    place(countdownCheck, resourceEditorBorder, 290, -216)
    checkLabel(countdownCheck, "Show Timer")
    addHelp(resourceIdBox, "Resource ID", "A unique name for this resource within the selected class profile. It is not a spell ID.")
    addHelp(resourceAuraBox, "Aura ID", "The spell ID of the buff or debuff that represents this resource. Use Record Auras and Inspect Auras to find it.")
    addHelp(resourceMaxBox, "Maximum", "The resource's maximum value. For pips, this is the number of pips to show.")
    addHelp(resourceFragmentBox, "Fragment spell", "Optional aura ID for partial pips, such as Reaper soul fragments.")
    addHelp(resourceInfusionBox, "Infusion spell", "Optional aura ID that fills the resource while active.")
    addHelp(resourceDivideBox, "Fragments per pip", "How many fragment stacks make one full pip.")
    addHelp(resourceUseCountCheck, "Stacks", "Use the aura's stack count as the resource value. Leave off for an aura that is simply present or absent.")
    addHelp(resourcePipCheck, "Pips", "Show the resource as pips. Clear both Pips and Fragments to show a bar.")
    addHelp(resourceFragmentsCheck, "Fragments", "Show pips that can be partially filled by a fragment aura. This takes precedence over Pips.")
    addHelp(resourceNameBox, "Display name", "The label shown on the player frame for this resource.")
    addHelp(secondaryAuraBox, "Alt Aura ID", "Optional alternate aura ID for the same resource. WoWX uses the higher value of the two.")
    addHelp(modifierAuraBox, "Bonus Aura ID", "Optional separate aura used to display a percentage bonus. This does not change the game mechanic.")
    addHelp(modifierPercentBox, "Bonus per stack", "Percentage shown per stack of the bonus aura. Leave blank if the effect is unknown.")
    addHelp(countdownCheck, "Show Timer", "Show remaining time when the selected aura reports an expiration time.")
    addHelp(filterButton, "Aura filter", "Choose whether to inspect helpful buffs, harmful debuffs, or both on the player.")
    frame.resourceInspector.nameBox = resourceNameBox
    frame.resourceInspector.secondaryAuraBox = secondaryAuraBox
    frame.resourceInspector.modifierAuraBox = modifierAuraBox
    frame.resourceInspector.modifierPercentBox = modifierPercentBox
    frame.resourceInspector.countdownCheck = countdownCheck
    frame.resourceInspector.filterButton = filterButton
    local refreshPreview = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    refreshPreview:SetWidth(125); refreshPreview:SetHeight(22)
    refreshPreview:SetText("Refresh Preview")
    place(refreshPreview, classesPanel, 350, -678)
    refreshPreview:SetScript("OnClick", function() UI:RefreshClassesPanel() end)
    addHelp(refreshPreview, "Refresh Preview", "Refresh the live preview using the saved resource. Save edits first to include them in the preview.")
    frame.navOrder[#frame.navOrder + 1] = refreshPreview
    frame.navOrder[#frame.navOrder + 1] = filterButton
    local scanAuras = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    scanAuras:SetWidth(125); scanAuras:SetHeight(22)
    scanAuras:SetText("Inspect Auras")
    place(scanAuras, classesPanel, 350, -708)
    scanAuras:SetScript("OnClick", function() UI:InspectPlayerAuras() end)
    frame.navOrder[#frame.navOrder + 1] = scanAuras
    local recordAuras = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    recordAuras:SetWidth(125); recordAuras:SetHeight(22)
    recordAuras:SetText("Record Auras")
    place(recordAuras, classesPanel, 350, -738)
    recordAuras:SetScript("OnClick", function(button)
        UI:ToggleAuraRecording()
        button:SetText(UI.auraRecording and "Stop Recording" or "Record Auras")
    end)
    addHelp(recordAuras, "Record Auras", "Start recording player aura changes, then use the class ability. Stop recording and choose Inspect Auras to view the last 40 changes. The recording lasts only until reload.")
    addHelp(scanAuras, "Inspect Auras", "Show the player's current auras and any recorded changes, including spell IDs and stack counts.")
    frame.navOrder[#frame.navOrder + 1] = recordAuras
    place(resourcePreviewText, classesPanel, 14, -679)
    resourcePreviewText:SetWidth(320)
    place(reactivesHeader, classesPanel, 14, -774)
    local reactivePrev = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    reactivePrev:SetWidth(82); reactivePrev:SetHeight(22); reactivePrev:SetText("< Previous")
    place(reactivePrev, classesPanel, 14, -943)
    local reactiveNext = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    reactiveNext:SetWidth(82); reactiveNext:SetHeight(22); reactiveNext:SetText("Next >")
    place(reactiveNext, classesPanel, 104, -943)
    local reactivePage = classesPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    reactivePage:SetPoint("LEFT", reactiveNext, "RIGHT", 10, 0)
    reactivePrev:SetScript("OnClick", function() UI.reactiveOffset = math.max(0, (UI.reactiveOffset or 0) - 4); UI:RefreshClassesPanel() end)
    reactiveNext:SetScript("OnClick", function() UI.reactiveOffset = (UI.reactiveOffset or 0) + 4; UI:RefreshClassesPanel() end)
    frame.reactivePrev, frame.reactiveNext, frame.reactivePage = reactivePrev, reactiveNext, reactivePage
    frame.navOrder[#frame.navOrder + 1] = reactivePrev
    frame.navOrder[#frame.navOrder + 1] = reactiveNext
    place(spellDBHeader, classesPanel, 14, -984)
    frame.resourceButtons.addCustom = addCustomButton
    local suggestions = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    suggestions:SetWidth(145); suggestions:SetHeight(22); suggestions:SetText("Add Suggested")
    place(suggestions, classesPanel, 145, -355)
    suggestions:SetScript("OnClick", function() UI:AddSuggestedResources() end)
    addHelp(suggestions, "Add Suggested", "Add known starting definitions for the selected class without replacing existing resources. Verify them on your server.")
    frame.navOrder[#frame.navOrder + 1] = suggestions
    local nativeChainButton = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    nativeChainButton:SetWidth(140); nativeChainButton:SetHeight(22)
    place(nativeChainButton, classesPanel, 325, -355)
    nativeChainButton:SetScript("OnClick", function()
        local units = GPX.UnitFrames
        if units and units.SetNativeOathChainEnabled then
            units:SetNativeOathChainEnabled(not units:IsNativeOathChainEnabled())
            UI:RefreshClassesPanel()
        end
    end)
    addHelp(nativeChainButton, "Attach Chain", "On: attach the client's Oath Chain below the WoWX player frame. Off: hide the client chain and show WoWX's Oath display instead. Requires the WoWX player frame.")
    frame.nativeChainButton = nativeChainButton
    frame.navOrder[#frame.navOrder + 1] = nativeChainButton
    classAddHint:Hide()
    local applyClassButton = CreateFrame("Button", nil, classesPanel, "UIPanelButtonTemplate")
    applyClassButton:SetWidth(130); applyClassButton:SetHeight(22)
    applyClassButton:SetText("Apply Selected")
    place(applyClassButton, classesPanel, 348, -212)
    applyClassButton:SetScript("OnClick", function()
        local id = UI:GetSelectedClassProfileId()
        if id then
            GPX:SetActiveClassProfileId(id)
            GPX:Print("Class profile for this character: " .. id)
            UI:RefreshClassesPanel()
            UI:RefreshProfilePanel()
        end
    end)
    frame.navOrder[#frame.navOrder + 1] = applyClassButton

    setTab = function(tab)
        frame.activeTab = tab
        local showGeneral = tab == "general"
        local showProfiles = tab == "profiles"
        local showClasses = tab == "classes"
        local showController = tab == "controller"
        local showUnits = tab == "units"

        if showGeneral then
            bindingPanel:ClearAllPoints()
            bindingPanel:SetPoint("TOPLEFT", actionPanel, "BOTTOMLEFT", 0, -16)
            profilePanel:ClearAllPoints()
            profilePanel:SetPoint("TOPLEFT", utilityPanel, "BOTTOMLEFT", 0, -14)
        elseif showController then
            bindingPanel:ClearAllPoints()
            bindingPanel:SetPoint("TOPLEFT", inputPanel, "BOTTOMLEFT", 0, -14)
            profilePanel:ClearAllPoints()
            profilePanel:SetPoint("TOPLEFT", utilityPanel, "BOTTOMLEFT", 0, -14)
        elseif showProfiles then
            profilePanel:ClearAllPoints()
            profilePanel:SetPoint("TOPLEFT", frame, "TOPLEFT", 150, -76)
            bindingPanel:ClearAllPoints()
            bindingPanel:SetPoint("TOPLEFT", actionPanel, "BOTTOMLEFT", 0, -16)
        elseif showClasses then
            bindingPanel:ClearAllPoints()
            bindingPanel:SetPoint("TOPLEFT", actionPanel, "BOTTOMLEFT", 0, -16)
        end

        frame:SetHeight(720)
        SetFrameShown(statusPanel, showGeneral)
        SetFrameShown(actionPanel, showGeneral)
        SetFrameShown(bindingPanel, showController)
        SetFrameShown(utilityPanel, showController)
        SetFrameShown(inputPanel, showController)
        SetFrameShown(profilePanel, showProfiles)
        SetFrameShown(classesPanel, showClasses)
        SetFrameShown(frame.classesScroll, showClasses)
        SetFrameShown(unitPanel, showUnits)
        SetFrameShown(systemsPanel, true)
        if showClasses then
            local detected = UI:EnsureDetectedResourceProfile()
            if detected and not UI.hasOpenedClasses then UI.selectedClassProfileId = detected end
            UI.hasOpenedClasses = true
            if not GPX:GetActiveClassProfileId() and detected then GPX:SetActiveClassProfileId(detected) end
        end
        if frame.tabProfiles and frame.tabGeneral and frame.tabClasses and frame.tabController then
            frame.tabProfiles:SetText(showProfiles and "Profiles *" or "Profiles")
            frame.tabGeneral:SetText(showGeneral and "General *" or "General")
            frame.tabClasses:SetText(showClasses and "Classes *" or "Classes")
            frame.tabController:SetText(showController and "Keybinds *" or "Keybinds")
        end
        frame.tabUnits:SetText(showUnits and "Unit Frames *" or "Unit Frames")
    end

    frame.buttons = {}
    local specs = {
        { key = "init", label = "Init Wizard", x = 14, y = -42, width = 116, click = function() GPX:OpenSetupWizard("init") end },
        { key = "recal", label = "Recalibrate", x = 140, y = -42, width = 116, click = function() GPX:OpenSetupWizard("recal") end },
        { key = "toggleMode", label = "Enable / Disable", x = 266, y = -42, width = 140, click = function() GPX:Slash(GPX.db.enabled and "disable" or "enable") UI:Refresh() end },
        { key = "toggleBar", label = "Show / Hide Bar", x = 14, y = -82, width = 116, click = function() if GPX.VisualBar then GPX.VisualBar:Slash("toggle") end UI:Refresh() end },
        { key = "lockBar", label = "Layout Edit", x = 140, y = -82, width = 116, click = function() if GPX.VisualBar then GPX.VisualBar:Slash(GPX.db.ui.visualBar.locked and "unlock" or "lock") end UI:Refresh() end },
        { key = "resetBar", label = "Reset Bar", x = 266, y = -82, width = 140, click = function() if GPX.VisualBar then GPX.VisualBar:Slash("reset") end UI:Refresh() end },
        { key = "toggleMinimap", label = "Minimap Button", x = 14, y = -122, width = 116, click = function() if GPX.MinimapButton then GPX.MinimapButton:Toggle() end UI:Refresh() end },
        { key = "reload", label = "Reapply Binds", x = 140, y = -122, width = 116, click = function() GPX:ClearBindings() GPX:ApplyBindings() UI:Refresh() end },
        { key = "focusBar", label = "Focus Bar", x = 266, y = -122, width = 140, click = function() if GPX.UIMode then GPX.UIMode:Enter("bar", { returnContext = "settings" }) end end },
        { key = "spellbook", label = "Open Spellbook", x = 14, y = -162, width = 116, click = function() if GPX.SpellbookUI then GPX.SpellbookUI:Open(nil, "settings") end end },
        { key = "menuNav", label = "Menu Navigator", x = 140, y = -162, width = 140, click = function() GPX:OpenMenuNav("settings") end },
        { key = "buttonEdit", label = "Button Edit", x = 290, y = -162, width = 116, click = function() if GPX.VisualBar then GPX.VisualBar:Slash((GPX.db.ui.visualBar.buttonLocked ~= false) and "buttonunlock" or "buttonlock") end UI:Refresh() end },
        { key = "gridbook", label = "Open Gridbook", x = 14, y = -202, width = 116, click = function() GPX:Slash("gridbook") end },
        { key = "toggleBags", label = "WoWX Bags", x = 140, y = -202, width = 116, click = function() if GPX.ActionButtons and GPX.ActionButtons.Slash then GPX.ActionButtons:Slash("toggle") end UI:Refresh() end },
        { key = "layoutProfiles", label = "Layout Profiles", x = 14, y = -242, width = 116, click = function() if setTab then setTab("profiles") end end },
        { key = "playerFrame", label = "Player Frame", x = 140, y = -242, width = 140, click = function()
            if GPX.UnitFrames then GPX.UnitFrames:SetEnabled(not GPX.UnitFrames:IsEnabled()) end
            UI:Refresh()
        end },
        { key = "close", label = "Close", x = 290, y = -242, width = 116, click = function() frame:Hide() end },
    }

    for _, spec in ipairs(specs) do
        local button = CreateFrame("Button", nil, actionPanel, "UIPanelButtonTemplate")
        button:SetWidth(spec.width)
        button:SetHeight(30)
        button:SetPoint("TOPLEFT", actionPanel, "TOPLEFT", spec.x, spec.y)
        button:SetText(spec.label)
        button:SetScript("OnClick", spec.click)
        frame.buttons[spec.key] = button
        frame.navOrder[#frame.navOrder + 1] = button
    end

    frame.controllerEnable = CreateFrame("Button", nil, utilityPanel, "UIPanelButtonTemplate")
    frame.controllerEnable:SetWidth(146)
    frame.controllerEnable:SetHeight(24)
    frame.controllerEnable:SetPoint("TOPRIGHT", utilityPanel, "TOPRIGHT", -14, -10)
    frame.controllerEnable:SetScript("OnClick", function()
        GPX:SetControllerEnabled(not GPX:IsControllerEnabled())
        UI:Refresh()
        if GPX.VisualBar then
            GPX.VisualBar:UpdateAll()
        end
    end)
    frame.navOrder[#frame.navOrder + 1] = frame.controllerEnable

    frame.mouseLookMode = CreateFrame("Button", nil, utilityPanel, "UIPanelButtonTemplate")
    frame.mouseLookMode:SetWidth(146)
    frame.mouseLookMode:SetHeight(24)
    frame.mouseLookMode:SetPoint("TOPRIGHT", utilityPanel, "TOPRIGHT", -14, -38)
    frame.mouseLookMode:SetScript("OnClick", function()
        local cfg = GPX:GetControllerConfig()
        if cfg.mouseLookMode == "platformer" then
            GPX:SetControllerMouseLookMode("move")
        else
            GPX:SetControllerMouseLookMode("platformer")
        end
        UI:Refresh()
    end)
    frame.navOrder[#frame.navOrder + 1] = frame.mouseLookMode

    frame.styleButtons = {}
    local styleSpecs = {
        { id = "keyboard", label = "Keys" },
        { id = "xbox", label = "Xbox" },
        { id = "playstation", label = "PS" },
        { id = "switch", label = "Switch" },
        { id = "generic", label = "Generic" },
    }
    for index, spec in ipairs(styleSpecs) do
        local button = CreateFrame("Button", nil, utilityPanel, "UIPanelButtonTemplate")
        button:SetWidth(92)
        button:SetHeight(22)
        local col = (index - 1) % 5
        button:SetPoint("TOPLEFT", utilityPanel, "TOPLEFT", 14 + (col * 98), -70)
        button.styleId = spec.id
        button.baseLabel = spec.label
        button:SetScript("OnClick", function(self)
            UI:SetControllerStyle(self.styleId)
        end)
        frame.styleButtons[#frame.styleButtons + 1] = button
        frame.navOrder[#frame.navOrder + 1] = button
    end

    for _, button in pairs(frame.profileButtons) do
        frame.navOrder[#frame.navOrder + 1] = button
    end

    if frame.profileClassPrev then
        frame.profileClassPrev:SetScript("OnClick", function()
            UI:CycleSelectedClassProfile(-1)
            UI:RefreshProfilePanel()
        end)
        frame.navOrder[#frame.navOrder + 1] = frame.profileClassPrev
    end

    if frame.profileClassNext then
        frame.profileClassNext:SetScript("OnClick", function()
            UI:CycleSelectedClassProfile(1)
            UI:RefreshProfilePanel()
        end)
        frame.navOrder[#frame.navOrder + 1] = frame.profileClassNext
    end

    if frame.profileClassUsePlayer then
        frame.profileClassUsePlayer:SetScript("OnClick", function()
            UI:SyncSelectedClassProfileToPlayer(true)
            UI:RefreshProfilePanel()
        end)
        frame.navOrder[#frame.navOrder + 1] = frame.profileClassUsePlayer
    end

    if frame.profileClassOpenClasses then
        frame.profileClassOpenClasses:SetScript("OnClick", function()
            if setTab then
                setTab("classes")
            end
            UI:Refresh()
        end)
        frame.navOrder[#frame.navOrder + 1] = frame.profileClassOpenClasses
    end

    if frame.profileButtons then
        if frame.profileButtons.saveProfile then
            frame.profileButtons.saveProfile:SetScript("OnClick", function()
                local name = UI.frame and UI.frame.profileNameBox and UI.frame.profileNameBox:GetText() or nil
                if GPX.VisualBar and GPX.VisualBar.SaveLayoutProfile then
                    GPX.VisualBar:SaveLayoutProfile(name)
                    UI:Refresh()
                end
            end)
        end
        if frame.profileButtons.loadProfile then
            frame.profileButtons.loadProfile:SetScript("OnClick", function()
                local name = UI.frame and UI.frame.profileNameBox and UI.frame.profileNameBox:GetText() or nil
                if GPX.VisualBar and GPX.VisualBar.ApplyLayoutProfile then
                    GPX.VisualBar:ApplyLayoutProfile(name)
                    UI:Refresh()
                end
            end)
        end
        if frame.profileButtons.newProfile then
            frame.profileButtons.newProfile:SetScript("OnClick", function()
                local name = UI.frame and UI.frame.profileNameBox and UI.frame.profileNameBox:GetText() or nil
                if GPX.VisualBar and GPX.VisualBar.SaveLayoutProfile then
                    GPX.VisualBar:SaveLayoutProfile(name)
                    UI:Refresh()
                end
            end)
        end
        if frame.profileButtons.deleteProfile then
            frame.profileButtons.deleteProfile:SetScript("OnClick", function()
                local name = UI.frame and UI.frame.profileNameBox and UI.frame.profileNameBox:GetText() or nil
                if GPX.VisualBar and GPX.VisualBar.DeleteLayoutProfile then
                    GPX.VisualBar:DeleteLayoutProfile(name)
                    UI:Refresh()
                end
            end)
        end
    end

    if frame.classSaveName then
        frame.classSaveName:SetScript("OnClick", function()
            UI:SaveSelectedClassDisplayName()
        end)
        frame.navOrder[#frame.navOrder + 1] = frame.classSaveName
    end

    if frame.classPrevProfile then
        frame.classPrevProfile:SetScript("OnClick", function()
            UI:CycleSelectedClassProfile(-1)
        end)
        frame.navOrder[#frame.navOrder + 1] = frame.classPrevProfile
    end

    if frame.classNextProfile then
        frame.classNextProfile:SetScript("OnClick", function()
            UI:CycleSelectedClassProfile(1)
        end)
        frame.navOrder[#frame.navOrder + 1] = frame.classNextProfile
    end

    if frame.classUsePlayerButton then
        frame.classUsePlayerButton:SetScript("OnClick", function()
            UI:SyncSelectedClassProfileToPlayer(true)
        end)
        frame.navOrder[#frame.navOrder + 1] = frame.classUsePlayerButton
    end

    if frame.classAddButton and frame.classNewTokenBox then
        frame.classAddButton:SetScript("OnClick", function()
            UI:CreateClassProfileFromInput()
        end)
        frame.navOrder[#frame.navOrder + 1] = frame.classAddButton
    end

    if frame.resourceButtons then
        frame.resourceButtons.addMana:SetScript("OnClick", function()
            UI:AddCoreResourceToSelected("mana", "Mana", { r = 0.18, g = 0.48, b = 1.0 })
        end)
        frame.resourceButtons.addRage:SetScript("OnClick", function()
            UI:AddCoreResourceToSelected("rage", "Rage", { r = 0.88, g = 0.22, b = 0.18 })
        end)
        frame.resourceButtons.addEnergy:SetScript("OnClick", function()
            UI:AddCoreResourceToSelected("energy", "Energy", { r = 0.98, g = 0.86, b = 0.18 })
        end)
        frame.resourceButtons.addRunic:SetScript("OnClick", function()
            UI:AddCoreResourceToSelected("runic_power", "Runic Power", { r = 0.32, g = 0.9, b = 1.0 })
        end)
        frame.resourceButtons.removeLast:SetScript("OnClick", function()
            UI:RemoveLastResourceFromSelected()
        end)
        frame.navOrder[#frame.navOrder + 1] = frame.resourceButtons.addCustom
        frame.navOrder[#frame.navOrder + 1] = frame.resourceButtons.addMana
        frame.navOrder[#frame.navOrder + 1] = frame.resourceButtons.addRage
        frame.navOrder[#frame.navOrder + 1] = frame.resourceButtons.addEnergy
        frame.navOrder[#frame.navOrder + 1] = frame.resourceButtons.addRunic
        frame.navOrder[#frame.navOrder + 1] = frame.resourceButtons.removeLast
    end

    if frame.resourceInspector then
        frame.resourceInspector.prev:SetScript("OnClick", function()
            UI:CycleSelectedResource(-1)
        end)
        frame.resourceInspector.next:SetScript("OnClick", function()
            UI:CycleSelectedResource(1)
        end)
        frame.resourceInspector.saveButton:SetScript("OnClick", function()
            UI:SaveSelectedResourceEdit()
        end)
        frame.navOrder[#frame.navOrder + 1] = frame.resourceInspector.prev
        frame.navOrder[#frame.navOrder + 1] = frame.resourceInspector.next
        frame.navOrder[#frame.navOrder + 1] = frame.resourceInspector.saveButton
    end

    if frame.reactiveAddButton then
        frame.reactiveAddButton:SetScript("OnClick", function()
            UI:CommitReactiveEdit()
        end)
        frame.navOrder[#frame.navOrder + 1] = frame.reactiveAddButton
    end

    if frame.reactiveRows then
        for index, row in ipairs(frame.reactiveRows) do
            row.editButton:SetScript("OnClick", function()
                UI:BeginReactiveEdit(row.entryIndex)
            end)
            row.deleteButton:SetScript("OnClick", function()
                UI:DeleteReactiveSpell(row.entryIndex)
            end)
            row.iconButton:SetScript("OnEnter", function()
                UI:ShowReactiveTooltip(row.entryIndex, row.iconButton)
            end)
            row.iconButton:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)
            frame.navOrder[#frame.navOrder + 1] = row.editButton
            frame.navOrder[#frame.navOrder + 1] = row.deleteButton
        end
    end

    if frame.spellDBShareButtons then
        frame.spellDBShareButtons.export:SetScript("OnClick", function()
            UI:ExportSpellDBToShareText()
        end)
        frame.spellDBShareButtons.importMerge:SetScript("OnClick", function()
            UI:ImportSpellDBFromShareText("merge")
        end)
        frame.spellDBShareButtons.importReplace:SetScript("OnClick", function()
            if not StaticPopupDialogs or not StaticPopup_Show then
                GPX:Print("Replace confirmation is unavailable. Use Import Merge instead.")
                return
            end
            StaticPopupDialogs.WOWX_REPLACE_CLASS_LIBRARY = {
                text = "Replace the shared class library? This affects every character using these profiles.",
                button1 = "Replace", button2 = "Cancel", timeout = 0, whileDead = 1, hideOnEscape = 1,
                OnAccept = function() UI:ImportSpellDBFromShareText("replace") end,
            }
            StaticPopup_Show("WOWX_REPLACE_CLASS_LIBRARY")
        end)
        frame.spellDBShareButtons.output:SetScript("OnClick", function()
            UI:OpenSpellDBShareInOutputWindow()
        end)
        frame.spellDBShareButtons.loadOutput:SetScript("OnClick", function()
            UI:LoadSpellDBShareFromOutputWindow()
        end)

        frame.navOrder[#frame.navOrder + 1] = frame.spellDBShareButtons.export
        frame.navOrder[#frame.navOrder + 1] = frame.spellDBShareButtons.importMerge
        frame.navOrder[#frame.navOrder + 1] = frame.spellDBShareButtons.importReplace
        frame.navOrder[#frame.navOrder + 1] = frame.spellDBShareButtons.output
        frame.navOrder[#frame.navOrder + 1] = frame.spellDBShareButtons.loadOutput
    end

    frame.barOptions = {}
    local optionSpecs = {
        { key = "toggleProgress", label = "XP/Rep Bar", x = 266, y = -202, width = 140, click = function() if GPX.VisualBar then GPX.VisualBar:Slash("progress") end UI:Refresh() end },
    }

    for _, spec in ipairs(optionSpecs) do
        local button = CreateFrame("Button", nil, actionPanel, "UIPanelButtonTemplate")
        button:SetWidth(spec.width or 104)
        button:SetHeight(30)
        button:SetPoint("TOPLEFT", actionPanel, "TOPLEFT", spec.x, spec.y or -202)
        button:SetText(spec.label)
        button:SetScript("OnClick", spec.click)
        frame.barOptions[spec.key] = button
        frame.navOrder[#frame.navOrder + 1] = button
    end

    frame.mappingButtons = {}
    local mappingFields = {
        { field = "jump", label = "Confirm / Jump" },
        { field = "menu", label = "Menu" },
        { field = "look", label = "Look" },
        { field = "mod1", label = "Mod 1" },
        { field = "mod2", label = "Mod 2" },
        { field = "mod3", label = "Mod 3" },
        { field = "action1", label = "Action 1" },
        { field = "action2", label = "Action 2" },
        { field = "action3", label = "Action 3" },
        { field = "action4", label = "Action 4" },
        { field = "action5", label = "Action 5" },
        { field = "action6", label = "Action 6" },
        { field = "action7", label = "Action 7" },
        { field = "action8", label = "Action 8" },
        { field = "action9", label = "Action 9" },
        { field = "action10", label = "Action 10" },
        { field = "action11", label = "Action 11" },
        { field = "action12", label = "Action 12" },
    }

    for index, entry in ipairs(mappingFields) do
        local button = CreateFrame("Button", nil, inputPanel, "UIPanelButtonTemplate")
        button:SetWidth(154)
        button:SetHeight(22)
        button.field = entry.field
        button.baseLabel = entry.label
        button:SetScript("OnClick", function(self)
            UI:StartInputCapture(self.field)
        end)
        frame.mappingButtons[entry.field] = button
        frame.navOrder[#frame.navOrder + 1] = button
    end

    local keyCapture = CreateFrame("Frame", nil, frame)
    keyCapture:SetWidth(8)
    keyCapture:SetHeight(8)
    keyCapture:SetPoint("TOPLEFT", inputPanel, "TOPLEFT", 2, -2)
    keyCapture:EnableKeyboard(false)
    keyCapture:SetScript("OnKeyDown", function(_, key)
        UI:HandleCapturedKey(key)
    end)

    local footer = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    footer:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 150, 10)
    footer:SetWidth(500)
    footer:SetJustifyH("LEFT")
    footer:SetText("Layout Edit moves surfaces. Button Edit allows action placement.")

    self.frame = frame
    self.frame.statusText = statusText
    self.frame.bindingText = bindingText
    self.frame.inputHint = inputHint
    self.frame.utilityHint = utilityHint
    self.frame.keyCapture = keyCapture
    self.frame.setTab = setTab
    self.frame.profileNameBox = profileNameBox
    self.frame.currentProfileText = currentProfileText
    self.frame.navOrder[#self.frame.navOrder + 1] = tabGeneral
    self.frame.navOrder[#self.frame.navOrder + 1] = tabProfiles
    self.frame.navOrder[#self.frame.navOrder + 1] = tabClasses
    self.frame.navOrder[#self.frame.navOrder + 1] = tabController
    self.frame.navOrder[#self.frame.navOrder + 1] = tabUnits
    setTab("general")

    if GPX.UIMode then
        GPX.UIMode:RegisterContext("settings", {
            label = "Control Center",
            getItems = function()
                local visible = {}
                for _, item in ipairs(UI.frame and UI.frame.navOrder or {}) do
                    if item and item:IsVisible() and (not item.IsEnabled or item:IsEnabled() == 1 or item:IsEnabled() == true) then
                        visible[#visible + 1] = item
                    end
                end
                return visible
            end,
            onFocus = function(_, item)
                local scroll = UI.frame and UI.frame.classesScroll
                if not scroll or not scroll:IsVisible() then return end
                local parent = item
                while parent and parent ~= classesPanel do parent = parent:GetParent() end
                if not parent then return end
                local top, bottom = item:GetTop(), item:GetBottom()
                local viewTop, viewBottom = scroll:GetTop(), scroll:GetBottom()
                if not (top and bottom and viewTop and viewBottom) then return end
                local offset = scroll:GetVerticalScroll() or 0
                if top > viewTop then
                    scroll:SetVerticalScroll(math.max(0, offset - (top - viewTop) - 8))
                elseif bottom < viewBottom then
                    scroll:SetVerticalScroll(math.min(scroll:GetVerticalScrollRange() or 0, offset + (viewBottom - bottom) + 8))
                end
            end,
            columns = 3,
            isAvailable = function()
                return UI.frame and UI.frame:IsShown()
            end,
            getIndicatorText = function(_, baseText)
                local hint = "Use Focus Bar or Open Spellbook to go deeper."
                if baseText and baseText ~= "" then
                    return hint .. "   " .. baseText
                end
                return hint
            end,
            onCancel = function()
                if UI.frame then
                    UI.frame:Hide()
                end
            end,
        })
    end
end

function UI:RefreshUtilityButtons()
    if not self.frame then
        return
    end

    local profile = GPX:GetProfile()
    local setup = profile and profile.setup or nil

    local controllerEnabled = GPX:IsControllerEnabled()
    local controllerCfg = GPX:GetControllerConfig()
    if self.frame.controllerEnable then
        self.frame.controllerEnable:SetText(controllerEnabled and "Controller: On" or "Controller: Off")
    end
    if self.frame.mouseLookMode then
        if controllerEnabled then
            local modeText = "Move"
            if controllerCfg.mouseLookMode == "platformer" then
                modeText = "On"
            elseif controllerCfg.mouseLookMode == "off" then
                modeText = "Off"
            end
            self.frame.mouseLookMode:SetText("Mouselook: " .. modeText)
            self.frame.mouseLookMode:Show()
        else
            self.frame.mouseLookMode:Hide()
        end
    end

    if self.frame.styleButtons then
        local styleId = setup and (setup.deviceId or setup.inputStyle) or "keyboard"
        for _, button in ipairs(self.frame.styleButtons) do
            if controllerEnabled then
                local isSelected = button.styleId == styleId
                button:SetText(button.baseLabel .. (isSelected and " *" or ""))
                button:Enable()
                button:SetAlpha(1.0)
                button:Show()
            else
                button:Hide()
            end
        end
    end

    if self.frame.utilityHint then
        if controllerEnabled then
            self.frame.utilityHint:SetText("Choose your controller label style below. AntiMicroX maps physical buttons to these keys.")
        else
            self.frame.utilityHint:SetText("Controller integration is disabled. Enable above to access controller label and mapping options.")
        end
    end

    if self.frame.barOptions and GPX.db and GPX.db.ui and GPX.db.ui.visualBar then
        local cfg = GPX.db.ui.visualBar
        if self.frame.barOptions.microSmaller then
            self.frame.barOptions.microSmaller:SetText("Micro -")
            self.frame.barOptions.microBigger:SetText("Micro +")
        end
        if self.frame.barOptions.stanceSmaller then
            self.frame.barOptions.stanceSmaller:SetText("Stance -")
            self.frame.barOptions.stanceBigger:SetText("Stance +")
        end
        if self.frame.barOptions.petSmaller then
            self.frame.barOptions.petSmaller:SetText("Pet -")
            self.frame.barOptions.petBigger:SetText("Pet +")
        end
        if self.frame.barOptions.toggleProgress then
            self.frame.barOptions.toggleProgress:SetText((cfg.showProgress ~= false) and "XP/Rep: On" or "XP/Rep: Off")
        end
    end
end

function UI:RefreshSystemsPanel()
    if not self.frame or not self.frame.systemCheckboxes then
        return
    end

    local enabledCount = 0
    local totalCount = 0

    for _, spec in ipairs(self:GetSystemSpecs()) do
        local check = self.frame.systemCheckboxes[spec.id]
        if check then
            local enabled = GPX:IsSystemEnabled(spec.id)
            check:SetChecked(enabled and 1 or nil)

            totalCount = totalCount + 1
            if enabled then
                enabledCount = enabledCount + 1
            end

            if check.locked then
                check:Disable()
                check:SetAlpha(0.75)
                if check.label then
                    check.label:SetText(spec.label .. " (required)")
                end
            else
                check:Enable()
                check:SetAlpha(1.0)
                if check.label then
                    check.label:SetText(spec.label)
                end
            end
        end
    end

    if self.frame.systemsStatus then
        self.frame.systemsStatus:SetText("Enabled systems: " .. tostring(enabledCount) .. "/" .. tostring(totalCount))
    end
end

function UI:RefreshProfilePanel()
    if not self.frame then
        return
    end

    local visualBar = GPX.VisualBar
    if not self.frame.profilePanel or not visualBar then
        return
    end

    local activeName = visualBar.GetLayoutProfileName and visualBar:GetLayoutProfileName() or "default"
    local names = visualBar.GetLayoutProfileNames and visualBar:GetLayoutProfileNames() or {}
    local activeProfile = visualBar.GetLayoutProfiles and visualBar:GetLayoutProfiles()[activeName] or nil
    local inputMode = activeProfile and activeProfile.inputMode or "unknown"
    if self.frame.currentProfileText then
        self.frame.currentProfileText:SetText("Active: " .. tostring(activeName) .. "  |  " .. tostring(inputMode) .. "  |  Saved: " .. tostring(#names))
    end
    if self.frame.profileNameBox and (not self.captureField) then
        if (self.frame.profileNameBox:GetText() == nil or self.frame.profileNameBox:GetText() == "")
            and not self.frame.profileNameBox:HasFocus() then
            self.frame.profileNameBox:SetText(activeName)
        end
    end
    if self.frame.profileButtons then
        local hasName = self.frame.profileNameBox and self.frame.profileNameBox:GetText() and self.frame.profileNameBox:GetText() ~= ""
        if self.frame.profileButtons.saveProfile then
            self.frame.profileButtons.saveProfile:Enable()
            self.frame.profileButtons.saveProfile:SetText("Save")
        end
        if self.frame.profileButtons.loadProfile then
            self.frame.profileButtons.loadProfile:Enable()
        end
        if self.frame.profileButtons.newProfile then
            SetFrameEnabled(self.frame.profileButtons.newProfile, hasName)
        end
        if self.frame.profileButtons.deleteProfile then
            SetFrameEnabled(self.frame.profileButtons.deleteProfile, hasName and self.frame.profileNameBox:GetText() ~= "default")
        end
    end

    local classToken = self:GetDetectedResourceClass() or "UNKNOWN"
    local profileId = self:GetSelectedClassProfileId()
    local classProfile = self:GetSelectedClassProfile()
    if self.frame.profileClassText then
        local displayName = classProfile and (classProfile.displayName or profileId) or (profileId or "none")
        self.frame.profileClassText:SetText(
            "Editing class: " .. tostring(displayName)
            .. "  |  Applied: " .. tostring(GPX:GetActiveClassProfileId() or "none")
            .. "  |  Detected: " .. tostring(classToken)
        )
    end

    local order = self:GetClassProfileOrder()
    local hasProfiles = #order > 0
    if self.frame.profileClassPrev then
        SetFrameEnabled(self.frame.profileClassPrev, hasProfiles and #order > 1)
    end
    if self.frame.profileClassNext then
        SetFrameEnabled(self.frame.profileClassNext, hasProfiles and #order > 1)
    end
    if self.frame.profileClassUsePlayer then
        SetFrameEnabled(self.frame.profileClassUsePlayer, classToken ~= "")
    end
end

-- Resource-class detection is independent from action paging and supports custom realms
-- that report a stock token as the second return from UnitClass.
local resourceClasses = {}
for token in string.gmatch("BARBARIAN WITCHDOCTOR DEMONHUNTER WITCHHUNTER STORMBRINGER FLESHWARDEN GUARDIAN MONK SONOFARUGAL RANGER CHRONOMANCER NECROMANCER PYROMANCER CULTIST STARCALLER SUNCLERIC TINKER PROPHET REAPER TEMPLAR WILDWALKER SPIRITMAGE RUNEMASTER", "%S+") do
    resourceClasses[token] = true
end
function UI:GetDetectedResourceClass()
    local localized, token = UnitClass("player")
    localized = string.upper(tostring(localized or "")):gsub("[%s%-]", "")
    token = string.upper(tostring(token or "")):gsub("[%s%-]", "")
    if resourceClasses[localized] then return localized end
    if resourceClasses[token] then return token end
    if token ~= "" then return token end
    return localized ~= "" and localized or nil
end

function UI:GetClassProfileOrder()
    local profiles = GPX:GetClassProfiles() or {}
    local order = {}
    for token in pairs(profiles) do
        order[#order + 1] = token
    end
    table.sort(order)
    return order
end

function UI:GetSelectedClassProfileId()
    local active = self.selectedClassProfileId
    local profiles = GPX:GetClassProfiles() or {}
    if active and profiles[active] then
        return active
    end

    local classToken = self:GetDetectedResourceClass()
    if classToken and profiles[classToken] then
        self.selectedClassProfileId = classToken
        return classToken
    end
    local fromDB = GPX:GetActiveClassProfileId()
    if fromDB and profiles[fromDB] then
        self.selectedClassProfileId = fromDB
        return fromDB
    end
    return nil
end

function UI:GetSelectedClassProfile()
    local id = self:GetSelectedClassProfileId()
    local profiles = GPX:GetClassProfiles() or {}
    return id and profiles[id] or nil
end

function UI:SelectClassProfile(profileId)
    local key = string.upper(trimText(profileId))
    if key == "" then
        return false
    end

    local profiles = GPX:GetClassProfiles() or {}
    if not profiles[key] then
        return false
    end

    self.selectedClassProfileId = key
    self.selectedReactiveRow = nil
    self.reactiveOffset = 0
    self.selectedResourceIndex = nil
    self:RefreshClassesPanel()
    return true
end

function UI:EnsureDetectedResourceProfile(shouldCreate)
    local classToken = string.upper(trimText(self:GetDetectedResourceClass() or ""))
    if classToken == "" then
        return false
    end

    local profiles = GPX:GetClassProfiles() or {}
    if not profiles[classToken] and shouldCreate ~= false then
        GPX:EnsureClassProfile(classToken, classToken, classToken)
        profiles = GPX:GetClassProfiles() or {}
        local presets = WoWXSystems and WoWXSystems.ResourcePresets
        if presets and presets.GetClassSuggestions then
            for _, definition in ipairs(presets:GetClassSuggestions(classToken)) do
                GPX:AddClassProfileResource(classToken, definition)
            end
        end
    end

    if not profiles[classToken] then
        return false
    end

    return classToken
end

function UI:SyncSelectedClassProfileToPlayer(shouldCreate)
    local classToken = self:EnsureDetectedResourceProfile(shouldCreate)
    if not classToken then return false end
    GPX:SetActiveClassProfileId(classToken)
    return self:SelectClassProfile(classToken)
end

function UI:CreateClassProfileFromInput()
    if not self.frame or not self.frame.classNewTokenBox then
        return
    end

    local token = string.upper(trimText(self.frame.classNewTokenBox:GetText()))
    if token == "" then
        GPX:Print("Enter a class token first, e.g. REAPER.")
        return
    end

    local ok = GPX:EnsureClassProfile(token, token, token)
    if not ok then
        GPX:Print("Unable to add class profile: " .. tostring(token))
        return
    end

    self.frame.classNewTokenBox:SetText("")
    self:SelectClassProfile(token)
    GPX:Print("Class profile ready: " .. tostring(token))
end

function UI:GetSelectedResourceIndex()
    local profile = self:GetSelectedClassProfile()
    local resources = profile and profile.resources or nil
    if type(resources) ~= "table" or #resources < 1 then
        self.selectedResourceIndex = nil
        return nil
    end

    local index = tonumber(self.selectedResourceIndex)
    if not index or index < 1 or index > #resources then
        index = 1
    end
    self.selectedResourceIndex = index
    return index
end

function UI:GetSelectedResource()
    local profile = self:GetSelectedClassProfile()
    local resources = profile and profile.resources or nil
    local index = self:GetSelectedResourceIndex()
    if not resources or not index then
        return nil, nil
    end
    return resources[index], index
end

function UI:CycleSelectedResource(delta)
    local profile = self:GetSelectedClassProfile()
    local resources = profile and profile.resources or nil
    if type(resources) ~= "table" or #resources < 1 then
        self.selectedResourceIndex = nil
        self:RefreshClassesPanel()
        return
    end

    local index = self:GetSelectedResourceIndex() or 1
    local nextIndex = index + (tonumber(delta) or 0)
    if nextIndex < 1 then
        nextIndex = #resources
    elseif nextIndex > #resources then
        nextIndex = 1
    end

    self.selectedResourceIndex = nextIndex
    self:RefreshClassesPanel()
end

function UI:CaptureAuraSnapshot()
    if not UnitAura then return end
    local entries = {}
    for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
        for index = 1, 40 do
            local name, _, _, count, _, duration, _, _, _, _, spellID = UnitAura("player", index, filter)
            if not name then break end
            entries[#entries + 1] = filter .. " " .. tostring(name) .. " | ID " .. tostring(spellID or "?")
                .. " | stacks " .. tostring(count or 0) .. " | duration " .. tostring(duration or 0)
        end
    end
    table.sort(entries)
    local snapshot = #entries > 0 and table.concat(entries, "; ") or "(no auras)"
    if snapshot == self.lastAuraSnapshot then return end
    self.lastAuraSnapshot = snapshot
    self.auraHistory = self.auraHistory or {}
    self.auraHistory[#self.auraHistory + 1] = string.format("%.1fs: %s", GetTime() - self.auraRecordingStart, snapshot)
    if #self.auraHistory > 40 then table.remove(self.auraHistory, 1) end
end

function UI:ToggleAuraRecording()
    if self.auraRecording then
        self.auraRecording = false
        self.auraRecorder:UnregisterEvent("UNIT_AURA")
        GPX:Print("Aura recording stopped. Use Inspect Auras to view it.")
        return
    end
    self.auraHistory, self.lastAuraSnapshot = {}, nil
    self.auraRecordingStart = GetTime()
    self.auraRecording = true
    if not self.auraRecorder then
        self.auraRecorder = CreateFrame("Frame")
        self.auraRecorder:SetScript("OnEvent", function(_, _, unit)
            if unit == "player" then UI:CaptureAuraSnapshot() end
        end)
    end
    self.auraRecorder:RegisterEvent("UNIT_AURA")
    self:CaptureAuraSnapshot()
    GPX:Print("Aura recording started. Build resources, then stop and inspect.")
end

function UI:InspectPlayerAuras()
    local lines = { "Player aura snapshot (use spell IDs in resource definitions):" }
    if not UnitAura then
        lines[#lines + 1] = "UnitAura is not available on this client."
    else
        for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
            lines[#lines + 1] = "-- " .. filter .. " --"
            local found = false
            for index = 1, 40 do
                local name, _, _, count, _, duration, _, caster, _, _, spellID = UnitAura("player", index, filter)
                if not name then break end
                found = true
                lines[#lines + 1] = tostring(name) .. " | ID " .. tostring(spellID or "?")
                    .. " | stacks " .. tostring(count or 0) .. " | duration " .. tostring(duration or 0)
                    .. " | caster " .. tostring(caster or "?")
            end
            if not found then lines[#lines + 1] = "(none)" end
        end
    end
    if self.auraHistory and #self.auraHistory > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "Recorded aura changes (latest 40):"
        for _, entry in ipairs(self.auraHistory) do lines[#lines + 1] = entry end
    end
    GPX:SetOutputWindowLines(lines, "Player Auras", true)
end

function UI:BuildResourcePreviewLines(resource)
    if type(resource) ~= "table" then return { "Preview: no resource selected." }, nil end
    local _, icon = getAuraStackByID("player", resource.auraID, resource.filter)
    local lines = { "Saved preview: " .. tostring(resource.label or resource.id or "Resource") }
    local value, maximum
    if GPX.UnitFrames and GPX.UnitFrames.GetResourceValue then
        value, maximum = GPX.UnitFrames:GetResourceValue(resource)
    end
    if value ~= nil and maximum then
        lines[#lines + 1] = string.format("Value: %.2f / %.2f", value, maximum)
        lines[#lines + 1] = "Display: " .. tostring(resource.displayType or "bar")
        if resource.displayType == "fragments" then
            lines[#lines + 1] = "Full: " .. math.floor(value) .. "   Partial: " .. string.format("%.2f", value - math.floor(value))
        end
    else
        lines[#lines + 1] = "No readable value. Check the source and maximum."
    end
    lines[#lines + 1] = "Aura ID: " .. tostring(resource.auraID or "none")
    return lines, icon
end

function UI:SaveSelectedResourceEdit()
    local profileId = self:GetSelectedClassProfileId()
    local resource, index = self:GetSelectedResource()
    local inspector = self.frame and self.frame.resourceInspector or nil
    if not profileId or not resource or not index or not inspector then
        return
    end

    local nextValue = GPX.DeepCopy and GPX:DeepCopy(resource) or {}
    if not GPX.DeepCopy then
        for key, value in pairs(resource) do
            nextValue[key] = value
        end
    end

    local nextID = trimText(inspector.idBox:GetText())
    if nextID ~= "" then
        nextValue.id = nextID
    end

    local displayName = trimText(inspector.nameBox:GetText())
    if displayName ~= "" then nextValue.label = displayName end
    nextValue.filter = inspector.filterButton.filter or "HELPFUL"
    local function readId(box, label)
        local text = trimText(box:GetText())
        if text == "" then return nil, true end
        local value = tonumber(text)
        if not value or value < 1 or value ~= math.floor(value) then
            GPX:Print(label .. " must be a positive whole number or blank.")
            return nil, false
        end
        return value, true
    end
    local nextAuraID, valid = readId(inspector.auraBox, "Aura ID")
    if not valid then return end
    local secondaryID; secondaryID, valid = readId(inspector.secondaryAuraBox, "Alt Aura ID")
    if not valid then return end
    local fragmentID; fragmentID, valid = readId(inspector.fragmentBox, "Fragment spell ID")
    if not valid then return end
    local infusionID; infusionID, valid = readId(inspector.infusionBox, "Infusion spell ID")
    if not valid then return end
    local modifierID; modifierID, valid = readId(inspector.modifierAuraBox, "Bonus Aura ID")
    if not valid then return end
    local percentText = trimText(inspector.modifierPercentBox:GetText())
    local percent = toNumberOrNil(percentText)
    if percentText ~= "" and (not percent or percent < 0) then
        GPX:Print("Bonus per stack must be a non-negative number or blank.")
        return
    end
    nextValue.modifierAuraID = modifierID
    nextValue.modifierPerStack = percent
    if inspector.colorButton.color then nextValue.color = GPX:DeepCopy(inspector.colorButton.color) end
    nextValue.showCountdown = inspector.countdownCheck:GetChecked() and true or false
    nextValue.auraID = nextAuraID
    nextValue.secondaryAuraID = secondaryID
    if nextAuraID then
        nextValue.sourceType = "aura"
        nextValue.engineResource = nil
    end

    local nextMax = toNumberOrNil(inspector.maxBox:GetText())
    if (trimText(inspector.maxBox:GetText()) ~= "" and not nextMax) or (nextMax and nextMax <= 0) then
        GPX:Print("Maximum must be greater than zero.")
        return
    end
    local divideBy = toNumberOrNil(inspector.divideBox:GetText())
    if (trimText(inspector.divideBox:GetText()) ~= "" and not divideBy) or (divideBy and (divideBy < 1 or divideBy ~= math.floor(divideBy))) then
        GPX:Print("Fragments per pip must be a positive whole number.")
        return
    end
    nextValue.maxValue = nextMax
    nextValue.fragmentSpellID = fragmentID
    nextValue.infusionSpellID = infusionID
    nextValue.fragmentDivideBy = divideBy
    nextValue.useCount = inspector.useCountCheck:GetChecked() and true or false

    local fragmentsChecked = inspector.fragmentsCheck:GetChecked() and true or false
    local pipChecked = inspector.pipCheck:GetChecked() and true or false
    if fragmentsChecked then
        nextValue.displayType = "fragments"
    elseif pipChecked then
        nextValue.displayType = "pips"
    else
        nextValue.displayType = "bar"
    end

    if trimText(nextValue.label or "") == "" then
        nextValue.label = nextValue.id or "Resource"
    end

    local ok = GPX:UpdateClassProfileResource(profileId, index, nextValue)
    if not ok then
        GPX:Print("Unable to save resource row " .. tostring(index) .. ".")
        return
    end

    GPX:Print("Saved resource: " .. tostring(nextValue.label or nextValue.id or index))
    inspector.loadedResource = nil
    self:RefreshClassesPanel()
end

function UI:CycleSelectedClassProfile(delta)
    local order = self:GetClassProfileOrder()
    if #order == 0 then
        return
    end

    local current = self:GetSelectedClassProfileId()
    local index = 1
    for i, token in ipairs(order) do
        if token == current then
            index = i
            break
        end
    end

    local nextIndex = index + (tonumber(delta) or 0)
    if nextIndex < 1 then
        nextIndex = #order
    elseif nextIndex > #order then
        nextIndex = 1
    end

    self.selectedClassProfileId = order[nextIndex]
    self.selectedReactiveRow = nil
    self.selectedResourceIndex = nil
    self:RefreshClassesPanel()
end

function UI:SaveSelectedClassDisplayName()
    local profileId = self:GetSelectedClassProfileId()
    if not profileId or not self.frame or not self.frame.classNameBox then
        return
    end

    local text = trimText(self.frame.classNameBox:GetText())
    if text == "" then
        text = profileId
    end

    if GPX:SetClassProfileDisplayName(profileId, text) then
        GPX:Print("Class profile renamed: " .. tostring(text))
    end
    self:RefreshClassesPanel()
end

function UI:AddSuggestedResources()
    local id = self:GetSelectedClassProfileId()
    local profile = self:GetSelectedClassProfile()
    local presets = WoWXSystems and WoWXSystems.ResourcePresets
    if not id or not profile or not presets or not presets.GetClassSuggestions then return end
    local suggestions = presets:GetClassSuggestions(profile.classToken or id)
    local existing, added = {}, 0
    for _, row in ipairs(profile.resources or {}) do if row.id then existing[row.id] = true end end
    for _, row in ipairs(suggestions) do
        if not existing[row.id] and GPX:AddClassProfileResource(id, row) then
            existing[row.id] = true; added = added + 1
        end
    end
    GPX:Print(added > 0 and ("Added " .. added .. " suggested resource(s); verify their IDs on this server.") or "No new suggestions for this class.")
    self:RefreshClassesPanel()
end

function UI:AddCoreResourceToSelected(engineResource, label, color)
    local profileId = self:GetSelectedClassProfileId()
    if not profileId then
        return
    end

    local definition = {
        id = string.lower(tostring(profileId)) .. "_" .. tostring(engineResource),
        label = tostring(label),
        displayType = "bar",
        sourceType = "engine",
        engineResource = tostring(engineResource),
        minValue = 0,
        startsAtZero = true,
        color = color,
    }

    if GPX:AddClassProfileResource(profileId, definition) then
        GPX:Print("Added resource: " .. tostring(label))
    end
    self:RefreshClassesPanel()
end

function UI:RemoveLastResourceFromSelected()
    local profileId = self:GetSelectedClassProfileId()
    local profile = self:GetSelectedClassProfile()
    if not profileId or not profile or type(profile.resources) ~= "table" then
        return
    end

    if #profile.resources < 1 then
        return
    end
    GPX:RemoveClassProfileResource(profileId, self:GetSelectedResourceIndex())
    self.selectedResourceIndex = nil
    self:RefreshClassesPanel()
end

function UI:BeginReactiveEdit(index)
    local profile = self:GetSelectedClassProfile()
    if not profile or type(profile.reactiveSpells) ~= "table" then
        return
    end
    local row = profile.reactiveSpells[index]
    if not row or not self.frame or not self.frame.reactiveInput then
        return
    end
    self.selectedReactiveRow = index
    self.frame.reactiveInput:SetText(tostring(row.spellID or ""))
    self:RefreshClassesPanel()
end

function UI:CommitReactiveEdit()
    local profileId = self:GetSelectedClassProfileId()
    if not profileId or not self.frame or not self.frame.reactiveInput then
        return
    end

    local spellID = tonumber(trimText(self.frame.reactiveInput:GetText()))
    if not spellID then
        GPX:Print("Reactive spell requires a numeric spell ID.")
        return
    end

    if self.selectedReactiveRow then
        GPX:UpdateClassProfileReactiveSpell(profileId, self.selectedReactiveRow, spellID)
    else
        GPX:AddClassProfileReactiveSpell(profileId, spellID)
    end

    local profile = self:GetSelectedClassProfile()
    if not self.selectedReactiveRow and profile and profile.reactiveSpells then
        self.reactiveOffset = math.max(0, math.floor((#profile.reactiveSpells - 1) / 4) * 4)
    end
    self.selectedReactiveRow = nil
    self.frame.reactiveInput:SetText("")
    self:RefreshClassesPanel()
end

function UI:DeleteReactiveSpell(index)
    local profileId = self:GetSelectedClassProfileId()
    if not profileId then
        return
    end

    GPX:RemoveClassProfileReactiveSpell(profileId, index)
    if self.selectedReactiveRow == index then
        self.selectedReactiveRow = nil
        if self.frame and self.frame.reactiveInput then
            self.frame.reactiveInput:SetText("")
        end
    end
    self:RefreshClassesPanel()
end

function UI:ShowReactiveTooltip(index, anchor)
    local profile = self:GetSelectedClassProfile()
    if not profile or type(profile.reactiveSpells) ~= "table" then
        return
    end
    local row = profile.reactiveSpells[index]
    if not row then
        return
    end

    local spellID = tonumber(row.spellID)
    local spellName = spellID and GetSpellInfo(spellID) or nil
    GameTooltip:SetOwner(anchor, "ANCHOR_RIGHT")
    GameTooltip:AddLine(spellName or "Reactive Spell")
    GameTooltip:AddLine("Spell ID: " .. tostring(spellID or "?"), 0.85, 0.85, 0.95)
    GameTooltip:Show()
end

function UI:GetSpellDBShareText()
    if not self.frame or not self.frame.spellDBShareEdit then
        return ""
    end
    return tostring(self.frame.spellDBShareEdit:GetText() or "")
end

function UI:SetSpellDBShareText(text)
    if not self.frame or not self.frame.spellDBShareEdit then
        return
    end
    self.frame.spellDBShareEdit:SetText(tostring(text or ""))
    self.frame.spellDBShareEdit:SetCursorPosition(0)
end

function UI:ExportSpellDBToShareText()
    if not GPX or not GPX.ExportSpellDBText then
        GPX:Print("SpellDB export is unavailable.")
        return
    end

    local text = GPX:ExportSpellDBText()
    if not text or text == "" then
        GPX:Print("SpellDB export is empty.")
        return
    end

    self:SetSpellDBShareText(text)
    if self.frame and self.frame.spellDBShareStatus then
        self.frame.spellDBShareStatus:SetText("SpellDB exported to share box. Copy with Ctrl+C.")
    end
end

function UI:ImportSpellDBFromShareText(mode)
    local text = self:GetSpellDBShareText()
    if trimText(text) == "" then
        GPX:Print("Share box is empty. Paste SpellDB text first.")
        return
    end

    local importMode = tostring(mode or "merge")
    local ok, result = GPX:ImportSpellDBText(text, importMode)
    if not ok then
        GPX:Print("SpellDB import failed: " .. tostring(result))
        if self.frame and self.frame.spellDBShareStatus then
            self.frame.spellDBShareStatus:SetText("Import failed: " .. tostring(result))
        end
        return
    end

    if self.frame and self.frame.spellDBShareStatus then
        self.frame.spellDBShareStatus:SetText("Import complete: " .. tostring(result.importedProfiles or 0) .. " profile(s), mode=" .. tostring(result.mode or importMode))
    end
    GPX:Print("SpellDB import complete: " .. tostring(result.importedProfiles or 0) .. " profile(s).")
    self.selectedReactiveRow = nil
    self:RefreshClassesPanel()
end

function UI:OpenSpellDBShareInOutputWindow()
    local text = self:GetSpellDBShareText()
    if trimText(text) == "" then
        GPX:Print("Share box is empty. Export or paste text first.")
        return
    end

    local lines = {}
    for line in string.gmatch(text, "[^\n]+") do
        lines[#lines + 1] = line
    end
    GPX:SetOutputWindowLines(lines, "SpellDB Share", true)
    if self.frame and self.frame.spellDBShareStatus then
        self.frame.spellDBShareStatus:SetText("Sent share text to output window.")
    end
end

function UI:LoadSpellDBShareFromOutputWindow()
    if not GPX or not GPX.GetOutputWindowText then
        GPX:Print("Output window bridge is unavailable.")
        return
    end

    local text = GPX:GetOutputWindowText()
    if trimText(text) == "" then
        GPX:Print("Output window is empty.")
        return
    end

    local headerPos = string.find(text, "WOWX_SPELLDB_V1", 1, true)
    if headerPos then
        text = string.sub(text, headerPos)
    end

    self:SetSpellDBShareText(text)
    if self.frame and self.frame.spellDBShareStatus then
        self.frame.spellDBShareStatus:SetText("Loaded SpellDB text from output window.")
    end
end

function UI:GetCurrentSpecText()
    if not GetNumTalentTabs or not GetTalentTabInfo then
        return "Unknown"
    end

    local bestName = nil
    local bestPoints = -1
    for tab = 1, (GetNumTalentTabs() or 0) do
        local name, _, points = GetTalentTabInfo(tab)
        local score = tonumber(points) or 0
        if score > bestPoints then
            bestPoints = score
            bestName = name
        end
    end

    return bestName or "Unknown"
end

function UI:RefreshClassesPanel()
    if self.frame and self.frame.nativeChainButton then
        local units = GPX.UnitFrames
        local active = GPX.GetActiveClassProfile and GPX:GetActiveClassProfile()
        local detected = self.GetDetectedResourceClass and self:GetDetectedResourceClass()
        local available = units and units.IsNativeOathChainEnabled and _G.CoAResourceSegmentBar
            and active and active.classToken == "TEMPLAR" and detected == "TEMPLAR"
        if available then
            self.frame.nativeChainButton:SetText(units:IsNativeOathChainEnabled() and "Attach Chain: On" or "Attach Chain: Off")
            self.frame.nativeChainButton:Show()
        else
            self.frame.nativeChainButton:Hide()
        end
    end
    if not self.frame or not self.frame.classesPanel then
        return
    end

    local descriptor = GPX:GetGameTypeDescriptor()
    local classToken = self:GetDetectedResourceClass() or "UNKNOWN"
    local specText = self:GetCurrentSpecText()
    local profileId = self:GetSelectedClassProfileId()
    local profile = self:GetSelectedClassProfile()

    if self.frame.classesStateText then
        self.frame.classesStateText:SetText(
            "Class: " .. tostring(classToken)
            .. "\nSpec: " .. tostring(specText)
            .. "\nRealm: " .. tostring((GetRealmName and GetRealmName()) or "unknown")
            .. "\nApplied to this character: " .. tostring(GPX:GetActiveClassProfileId() or "none")
        )
    end

    if self.frame.classProfileLabel then
        local displayName = profile and profile.displayName or profileId or "none"
        local lockText = (profile and profile.lockedResourceIDs) and " (resource IDs locked)" or ""
        self.frame.classProfileLabel:SetText("Profile: " .. tostring(displayName) .. lockText)
    end

    if self.frame.classDropdown then
        UIDropDownMenu_SetText(self.frame.classDropdown, profile and (profile.displayName or profileId) or "Choose a class")
    end
    if self.frame.classNameBox then
        local desired = profile and (profile.displayName or profileId) or ""
        if trimText(self.frame.classNameBox:GetText()) == "" or not self.frame.classNameBox:HasFocus() then
            self.frame.classNameBox:SetText(desired)
        end
    end

    if self.frame.classAddHint then
        self.frame.classAddHint:SetText("Player: " .. tostring(classToken))
    end

    if self.frame.resourcesText then
        local lines = {}
        local resources = (profile and profile.resources) or {}
        local selected = self:GetSelectedResourceIndex()
        local resource = selected and resources[selected]
        if resource then
            lines[1] = "Selected " .. selected .. "/" .. #resources .. ": " .. tostring(resource.label or resource.id or "Resource")
            lines[2] = "Source: " .. tostring(resource.engineResource or resource.auraID or "custom") .. "   Display: " .. tostring(resource.displayType or "bar")
        else
            lines[1] = "No resources yet. Add one below."
        end
        self.frame.resourcesText:SetText(table.concat(lines, "\n"))
    end

    if self.frame.resourceInspector then
        local inspector = self.frame.resourceInspector
        local resource, selectedIndex = self:GetSelectedResource()
        local resources = (profile and profile.resources) or {}

        if not resource then
            inspector.loadedResource = nil
            inspector.pickText:SetText("No resource")
            inspector.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
            inspector.nameBox:SetText("")
            inspector.filterButton.filter = "HELPFUL"
            inspector.filterButton:SetText("Aura: Helpful")
            inspector.idBox:SetText("")
            inspector.auraBox:SetText("")
            inspector.secondaryAuraBox:SetText("")
            inspector.modifierAuraBox:SetText("")
            inspector.modifierPercentBox:SetText("")
            inspector.countdownCheck:SetChecked(nil)
            inspector.colorButton:LoadColor(nil)
            inspector.maxBox:SetText("")
            inspector.fragmentBox:SetText("")
            inspector.infusionBox:SetText("")
            inspector.divideBox:SetText("")
            inspector.useCountCheck:SetChecked(nil)
            inspector.pipCheck:SetChecked(nil)
            inspector.fragmentsCheck:SetChecked(nil)
            inspector.previewText:SetText("Preview: add/select a resource to inspect pips and fragment math.")
            SetFrameEnabled(inspector.prev, false)
            SetFrameEnabled(inspector.next, false)
            SetFrameEnabled(inspector.saveButton, false)
        else
            local auraIcon = nil
            if resource.auraID then
                local _, icon = getAuraStackByID("player", resource.auraID, resource.filter)
                auraIcon = icon
            end
            if not auraIcon then
                local iconID = tonumber(resource.fragmentSpellID) or tonumber(resource.spellID) or tonumber(resource.infusionSpellID)
                if iconID and GetSpellTexture then
                    auraIcon = GetSpellTexture(iconID)
                end
            end
            inspector.icon:SetTexture(auraIcon or "Interface\\Icons\\INV_Misc_QuestionMark")
            inspector.pickText:SetText("#" .. tostring(selectedIndex) .. "/" .. tostring(#resources))

            -- Routine refreshes must not erase edits while the player is filling the form.
            if inspector.loadedResource ~= resource then
                inspector.loadedResource = resource
                inspector.nameBox:SetText(tostring(resource.label or ""))
                inspector.filterButton.filter = resource.filter or "HELPFUL"
                local filterNames = { HELPFUL = "Helpful", HARMFUL = "Harmful", HARMFUL_OR_HELPFUL = "Both" }
                inspector.filterButton:SetText("Aura: " .. (filterNames[inspector.filterButton.filter] or "Helpful"))
                inspector.idBox:SetText(tostring(resource.id or ""))
                inspector.auraBox:SetText(resource.auraID and tostring(resource.auraID) or "")
                inspector.secondaryAuraBox:SetText(resource.secondaryAuraID and tostring(resource.secondaryAuraID) or "")
                inspector.modifierAuraBox:SetText(resource.modifierAuraID and tostring(resource.modifierAuraID) or "")
                inspector.modifierPercentBox:SetText(resource.modifierPerStack and tostring(resource.modifierPerStack) or "")
                inspector.countdownCheck:SetChecked(resource.showCountdown and 1 or nil)
                inspector.colorButton:LoadColor(resource.color)
                inspector.maxBox:SetText(resource.maxValue and tostring(resource.maxValue) or "")
                inspector.fragmentBox:SetText(resource.fragmentSpellID and tostring(resource.fragmentSpellID) or "")
                inspector.infusionBox:SetText(resource.infusionSpellID and tostring(resource.infusionSpellID) or "")
                inspector.divideBox:SetText(resource.fragmentDivideBy and tostring(resource.fragmentDivideBy) or "")
                local displayType = tostring(resource.displayType or "bar")
                inspector.useCountCheck:SetChecked(resource.useCount and 1 or nil)
                inspector.pipCheck:SetChecked((displayType == "pips" or displayType == "fragments") and 1 or nil)
                inspector.fragmentsCheck:SetChecked(displayType == "fragments" and 1 or nil)
            end

            local previewLines = self:BuildResourcePreviewLines(resource)
            inspector.previewText:SetText(table.concat(previewLines, "\n"))
            SetFrameEnabled(inspector.prev, #resources > 1)
            SetFrameEnabled(inspector.next, #resources > 1)
            SetFrameEnabled(inspector.saveButton, true)
        end
    end

    if self.frame.reactiveRows then
        local reactive = (profile and profile.reactiveSpells) or {}
        local maxOffset = math.max(0, math.floor((#reactive - 1) / 4) * 4)
        local offset = math.min(self.reactiveOffset or 0, maxOffset)
        self.reactiveOffset = offset
        if self.frame.reactivePrev then
            SetFrameEnabled(self.frame.reactivePrev, offset > 0)
            SetFrameEnabled(self.frame.reactiveNext, offset + 4 < #reactive)
            self.frame.reactivePage:SetText("Showing " .. tostring(#reactive == 0 and 0 or offset + 1) .. "-" .. tostring(math.min(offset + 4, #reactive)) .. " of " .. tostring(#reactive))
        end
        for rowIndex, rowFrame in ipairs(self.frame.reactiveRows) do
            rowFrame.entryIndex = offset + rowIndex
            local entry = reactive[rowFrame.entryIndex]
            if entry then
                local spellID = tonumber(entry.spellID)
                local spellName, _, icon
                if spellID and GetSpellInfo then spellName, _, icon = GetSpellInfo(spellID) end
                rowFrame.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
                rowFrame.spellText:SetText((spellName or "Unknown") .. " (" .. tostring(spellID or "?") .. ")")
                rowFrame.editButton:Enable()
                rowFrame.deleteButton:Enable()
                rowFrame:Show()
            else
                rowFrame.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
                rowFrame.spellText:SetText("-")
                rowFrame.editButton:Disable()
                rowFrame.deleteButton:Disable()
                rowFrame:Show()
            end
        end
    end

    if self.frame.reactiveAddButton and self.frame.reactiveEditHint then
        if self.selectedReactiveRow then
            self.frame.reactiveAddButton:SetText("Save Edit")
            self.frame.reactiveEditHint:SetText("Editing row " .. tostring(self.selectedReactiveRow) .. ".")
        else
            self.frame.reactiveAddButton:SetText("Add Reactive")
            self.frame.reactiveEditHint:SetText("Use this panel to build reactives in-game, then share/import via SpellDB Share.")
        end
    end

    if GPX.UnitFrames and GPX.UnitFrames.Update then GPX.UnitFrames:Update() end

    if self.frame.spellDBShareStatus then
        local text = self:GetSpellDBShareText()
        local lineCount = 0
        if text ~= "" then
            lineCount = 1
            for _ in string.gmatch(text, "\n") do
                lineCount = lineCount + 1
            end
        end
        if trimText(self.frame.spellDBShareStatus:GetText() or "") == "" then
            self.frame.spellDBShareStatus:SetText("Share box lines: " .. tostring(lineCount) .. "")
        end
    end
end

function UI:SetControllerStyle(styleId)
    local profile = GPX:GetProfile()
    local setup = GPX:GetOrCreateSetup(profile)
    setup.deviceId = styleId
    setup.inputStyle = styleId

    local ok, err = GPX:ApplySetupFromProfile(profile)
    if not ok and err then
        GPX:Print(err)
    end

    if GPX.VisualBar then
        GPX.VisualBar:UpdateAll()
    end
    self:Refresh()
end

function UI:GetActiveMappingFields()
    local profile = GPX:GetProfile()
    local setup = profile and profile.setup or nil
    local controllerEnabled = GPX:IsControllerEnabled()
    local fields = {}

    if controllerEnabled then
        fields[#fields + 1] = { field = "mod1", label = "Mod 1" }
        fields[#fields + 1] = { field = "mod2", label = "Mod 2" }
        fields[#fields + 1] = { field = "mod3", label = "Mod 3" }

        local actionCount = GPX:GetConfiguredActionButtonCount(setup)
        local labels = GPX:GetCombatSlotLabels(setup and setup.deviceId)
        for slotIndex = 1, actionCount do
            fields[#fields + 1] = {
                field = "action" .. slotIndex,
                label = labels[slotIndex] or ("Action " .. slotIndex),
            }
        end

        return fields
    end

    fields[#fields + 1] = { field = "mod1", label = "Mod 1" }
    fields[#fields + 1] = { field = "mod2", label = "Mod 2" }
    fields[#fields + 1] = { field = "mod3", label = "Mod 3" }

    for slotIndex = 1, 12 do
        fields[#fields + 1] = {
            field = "action" .. slotIndex,
            label = "Action " .. slotIndex,
        }
    end

    return fields
end

function UI:GetCurrentActionKeys(slot)
    local function unmodified(key)
        return not (key:match("^SHIFT%-") or key:match("^CTRL%-") or key:match("^ALT%-"))
    end
    local keys, seen = {}, {}
    local buttonName = "WoWXActionButton" .. tostring(slot)
    local nativeCommand = "ACTIONBUTTON" .. tostring(slot)
    for key, entry in pairs(GPX.appliedBindings or {}) do
        if type(entry) == "table" and not entry.cleared and unmodified(key) then
            local command = tostring(entry.command or "")
            local proxySlot = tonumber(command:match("^CLICK WoWXBindButton_MULTIACTIONBAR%dBUTTON(%d+)%s*$")
                or command:match("^CLICK WoWXBindButton_MULTIACTIONBAR%dBUTTON(%d+):LeftButton$"))
            local matches = command == nativeCommand or command == "CLICK " .. buttonName
                or command == "CLICK " .. buttonName .. ":LeftButton" or proxySlot == tonumber(slot)
            local actual = GetBindingAction and tostring(GetBindingAction(key) or "") or ""
            local expectedButton = command:match("^CLICK ([^:]+)")
            if matches and (entry.mode == "override" or not GetBindingAction
                or (expectedButton and actual:find(expectedButton, 1, true))
                or actual == nativeCommand) then
                keys[#keys + 1] = key; seen[key] = true
            end
        end
    end
    if GetBindingKey then
        for _, command in ipairs({ "CLICK " .. buttonName .. ":LeftButton", nativeCommand }) do
            local first, second = GetBindingKey(command)
            for _, key in ipairs({ first or "", second or "" }) do
                if key ~= "" and unmodified(key) and not seen[key] then
                    keys[#keys + 1] = key; seen[key] = true
                end
            end
        end
    end
    -- The configured key drives WoWX's bar; native secondary keys may also
    -- remain bound, but must not displace it in the main slot label.
    local preferred = self:GetMappingValue("action" .. tostring(slot))
    table.sort(keys, function(a, b)
        if a == preferred then return b ~= preferred end
        if b == preferred then return false end
        return a < b
    end)
    return keys
end

function UI:GetMappingValue(field)
    local slot = getActionSlotForField(field)
    if slot and not GPX:IsControllerEnabled() then
        return GPX:GetKeyboardActionKey(slot) or "--"
    end
    local profile = GPX:GetProfile()
    local setup = profile and profile.setup or nil
    local modifier = tonumber(tostring(field or ""):match("^mod([123])$"))
    if modifier then
        local effective = GPX:GetEffectiveModifierKeys(setup)
        return effective[modifier] or "--"
    end
    if not setup then return "--" end

    if field == "jump" then
        return setup.jumpKey or "--"
    elseif field == "menu" then
        return setup.menuKey or "--"
    elseif field == "look" then
        return setup.lookKey or "--"
    elseif field == "mod1" then
        return (setup.modifiers and setup.modifiers[1]) or "--"
    elseif field == "mod2" then
        return (setup.modifiers and setup.modifiers[2]) or "--"
    elseif field == "mod3" then
        return (setup.modifiers and setup.modifiers[3]) or "--"
    end

    local actionSlot = getActionSlotForField(field)
    if actionSlot and actionSlot >= 1 and actionSlot <= 12 then
        if not GPX:IsControllerEnabled() and actionSlot == 1 and GPX:GetActionKeyBaseSlot(setup) > 1 then
            return setup.jumpKey or "--"
        end
        return GPX:GetSetupActionKey(setup, actionSlot) or "--"
    end
    return "--"
end

function UI:SetMappingValue(field, value)
    if InCombatLockdown and InCombatLockdown() then
        GPX:Print("Change mappings after combat ends.")
        return false
    end
    local slot = getActionSlotForField(field)
    if slot and not GPX:IsControllerEnabled() then
        for other = 1, 12 do
            if other ~= slot and GPX:GetKeyboardActionKey(other) == value then
                GPX:Print("That key is already assigned to slot " .. other .. ". Choose another key first.")
                return false
            end
        end
        local engine = GPX:GetBindingEngineConfig()
        engine.keyboardActionKeys = engine.keyboardActionKeys or {}
        engine.keyboardActionKeys[slot] = value
        self:ScheduleBindingRefresh()
        return true
    end
    local profile = GPX:GetProfile()
    local setup = GPX:GetOrCreateSetup(profile)
    local modifier = tonumber(tostring(field or ""):match("^mod([123])$"))
    if modifier then
        local effective = GPX:GetEffectiveModifierKeys(setup)
        for index = 1, 3 do
            if index ~= modifier and effective[index] == value then
                effective[index] = effective[modifier]
                break
            end
        end
        effective[modifier] = value
        setup.modifiers = effective
    end

    if field == "jump" then
        setup.jumpKey = value
    elseif field == "menu" then
        setup.menuKey = value
    elseif field == "look" then
        setup.lookKey = value
    elseif field == "mod1" then
        setup.modifiers[1] = value
    elseif field == "mod2" then
        setup.modifiers[2] = value
    elseif field == "mod3" then
        setup.modifiers[3] = value
    else
        local actionSlot = getActionSlotForField(field)
        if actionSlot and actionSlot >= 1 and actionSlot <= 12 then
            for otherSlot = 1, 12 do
                if otherSlot ~= actionSlot and self:GetMappingValue("action" .. otherSlot) == value then
                    GPX:Print("That key is already assigned to action " .. otherSlot .. ". Choose another key first.")
                    return false
                end
            end
            if not GPX:IsControllerEnabled() and actionSlot == 1 and GPX:GetActionKeyBaseSlot(setup) > 1 then
                setup.jumpKey = value
            else
                GPX:SetSetupActionKey(setup, actionSlot, value)
            end
        end
    end

    local ok, err = GPX:ApplySetupFromProfile(profile, { deferBindings = true })
    if ok then
        self:ScheduleBindingRefresh()
        return true
    else
        GPX:Print(err or "Failed to update mapping.")
        return false
    end
end

function UI:StartInputCapture(field)
    if not self.frame or not self.frame.keyCapture then
        return
    end

    self.captureField = field
    self.frame.inputHint:SetText("Capturing " .. field .. "... press a key now (ESC cancels)")
    self.frame.keyCapture:EnableKeyboard(true)
end

function UI:HandleCapturedKey(rawKey)
    if not self.captureField then
        return
    end

    local key = normalizeKey(rawKey)
    if not key then
        return
    end

    if key == "ESCAPE" then
        self.captureField = nil
        self.frame.inputHint:SetText("Click a mapping button, then press a key to update labels and optional session overrides.")
        self.frame.keyCapture:EnableKeyboard(false)
        self:Refresh()
        return
    end

    if (self.captureField == "mod1" or self.captureField == "mod2" or self.captureField == "mod3") and key ~= "SHIFT" and key ~= "ALT" and key ~= "CTRL" then
        self.frame.inputHint:SetText("Modifiers must be SHIFT, ALT, or CTRL. Try again.")
        return
    end

    local field = self.captureField
    local applied = self:SetMappingValue(field, key)
    if applied then
        self.frame.inputHint:SetText("Mapped " .. field .. " to " .. key .. ". Click another mapping button to continue.")
    else
        self.frame.inputHint:SetText("Mapping was not changed. Check the chat message and try again.")
    end
    self.captureField = nil
    self.frame.keyCapture:EnableKeyboard(false)
    self:Refresh()
end

function UI:RefreshMappingButtons()
    if not self.frame or not self.frame.mappingButtons then
        return
    end

    local activeFields = self:GetActiveMappingFields()
    local used = {}

    for index, entry in ipairs(activeFields) do
        local button = self.frame.mappingButtons[entry.field]
        if button then
            local col = (index - 1) % 3
            local row = math.floor((index - 1) / 3)
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", self.frame.inputHint:GetParent(), "TOPLEFT", 14 + (col * 164), -68 - (row * 27))
            local slot = getActionSlotForField(entry.field)
            local keys = slot and self:GetCurrentActionKeys(slot) or nil
            local value = keys and (keys[1] or "--") or self:GetMappingValue(entry.field)
            local title = slot and ("Slot " .. slot) or entry.label
            local short = tostring(value)
            if #short > 12 then short = string.sub(short, 1, 10) .. ".." end
            button:SetText(title .. ": " .. short)
            button.mappingDetails = title .. "\nCurrent: " .. (keys and (#keys > 0 and table.concat(keys, ", ") or "Not bound") or tostring(value))
                .. "\nConfigured: " .. tostring(self:GetMappingValue(entry.field)) .. "\nClick to change."
            button:SetScript("OnEnter", function(selfButton)
                GameTooltip:SetOwner(selfButton, "ANCHOR_RIGHT")
                for line in string.gmatch(selfButton.mappingDetails or "", "[^\n]+") do GameTooltip:AddLine(line) end
                GameTooltip:Show()
            end)
            button:SetScript("OnLeave", function() GameTooltip:Hide() end)
            button:Enable()
            button:SetAlpha(1.0)
            button:Show()
            used[entry.field] = true
        end
    end

    for field, button in pairs(self.frame.mappingButtons) do
        if not used[field] then
            button:Hide()
        end
    end
end

function UI:BuildBindingSummary()
    local profile = GPX:GetProfile()
    local setup = profile and profile.setup or nil
    if not profile or not profile.bindings or not setup then
        local lines = { "Current active action keys:" }
        for slot = 1, 12 do
            local keys = self:GetCurrentActionKeys(slot)
            lines[#lines + 1] = "Slot " .. slot .. ": " .. (#keys > 0 and table.concat(keys, ", ") or "Not bound")
        end
        return table.concat(lines, "\n")
    end

    local style = GPX:GetInputStyle(setup.deviceId)
    local lines = { "Current active action keys:" }
    for slot = 1, 12 do
        local keys = self:GetCurrentActionKeys(slot)
        lines[#lines + 1] = "Slot " .. slot .. ": " .. (#keys > 0 and table.concat(keys, ", ") or "Not bound")
    end
    lines[#lines + 1] = "Configured profile:"

    if GPX:IsControllerEnabled() then
        if setup.jumpKey and setup.jumpKey ~= "" then
            lines[#lines + 1] = "Confirm / Jump  " .. setup.jumpKey
        end
        if setup.lookKey and setup.lookKey ~= "" then
            lines[#lines + 1] = "Hold Look  " .. setup.lookKey .. " -> CAMERAORSELECTORMOVE"
        end
    elseif setup.jumpKey and setup.jumpKey ~= "" then
        lines[#lines + 1] = "Action 1 (Base)  " .. setup.jumpKey .. " -> ACTIONBUTTON1"
    end

    local firstActionSlot = GPX:GetActionKeyBaseSlot(setup)
    local lastActionSlot = GPX:GetConfiguredActionButtonCount(setup)
    for slotIndex = firstActionSlot, lastActionSlot do
        local key = GPX:GetSetupActionKey(setup, slotIndex) or "--"
        lines[#lines + 1] = "Action " .. slotIndex .. " (Base)  " .. key .. " -> ACTIONBUTTON" .. slotIndex
    end

    local mods = setup.modifiers or {}
    local modLabels = style.modifierLabels or { "Modifier 1", "Modifier 2", "Modifier 3" }
    local pages = {
        { name = modLabels[1] or "Modifier 1", key = mods[1], bar = "MULTIACTIONBAR2BUTTON" },
        { name = modLabels[2] or "Modifier 2", key = mods[2], bar = "MULTIACTIONBAR1BUTTON" },
        { name = modLabels[3] or "Modifier 3", key = mods[3], bar = "MULTIACTIONBAR4BUTTON" },
    }

    for _, page in ipairs(pages) do
        if page.key and page.key ~= "" then
            lines[#lines + 1] = "[" .. page.name .. " = " .. page.key .. "] page -> " .. page.bar
        end
    end

    if GPX:IsControllerEnabled() and setup.jumpKey and setup.jumpKey ~= "" then
        local jumpKey = setup.jumpKey
        local mods = setup.modifiers or {}
        local m1 = mods[1] or "SHIFT"
        local m2 = mods[2] or "ALT"
        local m3 = mods[3] or "CTRL"
        lines[#lines + 1] = "Utility (machine-wide): " .. jumpKey .. "=JUMP"
        lines[#lines + 1] = "Utility (machine-wide): " .. m1 .. "-" .. jumpKey .. "=TOGGLEWORLDMAP"
        lines[#lines + 1] = "Utility (machine-wide): " .. m2 .. "-" .. jumpKey .. "=TOGGLECHARACTER0"
        lines[#lines + 1] = "Utility (machine-wide): " .. m3 .. "-" .. jumpKey .. "=TOGGLEBATTLEFIELD"
        lines[#lines + 1] = "Utility (machine-wide): " .. m1 .. "-" .. m2 .. "-" .. jumpKey .. "=TOGGLESOCIAL"
    end

    return table.concat(lines, "\n")
end

function UI:BuildStatusText()
    local profile = GPX:GetProfile()
    local setup = profile and profile.setup or nil
    local descriptor = GPX.GetGameTypeDescriptor and GPX:GetGameTypeDescriptor() or nil
    local mode = GPX.db and GPX.db.enabled and "Enabled" or "Disabled"
    local profileName = profile and (profile.name or GPX.db.profile or "default") or "default"
    local styleId = setup and (setup.inputStyle or setup.deviceId)
    local inputStyle = styleId and GPX:GetInputStyle(styleId).name or "Not calibrated"
    local visualBar = GPX.db and GPX.db.ui and GPX.db.ui.visualBar and GPX.db.ui.visualBar.enabled and "Shown" or "Hidden"
    local layoutLockState = GPX.db and GPX.db.ui and GPX.db.ui.visualBar and GPX.db.ui.visualBar.locked and "Locked" or "Unlocked"
    local buttonLockState = GPX.db and GPX.db.ui and GPX.db.ui.visualBar and GPX.db.ui.visualBar.buttonLocked ~= false and "Locked" or "Unlocked"
    local minimap = GPX.db and GPX.db.ui and GPX.db.ui.minimapButton and GPX.db.ui.minimapButton.enabled and "Shown" or "Hidden"
    local controllerMode = GPX:IsControllerEnabled() and "Enabled" or "Disabled"
    local controllerCfg = GPX:GetControllerConfig()
    local mouseLookMode = "Move"
    if controllerCfg.mouseLookMode == "platformer" then
        mouseLookMode = "On"
    elseif controllerCfg.mouseLookMode == "off" then
        mouseLookMode = "Off"
    end
    local bagsCfg = GPX.db and GPX.db.ui and GPX.db.ui.actionButtons
    local wowxBags = (bagsCfg and bagsCfg.enabled ~= false and bagsCfg.showBags ~= false) and "On" or "Off"
    local lastError = GPX.db and GPX.db.lastError and GPX.db.lastError ~= "" and GPX.db.lastError or "None"
    local gameType = descriptor and descriptor.gameType or "classic"
    local realmType = descriptor and descriptor.realmType or "unknown"
    local expansionType = descriptor and descriptor.expansionType or "wotlk_full"

    return string.format(
        "Mode: %s\nProfile: %s\nGame Type: %s\nRealm Type: %s\nExpansion Type: %s\nInput Style: %s\nController Mode: %s\nMouselook Mode: %s\nVisual Bar: %s\nWoWX Bags: %s\nLayout Edit: %s\nButton Edit: %s\nMinimap Button: %s\nLast Error: %s",
        mode,
        profileName,
        gameType,
        realmType,
        expansionType,
        inputStyle,
        controllerMode,
        mouseLookMode,
        visualBar,
        wowxBags,
        layoutLockState,
        buttonLockState,
        minimap,
        lastError
    )
end

function UI:Refresh()
    if not self.frame then
        return
    end

    self.frame.statusText:SetText(self:BuildStatusText())
    self.frame.bindingText:SetText(self:BuildBindingSummary())
    if self.frame.buttons and self.frame.buttons.lockBar and GPX.db and GPX.db.ui and GPX.db.ui.visualBar then
        self.frame.buttons.lockBar:SetText((GPX.db.ui.visualBar.locked ~= false) and "Layout Edit: Off" or "Layout Edit: On")
    end
    if self.frame.buttons and self.frame.buttons.buttonEdit and GPX.db and GPX.db.ui and GPX.db.ui.visualBar then
        self.frame.buttons.buttonEdit:SetText((GPX.db.ui.visualBar.buttonLocked ~= false) and "Button Lock: On" or "Button Lock: Off")
    end
    if self.frame.buttons and self.frame.buttons.playerFrame and GPX.UnitFrames then
        self.frame.buttons.playerFrame:SetText(GPX.UnitFrames:IsEnabled() and "Player Frame: On" or "Player Frame: Off")
        GPX.UnitFrames:Update()
    end
    if self.frame.unitButtons and GPX.UnitFrames and GPX.UnitFrames.IsOtherFrameEnabled then
        for key, button in pairs(self.frame.unitButtons) do
            button:SetText(button.unitLabel .. (GPX.UnitFrames:IsOtherFrameEnabled(key) and ": On" or ": Off"))
        end
    end
    if self.frame.buttons and self.frame.buttons.toggleBags and GPX.db and GPX.db.ui and GPX.db.ui.actionButtons then
        local cfg = GPX.db.ui.actionButtons
        self.frame.buttons.toggleBags:SetText((cfg.enabled ~= false and cfg.showBags ~= false) and "WoWX Bags: On" or "WoWX Bags: Off")
    end
    if not self.captureField and self.frame.inputHint then
        if GPX:IsControllerEnabled() then
            self.frame.inputHint:SetText("Current mapped keyboard keys are shown. Click a slot to change its mapping.")
        else
            self.frame.inputHint:SetText("Current action keys are shown below. Click a slot to change its mapping.")
        end
    end
    self:RefreshUtilityButtons()
    self:RefreshSystemsPanel()
    self:RefreshProfilePanel()
    self:RefreshClassesPanel()
    self:RefreshMappingButtons()
end

function UI:Open()
    self:CreateFrame()
    self:Refresh()
    self.frame:Show()
    self.frame:Raise()
    if GPX.UIMode then
        GPX.UIMode:Enter("settings")
    end
end
