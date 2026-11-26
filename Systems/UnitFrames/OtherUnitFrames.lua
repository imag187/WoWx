-- Secure target and focus frames for the CoA 3.3.5 client.
if not GamePadX or not GamePadX.UnitFrames then return end
local GPX, Units = GamePadX, GamePadX.UnitFrames
local frames, nativeState = {}, {}
local definitions = {
    target = {label="Target", unit="target", native="TargetFrame", x=-320, y=-220},
    targettarget = {label="Target of Target", unit="targettarget", native="TargetFrameToT", x=-320, y=-305, compact=true},
    focus = {label="Focus", unit="focus", native="FocusFrame", x=-320, y=-380},
}
local order = {"target", "targettarget", "focus"}
local function combat() return InCombatLockdown and InCombatLockdown() end
local function config() local c=Units:GetConfig(); c.otherFrames=c.otherFrames or {}; return c.otherFrames end
local function settings(key)
    local all=config(); all[key]=all[key] or {}; return all[key]
end
function Units:IsOtherFrameEnabled(key)
    if not definitions[key] then return false end
    local enabled=settings(key).enabled
    if enabled==nil then return key~="targettarget" and self:IsEnabled() end
    return enabled==true
end
local function nativeVisible(key, hide)
    local native = _G[definitions[key].native]
    if not native then return end
    if hide then
        if not nativeState[key] then
            nativeState[key] = {alpha=native:GetAlpha(), mouse=native:IsMouseEnabled()}
        end
        native:SetAlpha(0); native:EnableMouse(false)
    elseif nativeState[key] then
        native:SetAlpha(nativeState[key].alpha or 1)
        native:EnableMouse(nativeState[key].mouse and true or false)
        nativeState[key]=nil
    end
