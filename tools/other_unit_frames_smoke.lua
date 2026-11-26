local methods={}
function methods:CreateFontString() return CreateFrame("FontString",nil,self) end
function methods:CreateTexture() return CreateFrame("Texture",nil,self) end
function methods:SetScript(k,v) self.scripts[k]=v end
function methods:RegisterEvent(e) self.events[e]=true end
function methods:SetAttribute(k,v) self.attrs[k]=v end
function methods:SetValue(v) self.value=v end
function methods:GetFrameLevel() return 1 end
function methods:SetUnit(v) self.unit=v end
function methods:SetText(v) self.text=v end
function methods:SetAlpha(v) self.alpha=v end
function methods:GetAlpha() return self.alpha end
function methods:EnableMouse(v) self.mouse=v end
function methods:IsMouseEnabled() return self.mouse end
function methods:Show() self.shown=true end
function methods:Hide() self.shown=false end
function methods:GetPoint() return "TOPLEFT",UIParent,"TOPLEFT",7,-9 end
function methods:SetPoint(...) self.point={...} end
function methods:StartMoving() self.started=true end
function methods:StopMovingOrSizing() self.stopped=true end
local frames={}
local meta={__index=function(_,k) if k=='portrait' then return nil end return methods[k] or function() end end}
function CreateFrame(kind,name,parent) local f=setmetatable({scripts={},events={},attrs={},alpha=1,mouse=true},meta); frames[#frames+1]=f; if name then _G[name]=f end; return f end
UIParent=CreateFrame('Frame'); TargetFrame=CreateFrame('Frame'); TargetFrameToT=CreateFrame('Frame'); FocusFrame=CreateFrame('Frame')
local c={}; GamePadX={db={enabled=true},VisualBar={IsLocked=function() return false end},UnitFrames={GetConfig=function() return c end}}
function GamePadX.UnitFrames:IsEnabled() return true end
function GamePadX.UnitFrames:ApplyPortraitCamera(model) model.camera=0 end
function GamePadX.UnitFrames:SetPortraitUnit(model,unit) model:SetUnit(unit); self:ApplyPortraitCamera(model) end
function GamePadX:Print(v) end
local locked=false
function InCombatLockdown() return locked end
function UnitExists(unit) return unit=='target' or unit=='targettarget' end
function UnitName(unit) return unit end
function UnitLevel(unit) return unit=='target' and 12 or -1 end
function UnitHealth() return 43 end
function UnitHealthMax() return 100 end
function UnitMana() return 20 end
function UnitManaMax() return 80 end
function UnitPowerType() return 0 end
function UnitAura(unit,index,filter)
 if unit=='target' and index==1 and filter=='HARMFUL' then return 'Test debuff',nil,'debuff-icon',2 end
end
function UnitCastingInfo(unit)
 if unit=='target' then return 'Test cast',nil,nil,nil,1000,3000 end
end
function GetTime() return 2 end
function SetPortraitTexture(tex,unit) tex.unit=unit end
function RegisterUnitWatch(f) f.watch=true end
function UnregisterUnitWatch(f) f.watch=false end
dofile('Systems/UnitFrames/OtherUnitFrames.lua')
local u=GamePadX.UnitFrames
assert(u:IsOtherFrameEnabled('target') and u:IsOtherFrameEnabled('focus') and not u:IsOtherFrameEnabled('targettarget'))
assert(u:SetOtherFrameEnabled('target',true))
assert(WoWXUnit_target.attrs.unit=='target' and WoWXUnit_target.attrs.type1=='target' and WoWXUnit_target.watch)
assert(TargetFrame.alpha==0 and TargetFrame.mouse==false and WoWXUnit_target.nameText.text=='12  target')
assert(WoWXUnit_target.health.value==43 and WoWXUnit_target.portrait.unit=='target')
assert(WoWXUnit_target.auras[1].icon and WoWXUnit_target.auras[1].count.text=='2')
assert(WoWXUnit_target.cast.shown and WoWXUnit_target.cast.value==2000 and WoWXUnit_target.castText.text=='Test cast')
assert(u:SetOtherFrameEnabled('targettarget',true))
assert(WoWXUnit_targettarget.nameText.text=='??  targettarget')
assert(rawget(WoWXUnit_targettarget,'portrait')==nil and WoWXUnit_target.portrait.camera==0)
locked=true; assert(not u:SetOtherFrameEnabled('target',false) and TargetFrame.alpha==0)
locked=false; assert(u:SetOtherFrameEnabled('target',false))
assert(TargetFrame.alpha==1 and TargetFrame.mouse==true and not WoWXUnit_target.watch)
WoWXUnit_targettarget.scripts.OnDragStart(WoWXUnit_targettarget)
WoWXUnit_targettarget.scripts.OnDragStop(WoWXUnit_targettarget)
assert(c.otherFrames.targettarget.position.x==7)
print('Secure target frames, levels, native restore, combat guard and moving: PASS')
