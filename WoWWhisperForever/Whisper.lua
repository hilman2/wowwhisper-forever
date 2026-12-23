local DUNGEONS = 2
local roles = {
    { label = "Healer", message = "Hey! Got room for a Resto Druid healer? I'm by the entrance, HoTs ready to roll! :)" },
    { label = "Tank", message = "Hey! Got room for a Druid tank? I'm by the entrance, paws ready for the first pull! :)" },
    { label = "DPS", message = "Hey! Got room for a Boomkin DPS? I'm by the entrance, feathers fluffed and Starfire ready! :)" },
}

local german = GetLocale() == "deDE"
local sendTo = german and "Jetzt %s anflüstern" or "Whisper %s now"
local selectGroup = german and "Wähle unter „Gruppen“ eine Dungeon-Gruppe aus."
    or "Select a dungeon group under Groups."
local chatUnavailable = german and "WoW erlaubt gerade keine Flüsternachrichten über Addons."
    or "WoW is currently blocking whispers from addons."

local function selectedLeader(browse)
    if not browse:IsVisible() or browse.searching or browse.CategoryDropdown:GetValue() ~= DUNGEONS then
        return nil
    end
    if C_ChatInfo.InChatMessagingLockdown() or not C_SocialRestrictions.CanSendChat() then
        return nil, chatUnavailable
    end

    local node = browse.selectionBehavior:GetSelectedElementData()[1]
    local resultID = node and node.data.resultID
    if not resultID then return nil end

    local info = C_LFGList.GetSearchResultInfo(resultID)
    if issecretvalue(info) or not info then return nil end
    if hasanysecretvalues(info.hasSelf, info.isDelisted, info.numMembers, info.leaderName) then return nil end
    if info.hasSelf or info.isDelisted or (info.numMembers or 0) <= 1 then return nil end
    if info.leaderName and info.leaderName ~= "" then return info.leaderName end
end

local function showTooltip(button, leader, reason)
    GameTooltip:SetOwner(button, "ANCHOR_TOP")
    GameTooltip:SetText(leader and sendTo:format(leader) or WHISPER)
    GameTooltip:AddLine(button.message, 1, 1, 1, true)
    if not leader then GameTooltip:AddLine(reason or selectGroup, 1, 0.8, 0, true) end
    GameTooltip:Show()
end

local function addButtons()
    local browse = LFGBrowseFrame
    local bar = CreateFrame("Frame", nil, browse)
    bar:SetPoint("LEFT", browse.SendMessageButton, "RIGHT", 4, 0)
    bar:SetPoint("RIGHT", browse.GroupInviteButton, "LEFT", -4, 0)
    bar:SetHeight(28)

    local buttons = {}
    local anchors = { "LEFT", "CENTER", "RIGHT" }
    for i, role in ipairs(roles) do
        local button = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
        button:SetSize(60, 28)
        button:SetPoint(anchors[i], bar, anchors[i])
        button:SetText(role.label)
        button.message = role.message
        button:RegisterForClicks("LeftButtonUp")
        button:SetMotionScriptsWhileDisabled(true)
        button:SetScript("OnEnter", function(self)
            showTooltip(self, selectedLeader(browse))
        end)
        button:SetScript("OnLeave", GameTooltip_Hide)
        button:SetScript("OnClick", function(self)
            local leader = selectedLeader(browse)
            if leader then C_ChatInfo.SendChatMessage(self.message, "WHISPER", nil, leader) end
        end)
        buttons[i] = button
    end

    local function refresh()
        bar:SetShown(browse.CategoryDropdown:GetValue() == DUNGEONS)
        if not bar:IsVisible() then return end
        local leader, reason = selectedLeader(browse)
        for _, button in ipairs(buttons) do
            button:SetEnabled(leader ~= nil)
            if GameTooltip:IsOwned(button) then showTooltip(button, leader, reason) end
        end
    end

    hooksecurefunc(browse, "UpdateButtonState", refresh)
    hooksecurefunc(browse.CategoryDropdown, "SetValue", refresh)
    bar:RegisterEvent("LFG_LIST_SEARCH_RESULT_UPDATED")
    bar:RegisterEvent("CHAT_DISABLED_CHANGED")
    bar:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
    bar:SetScript("OnEvent", function(_, event)
        if event == "ADDON_RESTRICTION_STATE_CHANGED" then
            C_Timer.After(0, refresh)
        else
            refresh()
        end
    end)
    refresh()
end

EventUtil.ContinueOnAddOnLoaded("Blizzard_GroupFinder_VanillaStyle", addButtons)