end
local function create(key)
    if frames[key] then return frames[key] end
    local def=definitions[key]
    local f=CreateFrame("Button", "WoWXUnit_"..key, UIParent, "SecureUnitButtonTemplate")
    f:SetWidth(def.compact and 180 or 240); f:SetHeight(def.compact and 42 or 58)
    f:SetFrameStrata("MEDIUM"); f:SetClampedToScreen(true); f:EnableMouse(true); f:SetMovable(true)
    f:RegisterForDrag("LeftButton"); f:RegisterForClicks("AnyUp")
    f:SetAttribute("unit",def.unit); f:SetAttribute("type1","target")
    f:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
    f:SetBackdropColor(.04,.06,.1,.38); f:SetBackdropBorderColor(.22,.66,.98,.9)
    local portrait
    if not def.compact then
        local portraitBackground=f:CreateTexture(nil,"BACKGROUND")
        portraitBackground:SetPoint("TOPLEFT",f,"TOPLEFT",5,-5); portraitBackground:SetWidth(48); portraitBackground:SetHeight(48)
        portraitBackground:SetTexture("Interface\\Tooltips\\UI-Tooltip-Background"); portraitBackground:SetVertexColor(.06,.09,.13,.9)
        portrait=CreateFrame("PlayerModel",nil,f); portrait:SetAllPoints(portraitBackground); portrait:EnableMouse(false)
        pcall(portrait.SetScript,portrait,"OnModelLoaded",function(model) Units:ApplyPortraitCamera(model) end)
        local portraitBorder=CreateFrame("Frame",nil,f); portraitBorder:SetAllPoints(portraitBackground); portraitBorder:EnableMouse(false)
        portraitBorder:SetFrameLevel(portrait:GetFrameLevel()+1)
        portraitBorder:SetBackdrop({edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=8})
        portraitBorder:SetBackdropBorderColor(.22,.66,.98,.9)
        f.portraitBorder=portraitBorder
    end
    local left=def.compact and 6 or 60; local width=def.compact and 168 or 174
    local name=f:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    name:SetPoint("TOPLEFT",f,"TOPLEFT",left,-5); name:SetWidth(width); name:SetJustifyH("LEFT")
    local health=CreateFrame("StatusBar",nil,f); health:SetPoint("TOPLEFT",f,"TOPLEFT",left,def.compact and -20 or -22); health:SetWidth(width); health:SetHeight(def.compact and 12 or 14)
    health:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar"); health:SetStatusBarColor(.18,.7,.25)
    local healthText=health:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); healthText:SetPoint("CENTER",health,"CENTER",0,0)
    local power=CreateFrame("StatusBar",nil,f); power:SetPoint("TOPLEFT",f,"TOPLEFT",left,-40); power:SetWidth(width); power:SetHeight(10)
    power:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar"); power:SetStatusBarColor(.18,.45,.92)
    if def.compact then power:Hide() end
    f.portrait,f.nameText,f.health,f.healthText,f.power=portrait,name,health,healthText,power
    if not def.compact then
        f.auras={}
        for index=1,8 do
            local aura=CreateFrame("Frame",nil,f)
            aura:SetWidth(18); aura:SetHeight(18)
            aura:SetPoint("TOPLEFT",f,"TOPRIGHT",5+((index-1)%4)*20,-5-math.floor((index-1)/4)*20)
            local icon=aura:CreateTexture(nil,"ARTWORK"); icon:SetAllPoints(aura)
            local count=aura:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); count:SetPoint("BOTTOMRIGHT",aura,"BOTTOMRIGHT",0,0)
            aura.icon,aura.count=icon,count; aura:Hide(); f.auras[index]=aura
        end
        local cast=CreateFrame("StatusBar",nil,f)
        cast:SetPoint("TOPLEFT",f,"BOTTOMLEFT",60,-2); cast:SetWidth(174); cast:SetHeight(10)
        cast:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar"); cast:SetStatusBarColor(.9,.68,.2)
        local castText=cast:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); castText:SetPoint("CENTER",cast,"CENTER",0,0)
        cast:Hide(); f.cast,f.castText=cast,castText
    end
    f:SetScript("OnDragStart",function(self)
        if not combat() and GPX.VisualBar and not GPX.VisualBar:IsLocked() then self:StartMoving(); self.moving=true end
    end)
    f:SetScript("OnDragStop",function(self)
        if not self.moving then return end
        self.moving=nil; self:StopMovingOrSizing()
        local point,_,relativePoint,x,y=self:GetPoint()
        settings(key).position={point=point,relativePoint=relativePoint,x=x,y=y}
    end)
    local p=settings(key).position
    if p then f:SetPoint(p.point or "TOPRIGHT",UIParent,p.relativePoint or "TOPRIGHT",p.x or def.x,p.y or def.y)
    else f:SetPoint("TOPRIGHT",UIParent,"TOPRIGHT",def.x,def.y) end
    f:Hide(); frames[key]=f
    if Units.UpdateChrome then Units:UpdateChrome() end
    return f
end
function Units:UpdateOtherFrameChrome(r,g,b,a)
    for _,f in pairs(frames) do
        f:SetBackdropBorderColor(r,g,b,a)
        if f.portraitBorder then f.portraitBorder:SetBackdropBorderColor(r,g,b,a) end
    end
end
function Units:UpdateOtherFrame(key)
    local f,def=frames[key],definitions[key]
    if not f or not UnitExists(def.unit) then return end
    local unit=def.unit
    local level=UnitLevel and UnitLevel(unit)
    local levelText=level and (level > 0 and tostring(level) or "??")
    f.nameText:SetText((levelText and (levelText .. "  ") or "") .. (UnitName(unit) or def.label))
    local maximum=math.max(1,UnitHealthMax(unit) or 1); local current=UnitHealth(unit) or 0
    f.health:SetMinMaxValues(0,maximum); f.health:SetValue(current)
    f.healthText:SetText(tostring(current).." / "..tostring(maximum))
    if not def.compact then
        local maxPower=math.max(1,UnitManaMax(unit) or 1)
        f.power:SetMinMaxValues(0,maxPower); f.power:SetValue(UnitMana(unit) or 0)
        local powerType=UnitPowerType and UnitPowerType(unit) or 0
        local colors={[0]={.18,.45,.92},[1]={.9,.18,.18},[2]={1,.5,.2},[3]={.95,.8,.15},[6]={.2,.8,.95}}
        local c=colors[powerType] or colors[0]; f.power:SetStatusBarColor(c[1],c[2],c[3])
        if UnitAura then
            for _,filter in ipairs({"HARMFUL","HELPFUL"}) do
                local offset=filter=="HARMFUL" and 0 or 4
                for index=1,4 do
                    local aura=f.auras[offset+index]
                    local auraName,_,icon,count=UnitAura(unit,index,filter)
                    if auraName then aura.icon:SetTexture(icon); aura.count:SetText((tonumber(count) or 0)>1 and tostring(count) or ""); aura:Show()
                    else aura:Hide() end
                end
            end
        end
        local name,rank,displayName,icon,startMS,endMS
        if UnitCastingInfo then name,rank,displayName,icon,startMS,endMS=UnitCastingInfo(unit) end
        local channel=false
        if not name and UnitChannelInfo then name,rank,displayName,icon,startMS,endMS=UnitChannelInfo(unit); channel=true end
        if name and startMS and endMS and endMS>startMS and GetTime then
            local now=GetTime()*1000
            f.cast:SetMinMaxValues(startMS,endMS)
            f.cast:SetValue(channel and math.max(startMS,endMS-(now-startMS)) or math.min(endMS,now))
            f.castText:SetText(name); f.cast:Show()
        else f.cast:Hide() end
    end
