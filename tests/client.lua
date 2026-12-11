-- Minimal Forever UI/API double. These checks run the shipped TOC and hooks;
-- acceptance inside the actual game remains separate.
local ns, frames, messages, timers = {}, {}, {}, {}
local events
local function make(kind, parent)
    local f = { kind=kind, parent=parent, shown=true, height=25, width=40,
        scale=1, script={}, hooks={}, text="", enabled=true }
    function f:SetScript(e, fn) self.script[e]=fn end
    function f:HookScript(e, fn) self.hooks[e]=fn end
    function f:fire(e,...)
        if self.script[e] then self.script[e](self,...) end
        if self.hooks[e] then self.hooks[e](self,...) end
    end
    function f:RegisterEvent() events=self end
    function f:SetSize(w,h) self.width,self.height=w,h end
    function f:SetPoint(...) self.anchor={...} end
    function f:ClearAllPoints() self.anchor=nil end
    function f:IsShown() return self.shown end
    function f:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
    function f:Show()
        local changed=not self.shown; self.shown=true
        if changed then self:fire("OnShow") end
    end
    function f:Hide()
        local changed=self.shown; self.shown=false
        if changed then self:fire("OnHide") end
    end
    function f:SetText(value)
        if self.text==value then return end
        self.text=value
        self:fire("OnTextChanged",false)
    end
    function f:GetText() return self.text end
    function f:SetEnabled(e) self.enabled=e end
    function f:GetFrameLevel() return 0 end
    function f:GetFontString() return make("FontString",self) end
    function f:CreateFontString() return make("FontString",self) end
    function f:SetMaxLetters(n) self.max=n end
    function f:GetMaxLetters() return self.max or 96 end
    function f:SetScale(s) self.scale=s end
    function f:GetEffectiveScale() return self.scale end
    function f:GetRight() return 480 end
    function f:GetTop() return 700 end
    function f:GetLeft() return 35 end
    function f:GetBottom() return 300 end
    function f:GetWidth() return self.width end
    function f:GetHeight() return self.height end
    for _, name in ipairs({"SetFrameStrata","SetFrameLevel","SetBackdrop","SetAutoFocus","EnableMouse",
        "SetJustifyH","SetWordWrap","SetFocus","ClearFocus"}) do f[name]=function() end end
    frames[#frames+1]=f
    return f
end
local function find(label)
    for _, f in ipairs(frames) do if f.text==label and f.kind=="Button" and f:IsVisible() then return f end end
end
local function click(label) assert(find(label),label):fire("OnClick") end
local function eq(a,b) assert(a==b,tostring(a).." ~= "..tostring(b)) end

CreateFrame=function(kind,_,parent) return make(kind,parent) end
UIParent=make("Root"); UIParent:SetSize(1600,900)
MailFrame=make("Mail",UIParent); MailFrame:Hide()
SendMailFrame=make("Send",MailFrame); SendMailFrame:Hide()
SendMailSubjectEditBox=make("EditBox",SendMailFrame)
SendMailNameEditBox=make("EditBox",SendMailFrame)
SendMailBodyEditBox=make("EditBox",SendMailFrame)
SendMailFrameLockSendMail=make("Lock",SendMailFrame); SendMailFrameLockSendMail:Hide()
ATTACHMENTS_MAX_SEND=3
NUM_BAG_SLOTS=4
DEFAULT_CHAT_FRAME={AddMessage=function(_,text) messages[#messages+1]=text end}
C_Timer={After=function(_, fn) timers[#timers+1]=fn end}
InCombatLockdown=function() return false end
UnitFullName=function() return "Bweep","Cat" end
UnitClass=function() return "Druid","DRUID" end
GetUnitName=function() return "Bweep Cat" end
IsInGuild=function() return true end
GetNumGuildMembers=function() return 2 end
GetGuildRosterInfo=function(i) return ({"Friend Elf","Friend Elf-Outside"})[i] end
C_GuildInfo={GuildRoster=function() end}
C_FriendList={GetNumFriends=function() return 1 end,
    GetFriendInfoByIndex=function() return {name="Friend Elf-Outside",connected=false} end}
SendMail=function() error("Mailstrom must never send") end
local bag, slots, cursor, blocked, ghost = {}, {}, nil, false, false
local picks, drops = 0,0
local afterPickup, afterDrop, commandPending
C_Mail={IsCommandPending=function() return commandPending == true end}
local function material(id,count)
    return {itemID=id, count=count, stackCount=count, hyperlink="|Hitem:"..id..":0|h[Raw Cloth]|h",
        itemName="Raw Cloth", isLocked=false, isBound=false, hasLoot=false}
end
C_Item={GetItemInfo=function(link)
    local id=type(link)=="string" and tonumber(link:match("item:(%d+)"))
    local gear={
        [900001]={2,4,3,2,"INVTYPE_CHEST","BOE Mail"},
        [900002]={3,2,7,2,"INVTYPE_WEAPON","BOE Sword"},
        [900003]={2,4,2,2,"INVTYPE_CHEST","BOE Leather"},
        [900004]={4,4,3,2,"INVTYPE_CHEST","Epic Mail"},
        [900005]={2,4,3,1,"INVTYPE_CHEST","BOP Mail"},
    }
    local d=id and gear[id]
    if d then
        return d[6],"",d[1],0,0,"","",1,d[5],1,0,d[2],d[3],d[4]
    end
    return "Raw Cloth","","",0,0,"","",20,"",1,0,7,5,0,0,nil,true
end}
C_Container={
    GetContainerNumSlots=function(b) return b==0 and 3 or 0 end,
    GetContainerItemInfo=function(b,s) return b==0 and bag[s] or nil end,
    PickupContainerItem=function(b,s)
        eq(b,0);picks=picks+1
        if cursor then
            eq(bag[s],nil); bag[s],cursor=cursor,nil
        else
            cursor=bag[s]
            if ghost then bag[s].isLocked=true else bag[s]=nil end
            if afterPickup then afterPickup(s) end
        end
    end,
}
GetCursorInfo=function()
    if cursor then return "item", cursor.itemID, cursor.hyperlink end
end
HasSendMailItem=function(s) return slots[s]~=nil end
GetSendMailItem=function(s)
    local a=slots[s]
    if a then return a.itemName,a.itemID,1,a.count,1 end
end
GetSendMailItemLink=function(s) return slots[s] and slots[s].hyperlink end
ClearCursor=function() error("Mailstrom must never clear the cursor") end
ClickSendMailItemButton=function(s,right)
    drops=drops+1
    eq(right,false);eq(slots[s],nil);assert(cursor)
    if blocked then return end
    slots[s],cursor=cursor,nil
    if afterDrop then afterDrop(s) end
    if SendMailSubjectEditBox:GetText()=="" then
        SendMailFrame.previousItem="Raw Cloth ("..slots[s].count..")"
        SendMailSubjectEditBox:SetText(SendMailFrame.previousItem)
    end
end

for line in io.lines("Mailstrom.toc") do
    if line:match("%.lua$") then assert(loadfile(line))("Mailstrom",ns) end
end
events:fire("OnEvent","ADDON_LOADED","Mailstrom")
events:fire("OnEvent","PLAYER_LOGIN")
MailFrame:Show()
eq(find("Cloth"),nil)
SendMailFrame:Show()
for _, label in ipairs({"Cloth","Herbs","Cooking","Ore","Bars","Leather","Enchanting","Gems","BOE Gear","Address book"}) do
    assert(find(label),"missing button "..label)
end
-- An absent pending API can degrade to a single move only if the native
-- lock is readable and clear; a present but indeterminate API is not absent.
local documentedMail, nativeLock=C_Mail,SendMailFrameLockSendMail
C_Mail=nil
bag[1],bag[2]=material(2589,1),material(2996,1)
click("Cloth")
eq(picks,1);eq(drops,1);eq(slots[2],nil);eq(bag[2].itemID,2996)
slots[1]=nil;bag[2]=nil
SendMailFrameLockSendMail=nil
bag[1]=material(2589,1)
click("Cloth")
eq(picks,1)
SendMailFrameLockSendMail=nativeLock
C_Mail={IsCommandPending=function() return nil end}
click("Cloth")
eq(picks,1)
C_Mail={IsCommandPending=function() error("unavailable") end}
click("Cloth")
eq(picks,1)
local secretPending={}
issecretvalue=function(v) return v==secretPending end
C_Mail={IsCommandPending=function() return secretPending end}
click("Cloth")
eq(picks,1)
issecretvalue=nil
C_Mail=documentedMail
local hasItem=HasSendMailItem
HasSendMailItem=function() return nil end
click("Cloth")
eq(picks,1)
HasSendMailItem=hasItem
SendMailSubjectEditBox:SetText("")

eq(find("Cloth").parent.parent,MailFrame)
eq(find("Cloth").parent.anchor[3],"TOPRIGHT")
bag[1]=material(2589,4)
slots[1]=material(2447,2)
click("Cloth")
eq(slots[1].itemID,2447);eq(slots[2].itemID,2589);eq(slots[2].count,4);eq(cursor,nil)
-- The test supplies the first attachment as herbs and the simulated Blizzard
-- title from cloth; only an actual title match is eligible for replacement.
eq(SendMailSubjectEditBox:GetText(),"Raw Cloth (4)")
slots[1],slots[2]=nil,nil
SendMailSubjectEditBox:SetText("")
bag[1]=material(2589,2)
click("Cloth")
eq(SendMailSubjectEditBox:GetText(),"Cloth materials")

bag[1]=material(2589,3);blocked=true
local oldPicks, oldDrops=picks,drops
click("Cloth")
eq(cursor.count,3);eq(bag[1],nil);eq(picks,oldPicks+1);eq(drops,oldDrops+1)
-- The player returns the stack; Mailstrom never does this automatically.
bag[1],cursor=cursor,nil
ghost=true
click("Cloth")
eq(cursor,bag[1]);eq(bag[1].isLocked,true);eq(picks,oldPicks+2);eq(drops,oldDrops+2)
cursor=nil;bag[1].isLocked=false
blocked=false;ghost=false
oldPicks=picks
SendMailFrameLockSendMail:Show()
click("Cloth")
eq(picks,oldPicks)
SendMailFrameLockSendMail:Hide()
commandPending=true
click("Cloth")
eq(picks,oldPicks)
commandPending=false
cursor=material(2996,6)
click("Cloth")
eq(picks,oldPicks);eq(cursor.itemID,2996);cursor=nil

-- The source can change between pickup and drop. Do not move the held
-- stack and do not use the source to clear or swap it.
oldDrops=drops
local unrelated=material(77777,1)
afterPickup=function(slot) bag[slot]=unrelated end
click("Cloth")
eq(drops,oldDrops);eq(bag[1],unrelated);eq(cursor.itemID,2589)
afterPickup=function() cursor=unrelated end
bag[1]=material(2589,2); cursor=nil
click("Cloth")
eq(drops,oldDrops);eq(cursor,unrelated);eq(bag[1],nil)
afterPickup=nil;cursor=nil

-- A partially successful batch retains its first stack and stops at the
-- first refusal. Neither callbacks nor another click with a held item retry.
bag[1],bag[2],bag[3]=material(2589,3),material(2996,2),material(2589,1)
blocked=false
afterDrop=function() blocked=true end
oldPicks,oldDrops=picks,drops
click("Cloth")
eq(drops,oldDrops+2);eq(picks,oldPicks+2)
eq(slots[2].count,3);eq(slots[3],nil);eq(bag[3].count,1);eq(cursor.itemID,2996)
assert(messages[#messages]:find("Attached 1 cloth stack.",1,true))
click("Cloth")
events:fire("OnEvent","MAIL_SEND_INFO_UPDATE")
events:fire("OnEvent","BAG_UPDATE_DELAYED")
eq(picks,oldPicks+2);eq(drops,oldDrops+2)
bag[2],cursor=cursor,nil

SendMailNameEditBox:SetText("Original")
SendMailBodyEditBox:SetText("Do not change")
click("Address book")
click("Friend Elf  (Guild; realm unknown)")
eq(SendMailNameEditBox:GetText(),"Friend Elf") -- full Forever name is valid
click("Friend Elf-Outside  (Guild, Friends)")
eq(SendMailNameEditBox:GetText(),"Friend Elf-Outside")
local setTo=SendMailNameEditBox.SetText
SendMailNameEditBox:SetText("Original")
function SendMailNameEditBox:SetText(value)
    setTo(self, value=="Friend Elf-Outside" and "Friend Elf" or value)
end
click("Friend Elf-Outside  (Guild, Friends)")
eq(SendMailNameEditBox:GetText(),"Original") -- Native edit-box rewrite must not stick.
function SendMailNameEditBox:SetText(value)
    if value=="Friend Elf-Outside" then setTo(self,"Partial");error("editbox unavailable") end
    setTo(self,value)
end
click("Friend Elf-Outside  (Guild, Friends)")
eq(SendMailNameEditBox:GetText(),"Original")
SendMailNameEditBox.SetText=setTo
eq(SendMailSubjectEditBox:GetText(),"Cloth materials")
eq(SendMailBodyEditBox:GetText(),"Do not change")
eq(slots[1].count,2)
GetNumGuildMembers=function() error("Roster unavailable") end
events:fire("OnEvent","GUILD_ROSTER_UPDATE")
eq(find("Friend Elf  (Guild; realm unknown)"),nil)
assert(find("Friend Elf-Outside  (Friends)"))
SendMailFrame:Hide()
eq(find("Cloth"),nil);eq(find("Friend Elf-Outside  (Friends)"),nil)
SendMailFrame:Show();eq(find("Friend Elf-Outside  (Friends)"),nil)
-- Native batch regression: the game accepts multiple requests from the
-- hardware click before any source/target change becomes visible.
local nativeCalls = {}
local pendingWork = {}
local spellTarget = false
SpellIsTargeting = function() return spellTarget end
C_Container.UseContainerItem = function(bagID, slot)
    eq(bagID, 0)
    assert(bag[slot])
    nativeCalls[#nativeCalls + 1] = slot
    pendingWork[#pendingWork + 1] = { slot = slot, item = bag[slot] }
    commandPending = true
end
local function prepareBatch()
    commandPending, spellTarget = false, false
    bag = { material(2589, 2), material(2996, 3), material(2589, 5) }
    slots, pendingWork, nativeCalls = {}, {}, {}
    SendMailSubjectEditBox:SetText("")
end
local function land(request, target)
    local entry = pendingWork[request]
    eq(slots[target], nil)
    slots[target], bag[entry.slot] = entry.item, nil
end
local function tickMail()
    events:fire("OnEvent", "MAIL_SEND_INFO_UPDATE")
    events:fire("OnEvent", "BAG_UPDATE_DELAYED")
end
prepareBatch()
slots[2] = material(2447, 7)
click("Cloth")
eq(table.concat(nativeCalls, ","), "1,2")
eq(slots[1],nil); eq(slots[3],nil); eq(bag[1].count,2)
click("Cloth"); tickMail()
eq(#nativeCalls,2)
land(1,1); tickMail()
eq(SendMailSubjectEditBox:GetText(),"")
land(2,3); commandPending=false; tickMail()
eq(slots[2].count,7); eq(bag[3].count,5); eq(SendMailSubjectEditBox:GetText(),"Cloth materials")
assert(messages[#messages]:find("Attached 2 cloth stacks.",1,true))
eq(picks, oldPicks+2); eq(drops, oldDrops+2)

-- One request fails, two identical successfully moved: one-to-one matching
-- and partial-result reporting must not count the unaccepted source.
prepareBatch()
bag[2] = material(2589, 2)
click("Cloth")
eq(table.concat(nativeCalls, ","), "1,2,3")
events:fire("OnEvent", "MAIL_FAILED") -- Refusal can precede the successful writes.
land(1,1); land(2,2); commandPending=false
tickMail()
timers[#timers]()
assert(messages[#messages]:find("Only 2 of 3 attempted stacks could be verified.",1,true))
eq(bag[3].count,5); eq(#nativeCalls,3)

-- A changed draft is not success even if the overall slot count increased.
prepareBatch()
local previous = material(2447,7); slots[2] = previous
click("Cloth")
land(1,1); slots[2] = material(2447,9); tickMail()
assert(messages[#messages]:find("Draft changed unexpectedly",1,true))
eq(SendMailSubjectEditBox:GetText(),""); eq(#nativeCalls,2)
prepareBatch()
click("Cloth")
slots[1] = material(2447,2); tickMail()
assert(messages[#messages]:find("Draft changed unexpectedly",1,true))
eq(SendMailSubjectEditBox:GetText(),""); eq(#nativeCalls,3)

-- Native routing must not risk another bag action with a competing context.
prepareBatch()
MerchantFrame = make("Merchant",UIParent)
click("Cloth"); eq(#nativeCalls,0)
MerchantFrame:Hide()
spellTarget=true
click("Cloth"); eq(#nativeCalls,0)
spellTarget=false
commandPending=true
click("Cloth"); eq(#nativeCalls,0)
commandPending=false
local nativeUse = C_Container.UseContainerItem
C_Container.UseContainerItem = function(...)
    nativeUse(...)
    events:fire("OnEvent", "MAIL_FAILED")
end
click("Cloth"); eq(#nativeCalls,1)
land(1,1); commandPending=false; tickMail()
assert(messages[#messages]:find("client stopped the batch",1,true))
C_Container.UseContainerItem = nativeUse

-- Delayed results must not override a subject the player typed or restart
-- work when the original draft has closed.
prepareBatch()
click("Cloth")
SendMailSubjectEditBox:SetText("My own subject")
SendMailSubjectEditBox:fire("OnTextChanged",true)
land(1,1); land(2,2); land(3,3); commandPending=false; tickMail()
eq(SendMailSubjectEditBox:GetText(),"My own subject")
prepareBatch()
click("Cloth")
SendMailFrame:Hide(); timers[#timers](); SendMailFrame:Show(); tickMail()
eq(#nativeCalls,3); eq(SendMailSubjectEditBox:GetText(),"")
-- The Alts picker can ask Blizzard independently of the character cache.
-- No To write until a deliberate row click; no SavedVariables mutation.
Enum = {AutoCompleteEntryFlag={AccountCharacter=128},
    AutoCompletePriority={AccountCharacter=5, AccountCharacterSameRealm=6}}
local lookups, blankWorks = 0, true
local function lookup(text, max, cursorAt, full, include, exclude)
    lookups = lookups + 1
    eq(max,25); eq(full,true); eq(include,128); eq(exclude,0)
    local _, length = text:gsub("[^\128-\191]", "")
    eq(cursorAt,length)
    if text=="" then
        if blankWorks then
            return {{name="Spangle Fangle",priority=6}, {name="Bweep Cat",priority=6},
                {name="Guild Impostor",priority=3}, {name=" Spangle Fangle ",priority=6},
                {name="Bad |Hname",priority=6}, {name={},priority=6}}
        end
        return {}
    elseif text=="Spangle F" then
        return {{name="Spangle Fangle",priority=6}, {name="Spangle Fangle-Other",priority=5}}
    elseif text=="Él" then
        return {{name="Élf Moon-Distant Realm",priority=5}}
    end
    return {}
end
C_AutoComplete = {GetAutoCompleteResults=lookup}
SendMailNameEditBox:SetText("Original")
click("Address book")
eq(lookups,0)
click("Alts")
eq(lookups,1);eq(SendMailNameEditBox:GetText(),"Original")
assert(find("Spangle Fangle  (Alts; realm unknown; Blizzard)"))
eq(find("Bweep Cat  (Alts; realm unknown; Blizzard)"),nil)
eq(find("Guild Impostor  (Alts; realm unknown; Blizzard)"),nil)
click("Spangle Fangle  (Alts; realm unknown; Blizzard)")
eq(SendMailNameEditBox:GetText(),"Spangle Fangle")
eq(next(MailstromDB.alts,"observed:bweep cat"),nil)
local search
for _, frame in ipairs(frames) do
    if frame.kind=="EditBox" and frame.width==238 and frame:IsVisible() then search=frame end
end
assert(search)
search:SetText("Spangle F")
eq(lookups,2);eq(SendMailNameEditBox:GetText(),"Spangle Fangle")
-- A different qualified address must not block an exact complete Forever name.
click("Spangle Fangle  (Alts; realm unknown; Blizzard)")
eq(SendMailNameEditBox:GetText(),"Spangle Fangle")
click("Spangle Fangle-Other  (Alts; Blizzard)")
eq(SendMailNameEditBox:GetText(),"Spangle Fangle-Other")
search:SetText("Él")
click("Élf Moon-Distant Realm  (Alts; Blizzard)")
eq(SendMailNameEditBox:GetText(),"Élf Moon-Distant Realm")
local beforeRoster = lookups
events:fire("OnEvent","GUILD_ROSTER_UPDATE")
eq(lookups,beforeRoster) -- roster refresh doesn't repeat the current query
blankWorks=false
search:SetText("")
eq(find("Spangle Fangle  (Alts; realm unknown; Blizzard)"),nil)
search:SetText("Spangle F")
assert(find("Spangle Fangle-Other  (Alts; Blizzard)"))
C_AutoComplete.GetAutoCompleteResults=function(query,max)
    if max>6 then error("Result cap") end
    return {{name="Fallback Alt-Outside",priority=5}}
end
search:SetText("Fallback")
click("Fallback Alt-Outside  (Alts; Blizzard)")
eq(SendMailNameEditBox:GetText(),"Fallback Alt-Outside")
C_AutoComplete.GetAutoCompleteResults=function() error("API unavailable") end
search:SetText("Missing")
eq(find("Fallback Alt-Outside  (Alts; Blizzard)"),nil)
eq(SendMailNameEditBox:GetText(),"Fallback Alt-Outside")
-- BOE preview must not move items until its dedicated Confirm click.
blocked=false;ghost=false;afterDrop=nil;afterPickup=nil
commandPending=false
bag={material(900001,1),material(900002,1),material(900003,1)}
slots={}; nativeCalls={}; pendingWork={}
local gearPicks,gearDrops = picks,drops
click("BOE Gear")
eq(#nativeCalls,0)
eq(picks,gearPicks);eq(drops,gearDrops) -- preview is read-only
assert(find("Attach gear"))
click("Cancel") -- cancel leaves bags and the draft unchanged
eq(picks,gearPicks);eq(drops,gearDrops)
eq(slots[1],nil)
click("BOE Gear")
assert(find("Attach gear"))
click("Attach gear")
eq(#nativeCalls,0) -- never use a native right-click that could equip and bind BOE gear
eq(picks,gearPicks+2);eq(drops,gearDrops+2)
eq(slots[1].itemID,900001);eq(slots[2].itemID,900002)
eq(bag[3].itemID,900003) -- druid can wear leather; keep it.
-- No automatic mail send; the safe cursor-to-mail path owns these requests.
MailFrame:Hide();eq(find("Cloth"),nil)
assert(MailstromDB.alts["observed:bweep cat"])
eq(MailstromDB.alts["observed:bweep cat"].address,"Bweep Cat")
assert(drops>=4)
print("Integrated client double passed: TOC, native batches, cursor fallback, fields, live contacts and Blizzard alt lookup")
