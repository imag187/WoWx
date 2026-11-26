local methods={}
function methods:CreateFontString() return CreateFrame("FontString",nil,self) end
function methods:CreateTexture() return CreateFrame("Texture",nil,self) end
function methods:SetScript(k,v) self.scripts[k]=v end
function methods:SetValue(v) self.value=v end
function methods:SetBackdropBorderColor(r,g,b,a) self.border={r,g,b,a} end
function methods:GetFrameLevel() return 1 end
function methods:SetText(v) self.text=v end
function methods:Show() self.shown=true end
function methods:Hide() self.shown=false end
function methods:IsShown() return self.shown end
function methods:GetPoint() return "TOPLEFT", UIParent, "TOPLEFT", 100, -120 end
function methods:GetNumPoints() return 1 end
function methods:SetPoint(...) self.lastPoint={...} end
function methods:ClearAllPoints() self.lastPoint=nil end
function methods:StartMoving() self.started=true end
function methods:StopMovingOrSizing() self.stopped=true end
local meta={__index=function(_,key) if key=="timerElapsed" then return nil end return methods[key] or function() end end}
function CreateFrame(kind,name,parent) local frame=setmetatable({scripts={},parent=parent,shown=true},meta); if name then _G[name]=frame end; return frame end
UIParent=CreateFrame("Frame"); PlayerFrame=CreateFrame("Frame")
GamePadX={db={enabled=true,ui={}},VisualBar={IsLocked=function() return true end}}
function GamePadX:Print() end
function UnitName() return "Chaintail" end
function UnitHealth() return 400 end
function UnitHealthMax() return 500 end
function UnitMana() return 75 end
function UnitManaMax() return 100 end
function UnitPowerType() return 0 end
function GetSpellInfo(id) return "Spell "..tostring(id) end
local stacks={[500363]=1,[805077]=2}
function UnitAura(_,index,filter)
 local ids={500363,805077}; local id=ids[index]
 if not id or filter~="HELPFUL" or not stacks[id] then return nil end
 return "Spell "..id,nil,nil,stacks[id],nil,nil,nil,nil,nil,nil,id
end
local resource={id="souls",label="Souls",displayType="fragments",maxValue=3,auraID=500363,fragmentSpellID=805077,fragmentDivideBy=3,filter="HELPFUL",useCount=true}
function GamePadX:GetActiveClassProfile() return {resources={resource}} end
function GamePadX:GetActiveClassProfileId() return "REAPER" end
dofile("Systems/UnitFrames/WoWXUnitFrames.lua")
local module=GamePadX.UnitFrames
local value,max=module:GetResourceValue(resource)
assert(math.abs(value-5/3)<.0001 and max==3)
assert(module:SetEnabled(true))
assert(not PlayerFrame:IsShown() and module.frame:IsShown())
assert(module.frame.health.value==400 and module.frame.power.value==75)
GamePadX.VisualBar.IsEditChromeActive=function() return false end
module:UpdateChrome()
assert(module.frame.border[1]==0.22 and module.frame.portraitBorder.border[3]==0.98)
GamePadX.VisualBar.IsEditChromeActive=function() return true end
module:UpdateChrome()
assert(module.frame.border[1]==0.96 and module.frame.portraitBorder.border[2]==0.8)
GamePadX.VisualBar.IsLocked=function() return false end
module.frame.scripts.OnDragStart(module.frame)
module.frame.scripts.OnDragStop(module.frame)
assert(module.frame.started and module.frame.stopped and module:GetConfig().position.x==100)
CoAResourceSegmentBar=CreateFrame("Frame", "CoAResourceSegmentBar", UIParent)
CoAResourceSegmentBar.GetPoint=function(self) local p=rawget(self,"lastPoint"); if p then return unpack(p) end return "TOPLEFT",UIParent,"TOPLEFT",100,-120 end
CoAResourceSegmentBar.HookScript=function(self,event,fn) self.scripts[event]=fn end
function hooksecurefunc(object, method, hook)
 local original=object[method]
 object[method]=function(self, ...) original(self, ...); hook(self, ...) end