end
function Units:RefreshOtherFrames()
    if combat() then self.pendingOtherFrames=true; return end
    self.pendingOtherFrames=nil
    for _,key in ipairs(order) do
        local enabled=GPX.db and GPX.db.enabled and self:IsOtherFrameEnabled(key)
        local f=frames[key]
        if enabled then
            f=f or create(key)
            if RegisterUnitWatch then RegisterUnitWatch(f) end
            nativeVisible(key,true)
            if f.portrait and UnitExists(definitions[key].unit) then Units:SetPortraitUnit(f.portrait,definitions[key].unit) end
            self:UpdateOtherFrame(key)
        else
            if f then if UnregisterUnitWatch then UnregisterUnitWatch(f) end; f:Hide() end
            nativeVisible(key,false)
        end
    end
end
function Units:SetOtherFrameEnabled(key,enabled)
    if not definitions[key] then return false end
    if combat() then GPX:Print("Change unit frames after combat."); return false end
    settings(key).enabled=enabled and true or false
    self:RefreshOtherFrames(); return true
end
local events=CreateFrame("Frame")
for _,event in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_REGEN_ENABLED","PLAYER_TARGET_CHANGED","PLAYER_FOCUS_CHANGED","UNIT_TARGET","UNIT_LEVEL","UNIT_AURA","UNIT_HEALTH","UNIT_MAXHEALTH","UNIT_MANA","UNIT_MAXMANA","UNIT_RAGE","UNIT_ENERGY","UNIT_RUNIC_POWER","UNIT_DISPLAYPOWER","UNIT_PORTRAIT_UPDATE","UNIT_MODEL_CHANGED","UNIT_SPELLCAST_START","UNIT_SPELLCAST_STOP","UNIT_SPELLCAST_DELAYED","UNIT_SPELLCAST_CHANNEL_START","UNIT_SPELLCAST_CHANNEL_UPDATE","UNIT_SPELLCAST_CHANNEL_STOP","UNIT_SPELLCAST_INTERRUPTED","UNIT_SPELLCAST_FAILED"}) do pcall(events.RegisterEvent,events,event) end
events:SetScript("OnEvent",function(_,event,unit)
    if event=="PLAYER_LOGIN" or event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_REGEN_ENABLED" then Units:RefreshOtherFrames() end
    for _,key in ipairs(order) do
        local f=frames[key]; local token=definitions[key].unit
        if f and (not unit or unit==token or (key=="targettarget" and unit=="target")) then
            if f.portrait and UnitExists(token) and (event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_FOCUS_CHANGED" or event=="UNIT_TARGET" or event=="UNIT_PORTRAIT_UPDATE" or event=="UNIT_MODEL_CHANGED") then Units:SetPortraitUnit(f.portrait,token) end
            Units:UpdateOtherFrame(key)
        end
    end
end)
events:SetScript("OnUpdate",function(self,elapsed)
    self.elapsed=(self.elapsed or 0)+elapsed
    if self.elapsed < .15 then return end
    self.elapsed=0
    for _,key in ipairs({"target","focus"}) do
        local f=frames[key]
        if f and f.cast and f.cast:IsShown() then Units:UpdateOtherFrame(key) end
    end
end)
