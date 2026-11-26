-- Exercise the real ApplyBindings implementation in a mocked 3.3.5 binding environment.
local f=assert(io.open("Systems/Base/GamePadX.lua","rb")); local source=f:read("*a"); f:close()
local begin=assert(source:find("local keyboardActionDefaults =",1,true))
local finish=assert(source:find("function GPX:ClearBindings(silent)",begin,true))
local chunk=source:sub(begin,finish-1)
local prefix="local GPX=GamePadX\nlocal blizzardPageCommands={}\nlocal blizzardCombatUiCommands={}\nlocal blizzardDirectKeysToClear={}\nlocal blizzardBagCommandsToClear={}\n"
local calls={}
function InCombatLockdown() return false end
function ClearOverrideBindings() end
function GetBindingKey() return nil end
function GetBindingAction(key) return calls[key] or "" end
function SetBinding(key,command) calls[key]=command; return true end
function SetBindingClick(key,name,button) calls[key]="CLICK "..name..":"..button; return true end
for i=1,12 do _G["WoWXActionButton"..i]={} end
local engine={transport="click",claimModifiers=true,claimCombo=true,useSetupKeys=false,keyboardActionKeys={[1]="Q"}}
GamePadX={brand="WoWX",db={enabled=true,ui={visualBar={modifierPages=true},bindingEngine=engine}},appliedBindings={},previousBindings={}}
function GamePadX:GetBindingEngineConfig() return engine end
function GamePadX:IsControllerEnabled() return false end
function GamePadX:GetProfile() return {name="test"} end
function GamePadX:HasCalibratedSetup() return false end
function GamePadX:IsSpecialActionStateActive() return false end
function GamePadX:GetOverrideOwner() return {} end
function GamePadX:GetEffectiveModifierKeys() return {"SHIFT","ALT","CTRL"} end
function GamePadX:BeginOutputRenderBatch() end
function GamePadX:EndOutputRenderBatch() end
function GamePadX:Print() end
function GamePadX:ClearBindings() self.appliedBindings={} end
function GamePadX:BuildModifiedKey(mods,key) return table.concat(mods,"-").."-"..key end
GamePadX.ClickTransport={}
function GamePadX.ClickTransport:CommandForCell(state,index)
 local prefixes={[""]="ACTIONBUTTON",SHIFT="MULTIACTIONBAR2BUTTON",ALT="MULTIACTIONBAR1BUTTON",CTRL="MULTIACTIONBAR4BUTTON",["SHIFT-ALT"]="MULTIACTIONBAR3BUTTON"}
 return prefixes[state]..index
end
function GamePadX.ClickTransport:EnsureProxyButton(command) _G["WoWXBindButton_"..command]={} end
function GamePadX.ClickTransport:ProxyButtonName(command) return "WoWXBindButton_"..command end
assert(loadstring(prefix..chunk))()
GamePadX:ApplyBindings(true)
assert(calls.Q=="CLICK WoWXActionButton1:LeftButton")
assert(calls["SHIFT-Q"]=="CLICK WoWXBindButton_MULTIACTIONBAR2BUTTON1:LeftButton")
assert(calls["ALT-Q"]=="CLICK WoWXBindButton_MULTIACTIONBAR1BUTTON1:LeftButton")
assert(calls["CTRL-Q"]=="CLICK WoWXBindButton_MULTIACTIONBAR4BUTTON1:LeftButton")
assert(calls["SHIFT-ALT-Q"]=="CLICK WoWXBindButton_MULTIACTIONBAR3BUTTON1:LeftButton")
assert(calls["2"]=="CLICK WoWXActionButton2:LeftButton")
assert(calls["1"]==nil)
print("Real binding engine: custom key, base and modifier proxies: PASS")

calls={}; GamePadX.appliedBindings={}; GamePadX.previousBindings={}
function GamePadX:IsControllerEnabled() return true end
function GamePadX:EnsureControllerVisibleButtonCount() end
GamePadX:ApplyBindings(true)
assert(calls["1"]=="CLICK WoWXActionButton1:LeftButton" and calls.Q==nil)
assert(calls["SHIFT-1"]=="CLICK WoWXBindButton_MULTIACTIONBAR2BUTTON1:LeftButton")
print("Controller keyboard fallback remains unchanged: PASS")
