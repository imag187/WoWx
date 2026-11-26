-- Minimal Lua 5.1 smoke test; not a substitute for client visual QA.
local methods={}
function methods:CreateFontString() return CreateFrame("FontString", nil, self) end
function methods:CreateTexture() return CreateFrame("Texture", nil, self) end
function methods:SetScript(k,v) self.scripts[k]=v end
function methods:SetText(v) self.value=v end
function methods:GetText() return self.value or "" end
function methods:GetParent() return self.parent end
function methods:Show() self.shown=true end
function methods:Hide() self.shown=false end
function methods:IsShown() return self.shown end
function methods:HasFocus() return false end
function methods:SetChecked(v) self.checked=v end
function methods:GetChecked() return self.checked end
function methods:GetFont() return "font",12 end
function methods:GetWidth() return 1024 end
function methods:GetHeight() return 768 end
local meta={__index=function(_,k) if k=="text" or k=="classDropdown" then return nil end return methods[k] or function() end end}
function CreateFrame(kind,name,parent,template) local f=setmetatable({scripts={},parent=parent,shown=true},meta); if name then _G[name]=f end; return f end
UIParent=CreateFrame("Frame"); ChatFontNormal={}
local menuItems={}
function UIDropDownMenu_Initialize(frame,callback) frame.initialize=callback end
function UIDropDownMenu_CreateInfo() return {} end
function UIDropDownMenu_AddButton(info) menuItems[#menuItems+1]=info end
function UIDropDownMenu_SetWidth() end
function UIDropDownMenu_SetText(frame,text) frame.label=text end
function UnitClass() return "Templar", "TEMPLAR" end
function UnitAura() return nil end
function GetRealmName() return "Test" end
function GetNumTalentTabs() return 0 end
GamePadX={brand="WoWX",db={ui={visualBar={}}}}
function GamePadX:Print() end
function GamePadX:GetResolvedClassToken() return "TEMPLAR" end
function GamePadX:GetGameTypeDescriptor() return {} end
function GamePadX:DeepCopy(t) local copy={} for k,v in pairs(t) do copy[k]=v end return copy end
WoWXSystems={}
dofile("Systems/Core/ClassResources.lua")
local db=WoWXSystems.GameTypeDB
for _,name in ipairs({"GetClassProfiles","GetActiveClassProfileId","SetActiveClassProfileId","GetActiveClassProfile","SetClassProfileDisplayName","EnsureClassProfile","AddClassProfileReactiveSpell","UpdateClassProfileReactiveSpell","RemoveClassProfileReactiveSpell","AddClassProfileResource","RemoveClassProfileResource","UpdateClassProfileResource"}) do
 GamePadX[name]=function(_,...) return db[name](db,...) end
end
dofile("Systems/UI/SettingsUI.lua")
local ui=GamePadX.SettingsUI
ui:CreateFrame()
local scroll = ui.frame.classesScroll
local scrollOffset = 0
function scroll:GetVerticalScroll() return scrollOffset end
function scroll:GetVerticalScrollRange() return 675 end
function scroll:SetVerticalScroll(value) scrollOffset = value end
scroll.scripts.OnMouseWheel(scroll, -1)
assert(scrollOffset == 48)
scroll.scripts.OnMouseWheel(scroll, -100)
assert(scrollOffset == 675)
scroll.scripts.OnMouseWheel(scroll, 100)
assert(scrollOffset == 0)
print("Class resource mouse wheel scrolling and bounds: PASS")
local auraStack = 0
function GetTime() return 100 end
function UnitAura(_, index, filter)
 if index == 1 and filter == "HELPFUL" and auraStack > 0 then
  return "Oath Chain", nil, nil, auraStack, nil, 15, nil, nil, nil, nil, 704576
 end
end
ui:ToggleAuraRecording()
auraStack = 2
ui.auraRecorder.scripts.OnEvent(ui.auraRecorder, "UNIT_AURA", "player")
ui.auraRecorder.scripts.OnEvent(ui.auraRecorder, "UNIT_AURA", "player")
assert(#ui.auraHistory == 2 and ui.auraHistory[2]:find("ID 704576",1,true) and ui.auraHistory[2]:find("stacks 2",1,true))
ui:ToggleAuraRecording()
function UnitAura() return nil end
print("Aura recording captures changes and suppresses duplicates: PASS")
ui.frame.setTab("classes")
assert(db:GetActiveClassProfileId()=="TEMPLAR")
ui.frame.resourceButtons.addCustom.scripts.OnClick()
local profile=db:GetClassProfile("TEMPLAR")
assert(#profile.resources==1)
local inspector=ui.frame.resourceInspector
inspector.nameBox:SetText("Oath")
inspector.auraBox:SetText("123")
inspector.secondaryAuraBox:SetText("456")
inspector.modifierAuraBox:SetText("804904")
inspector.modifierPercentBox:SetText("10")
inspector.countdownCheck:SetChecked(1)
inspector.colorButton.scripts.OnClick(inspector.colorButton)
inspector.maxBox:SetText("5")
ui:SaveSelectedResourceEdit()
assert(profile.resources[1].label=="Oath" and profile.resources[1].auraID==123 and profile.resources[1].secondaryAuraID==456)
assert(profile.resources[1].modifierAuraID==804904 and profile.resources[1].modifierPerStack==10 and profile.resources[1].showCountdown)
assert(profile.resources[1].color and profile.resources[1].color.r==.95)
inspector.auraBox:SetText("not-a-number")
ui:SaveSelectedResourceEdit()
assert(profile.resources[1].auraID==123)
inspector.auraBox:SetText("123")
inspector.nameBox:SetText("Unsaved name")
ui:RefreshClassesPanel()
assert(inspector.nameBox:GetText()=="Unsaved name")
profile.resources[1].unit="target"; profile.resources[1].minValue=0
profile.resources[1].enabled=false; profile.resources[1].startsAtZero=true
profile.resources[1].spellID=321; profile.resources[1].fragmentCount=3
profile.resources[1].notes="Observed on server"
profile.resources[1].showCountdown=true; profile.resources[1].modifierAuraID=804904; profile.resources[1].modifierPerStack=10
local exported=db:ExportSpellDBText()
local ok, info=db:ImportSpellDBText(exported,"replace")
assert(ok and info.importedProfiles==1)
profile=db:GetClassProfile("TEMPLAR")
assert(profile.resources[1].engineResource==nil and profile.resources[1].auraID==123)
assert(profile.resources[1].unit=="target" and profile.resources[1].minValue==0)
assert(profile.resources[1].enabled==false and profile.resources[1].startsAtZero==true)
assert(profile.resources[1].spellID==321 and profile.resources[1].fragmentCount==3)
assert(profile.resources[1].notes=="Observed on server")
assert(profile.resources[1].showCountdown==true and profile.resources[1].modifierAuraID==804904 and profile.resources[1].modifierPerStack==10)
ui:RemoveLastResourceFromSelected()
assert(#profile.resources==0)
print("Config creation, class profile and resource editing: PASS")

local setup={actionKeyBaseSlot=2, jumpKey="1", actionKeys={"2","3"}, modifiers={"SHIFT","ALT","CTRL"}}
local profile={setup=setup}
function GamePadX:GetProfile() return profile end
function GamePadX:GetOrCreateSetup() return setup end
function GamePadX:IsControllerEnabled() return false end
function GamePadX:GetActionKeyBaseSlot(data) return data.actionKeyBaseSlot end
function GamePadX:GetSetupActionKey(data, slot) return data.actionKeys[slot-data.actionKeyBaseSlot+1] end
function GamePadX:SetSetupActionKey(data,slot,value) data.actionKeys[slot-data.actionKeyBaseSlot+1]=value end
function GamePadX:ApplySetupFromProfile() return true end
local keyboardEngine={keyboardActionKeys={}}
local defaults={"1","2","3","4","5","6","7","8","9","0","-","="}
function GamePadX:GetBindingEngineConfig() return keyboardEngine end
function GamePadX:GetKeyboardActionKey(slot) return keyboardEngine.keyboardActionKeys[slot] or defaults[slot] end
function ui:ScheduleBindingRefresh() end
assert(ui:GetMappingValue("action1")=="1")
assert(ui:SetMappingValue("action1","Q") and ui:GetMappingValue("action1")=="Q")
assert(not ui:SetMappingValue("action1","2") and ui:GetMappingValue("action1")=="Q")
assert(ui:SetMappingValue("action2","E") and ui:GetMappingValue("action2")=="E" and setup.actionKeyBaseSlot==2)
print("Keyboard slot 1 and duplicate mapping checks: PASS")

function GamePadX:IsControllerEnabled() return true end
setup.actionKeyBaseSlot=1
setup.actionButtonCount=8
setup.actionKeys={"Q","E","R"}
assert(ui:GetMappingValue("action1")=="Q")
assert(ui:SetMappingValue("action1","T") and setup.actionKeys[1]=="T" and setup.actionButtonCount==8)
assert(not ui:SetMappingValue("action1","E") and setup.actionKeys[1]=="T")
print("Keyboard-mapped controller key checks: PASS")

-- A shared library must not change another character's selection.
GamePadX.db={ui={}}
assert(db:GetClassProfiles().TEMPLAR)
assert(db:GetActiveClassProfileId()==nil)
assert(db:EnsureClassProfile("REAPER","Reaper","REAPER"))
assert(db:SetActiveClassProfileId("REAPER"))
local otherCharacter=GamePadX.db
GamePadX.db={ui={}}
assert(db:GetClassProfiles().TEMPLAR and db:GetClassProfiles().REAPER)
assert(db:GetActiveClassProfileId()==nil)
assert(db:SetActiveClassProfileId("TEMPLAR"))
GamePadX.db=otherCharacter
assert(db:GetActiveClassProfileId()=="REAPER")
-- Browsing an existing class must not apply it to the current character.
ui:SelectClassProfile("TEMPLAR")
assert(db:GetActiveClassProfileId()=="REAPER")
-- Merge adds new definitions without discarding existing resources for a class.
assert(db:AddClassProfileResource("TEMPLAR",{id="kept",label="Keep me",auraID=1}))
local incoming="WOWX_SPELLDB_V1\nprofile\tTEMPLAR\tTEMPLAR\tTemplar\t\t0\nresource\tTEMPLAR\tnew\tNew\tpips\taura\t\t123\t\tHELPFUL\t5\t1"
assert(db:ImportSpellDBText(incoming,"merge"))
local rows=db:GetClassProfile("TEMPLAR").resources
assert(#rows==2 and rows[1].id=="kept" and rows[2].id=="new")
assert(db:GetActiveClassProfileId()=="REAPER")
print("Shared class library, independent character selection and merge: PASS")

GamePadX.appliedBindings={["-"]={mode="binding",command="CLICK WoWXActionButton11"},["SHIFT--"]={mode="binding",command="CLICK WoWXBindButton_MULTIACTIONBAR2BUTTON11"}}
function GetBindingAction(key) if key=="-" then return "CLICK WoWXActionButton11:LeftButton" end return "" end
local actual=ui:GetCurrentActionKeys(11)
assert(#actual==1 and actual[1]=="-")
print("Actual binding lookup, including minus key: PASS")

function GamePadX:IsControllerEnabled() return false end
keyboardEngine.keyboardActionKeys[12] = "F11"
GamePadX.appliedBindings={F11={mode="override",command="CLICK WoWXActionButton12:LeftButton"}}
function GetBindingKey(command) if command == "ACTIONBUTTON12" then return "=" end end
local preferred=ui:GetCurrentActionKeys(12)
assert(#preferred==2 and preferred[1]=="F11" and preferred[2]=="=")
keyboardEngine.keyboardActionKeys[12] = nil
GetBindingKey=nil
print("Configured action key precedes native secondary binding: PASS")

GamePadX.appliedBindings={["Q"]={mode="binding",command="CLICK WoWXBindButton_MULTIACTIONBAR2BUTTON1"}}
function GetBindingAction(key) if key=="Q" then return "CLICK WoWXBindButton_MULTIACTIONBAR2BUTTON1:LeftButton" end return "" end
local sticky=ui:GetCurrentActionKeys(1)
assert(#sticky==1 and sticky[1]=="Q")
function GamePadX:GetEffectiveModifierKeys(data)
 local m=data and data.modifiers or {"SHIFT","ALT","CTRL"}
 return {m[1],m[2],m[3]}
end
assert(ui:GetMappingValue("mod1")=="SHIFT" and ui:GetMappingValue("mod2")=="ALT")
assert(ui:SetMappingValue("mod1","ALT"))
assert(setup.modifiers[1]=="ALT" and setup.modifiers[2]=="SHIFT")
print("Sticky-page lookup, default modifier display and modifier swap: PASS")

ui.hasOpenedClasses=false
ui.selectedClassProfileId="REAPER"
db:SetActiveClassProfileId("REAPER")
ui.frame.setTab("classes")
assert(ui.selectedClassProfileId=="TEMPLAR" and db:GetActiveClassProfileId()=="REAPER")
print("Detected class appears without replacing character's applied choice: PASS")

function UnitName() return "Chaintail" end
local old={id="TEMPLAR",classToken="TEMPLAR",displayName="My Old Templar",resources={{id="old_oath",auraID=999}},reactiveSpells={}}
GamePadX.db={ui={gameTypeDB={classProfiles={TEMPLAR=old},activeProfileId="TEMPLAR"}}}
local library=db:GetClassProfiles()
local moved=db:GetActiveClassProfileId()
assert(moved~="TEMPLAR" and library.TEMPLAR and library[moved])
assert(library[moved].resources[1].auraID==999 and library[moved].classToken=="TEMPLAR")
assert(library.TEMPLAR~=library[moved])
print("Conflicting legacy character profiles survive library migration: PASS")

GamePadX.VisualBar={}
function GamePadX.VisualBar:GetLayoutProfileNames() return {"default","Couch"} end
function GamePadX.VisualBar:GetLayoutProfileName() return "default" end
function GamePadX.VisualBar:GetLayoutProfiles() return {default={inputMode="keyboard"},Couch={inputMode="controller"}} end
menuItems={}
ui.frame.layoutDropdown.initialize()
assert(#menuItems==2 and menuItems[2].text=="Couch")
menuItems[2].func()
assert(ui.frame.profileNameBox:GetText()=="Couch")
print("Saved layout selector lists and chooses profiles: PASS")
