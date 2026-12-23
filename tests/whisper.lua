local buttons, sent, results = {}, {}, {}
local bar, onLoaded, after, selection
local secret = {}
local locked, chatEnabled = false, true

function GetLocale() return "deDE" end
function issecretvalue(value) return value == secret end
function hasanysecretvalues(...)
    for i = 1, select("#", ...) do
        if issecretvalue(select(i, ...)) then return true end
    end
    return false
end

EventUtil = {}
function EventUtil.ContinueOnAddOnLoaded(name, callback)
    assert(name == "Blizzard_GroupFinder_VanillaStyle")
    onLoaded = callback
end

local function noop() end
local frame = {
    SetSize = noop, SetHeight = noop, SetPoint = noop, SetMotionScriptsWhileDisabled = noop,
}
function frame:SetShown(value) self.shown = value end
function frame:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function frame:SetEnabled(value) self.enabled = value end
function frame:SetText(text) self.text = text end
function frame:SetScript(name, callback) self[name] = callback end
function frame:RegisterEvent(name) self.events[name] = true end
function frame:RegisterForClicks(click) assert(click == "LeftButtonUp") end
function CreateFrame(kind, name, parent, template)
    local f = setmetatable({ shown = true, parent = parent, events = {} }, { __index = frame })
    if kind == "Button" then
        assert(parent == bar and template == "UIPanelButtonTemplate")
        buttons[#buttons + 1] = f
    elseif parent and parent == LFGBrowseFrame then
        bar = f
    end
    return f
end

function hooksecurefunc(object, key, hook)
    local original = assert(object[key])
    object[key] = function(...)
        original(...)
        hook(...)
    end
end

WHISPER = "Flüstern"
GameTooltip = { Show = noop }
function GameTooltip:IsOwned(button) return self.owner == button end
function GameTooltip:SetOwner(button) self.owner = button end
function GameTooltip:SetText(title) self.title, self.lines = title, {} end
function GameTooltip:AddLine(text) table.insert(self.lines, text) end
function GameTooltip_Hide() GameTooltip.owner = nil end

C_Timer = { After = function(delay, callback) assert(delay == 0) after = callback end }
C_SocialRestrictions = { CanSendChat = function() return chatEnabled end }
C_ChatInfo = { InChatMessagingLockdown = function() return locked end }
function C_ChatInfo.SendChatMessage(text, channel, language, name)
    assert(channel == "WHISPER" and language == nil)
    sent[#sent + 1] = { text = text, name = name }
end
C_LFGList = {}
function C_LFGList.GetSearchResultInfo(id)
    assert(not locked and chatEnabled)
    return results[id]
end

dofile("WoWWhisperForever/Whisper.lua")
assert(#buttons == 0)
local browse = CreateFrame("Frame")
LFGBrowseFrame = browse
browse.SendMessageButton, browse.GroupInviteButton = {}, {}
browse.UpdateButtonState = noop
browse.CategoryDropdown = { GetValue = function(self) return self.id end }
function browse.CategoryDropdown:SetValue(id) self.id = id end
browse.selectionBehavior = { GetSelectedElementData = function() return { selection } end }
onLoaded()
assert(#buttons == 3 and not bar:IsVisible())
local healer, tank, dps = unpack(buttons)
assert(healer.text == "Healer" and tank.text == "Tank" and dps.text == "DPS")

local function selectResult(id)
    selection = id and { data = { resultID = id } }
    browse:UpdateButtonState()
end
local function event(name, ...)
    assert(bar.events[name])
    bar:OnEvent(name, ...)
end
local function checkEnabled(expected)
    for _, button in ipairs(buttons) do assert(button.enabled == expected) end
end

browse.CategoryDropdown:SetValue(2)
assert(bar:IsVisible())
checkEnabled(false)
results[5] = { numMembers = 3, leaderName = "Farn-Realm" }
selectResult(5)
checkEnabled(true)
local messages = {
    "Hey! Got room for a Resto Druid healer? I'm by the entrance, HoTs ready to roll! :)",
    "Hey! Got room for a Druid tank? I'm by the entrance, paws ready for the first pull! :)",
    "Hey! Got room for a Boomkin DPS? I'm by the entrance, feathers fluffed and Starfire ready! :)",
}
for i, button in ipairs(buttons) do
    button:OnEnter()
    assert(GameTooltip.title:find("Farn-Realm", 1, true) and GameTooltip.lines[1] == messages[i])
    assert(#sent == i - 1)
    button:OnClick()
    assert(#sent == i and sent[i].name == "Farn-Realm" and sent[i].text == messages[i])
    button:OnLeave()
end

healer:OnEnter()
results[5].leaderName = "Moos"
event("LFG_LIST_SEARCH_RESULT_UPDATED", 5)
assert(GameTooltip.title:find("Moos"))
results[5].isDelisted = true
healer:OnClick()
assert(#sent == 3)
event("LFG_LIST_SEARCH_RESULT_UPDATED", 5)
checkEnabled(false)
healer:OnLeave()

for _, result in ipairs({
    { numMembers = 1, leaderName = "Solo" },
    { numMembers = 2, leaderName = "Self", hasSelf = true },
    { numMembers = 2 }, { numMembers = 2, leaderName = "" },
    { numMembers = 2, leaderName = secret }, { numMembers = secret, leaderName = "Hidden" },
    secret,
}) do
    results[6] = result
    selectResult(6)
    checkEnabled(false)
    tank:OnClick()
end
selectResult(7)
checkEnabled(false)
results[7] = { numMembers = 2, leaderName = "Blüte" }
event("LFG_LIST_SEARCH_RESULT_UPDATED", 7)
checkEnabled(true)
chatEnabled = false
event("CHAT_DISABLED_CHANGED")
checkEnabled(false)
chatEnabled = true
event("ADDON_RESTRICTION_STATE_CHANGED")
locked = true
after()
checkEnabled(false)
locked = false
event("ADDON_RESTRICTION_STATE_CHANGED")
after()
checkEnabled(true)
browse.CategoryDropdown:SetValue(114)
assert(not bar:IsVisible())
dps:OnClick()
browse.CategoryDropdown:SetValue(2)
assert(#sent == 3)
dps:OnClick()
assert(#sent == 4 and sent[4].name == "Blüte")
selectResult(nil)
checkEnabled(false)
dps:OnClick()
assert(#sent == 4)
print("WoWWhisper Forever tests passed")