end
module:UpdateNativeOathChain(true)
assert(CoAResourceSegmentBar.lastPoint[1]=="TOP" and CoAResourceSegmentBar.lastPoint[2]==module.frame)
CoAResourceSegmentBar:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
assert(CoAResourceSegmentBar.lastPoint[1]=="TOP" and CoAResourceSegmentBar.lastPoint[2]==module.frame)
module:UpdateNativeOathChain(false)
assert(CoAResourceSegmentBar.lastPoint[1]=="TOPLEFT" and CoAResourceSegmentBar.lastPoint[4]==100)
module:SetNativeOathSuppressed(true)
assert(not CoAResourceSegmentBar:IsShown())
CoAResourceSegmentBar:Show(); CoAResourceSegmentBar.scripts.OnShow(CoAResourceSegmentBar)
assert(not CoAResourceSegmentBar:IsShown())
module:SetNativeOathSuppressed(false)
assert(CoAResourceSegmentBar:IsShown())
CoAResourceSegmentBar=nil
hooksecurefunc=nil
local combat=true
function InCombatLockdown() return combat end
assert(not module:SetEnabled(false) and module:IsEnabled())
module:SetPosition({point="CENTER",relativePoint="CENTER",x=80,y=40})
assert(module.pendingPosition and module.frame.lastPoint[1]~="CENTER")
combat=false
module:RefreshVisibility()
assert(not module.pendingPosition and module.frame.lastPoint[1]=="CENTER" and module.frame.lastPoint[4]==80)
GamePadX.db.enabled=false; module:RefreshVisibility()
assert(PlayerFrame:IsShown() and not module.frame:IsShown())
GamePadX.db.enabled=true; module:RefreshVisibility()
assert(not PlayerFrame:IsShown() and module.frame:IsShown())
assert(module.frame.resourceRows[1].pips[1].value==1)
assert(math.abs(module.frame.resourceRows[1].pips[2].value-2/3)<.0001)
assert(module:SetEnabled(false) and PlayerFrame:IsShown() and not module.frame:IsShown())
print("Player frame lifecycle, health, power and fragment rendering: PASS")

-- Templar Oath Chain uses an aura timer and a second aura's percent stacks.
local now=100
function GetTime() return now end
function UnitAura(_, index, filter)
 local ids={704576,804904}; local id=ids[index]
 if not id or filter~="HELPFUL" then return nil end
 local count=(id==804904) and 2 or 4
 return "Spell "..id,nil,nil,count,nil,10,105,nil,nil,nil,id
end
local oath={id="templar_oath_chain",label="Oath Chain",displayType="pips",maxValue=1,auraID=704576,filter="HELPFUL",showCountdown=true,modifierAuraID=804904,modifierPerStack=10}
function GamePadX:GetActiveClassProfile() return {resources={oath}} end
assert(module:SetEnabled(true))
assert(module.frame.resourceRows[1].pips[1].value==1)
assert(module.frame.resourceRows[1].detail.text=="4 Oaths  5s")
now=102; module.frame.scripts.OnUpdate(module.frame,0.25)
assert(module.frame.resourceRows[1].detail.text=="4 Oaths  3s")
print("Templar Oath Chain total and timer: PASS")

oath.showCountdown=false; module:Update()
assert(module.frame.resourceRows[1].detail.text=="4 Oaths" and not module.frame.hasTimedResource)
oath.id="other_resource"
oath.showCountdown=true; oath.maxValue=3; module:Update()
assert(module.frame.resourceRows[1].detail.text=="" and module.frame.resourceRows[1].label.text:find("3s",1,true))
print("Bonus display without timer and multi-pip timer visibility: PASS")

function UnitAura(_, index, filter)
 if filter ~= "HELPFUL" then return nil end
 if index == 1 then return "Oath Chain",nil,"chain",4,nil,15,110,nil,nil,nil,704576 end
 if index == 2 then return "Oath: Condemn",nil,"condemn",2,nil,0,0,nil,nil,nil,804922 end
 if index == 3 then return "Oath: Righteous Lunge",nil,"lunge",2,nil,0,0,nil,nil,nil,804904 end
end
oath.id="templar_oath_chain"; oath.maxValue=1
function GamePadX:GetActiveClassProfile() return {classToken="TEMPLAR",resources={oath}} end
module:Update()
assert(module.frame.oathIcons[1]:IsShown() and module.frame.oathIcons[1].count.text=="2")
assert(module.frame.oathIcons[2]:IsShown() and not module.frame.oathIcons[3]:IsShown())
assert(module.frame.resourceRows[1].detail.text=="4 Oaths  8s")
print("WoWX Oath icons show individual stacks and combined count: PASS")
