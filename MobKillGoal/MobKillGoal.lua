local addonName = ...
local frame = CreateFrame("Frame", "MobKillGoalFrame", UIParent, "BackdropTemplate")
frame:SetSize(250, 181)
frame:SetPoint("CENTER", UIParent, "CENTER", 0, -170)
frame:SetClampedToScreen(true)
frame:SetFrameStrata("HIGH")
frame:SetMovable(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
frame:SetScript("OnDragStart", frame.StartMoving)
frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
frame:SetBackdropColor(0.06, 0.06, 0.08, 0.9)

local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
label:SetPoint("TOP", 0, -10)
label:SetWidth(230)
local count = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
count:SetPoint("TOP", label, "BOTTOM", 0, -7)
local remaining = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
remaining:SetPoint("TOP", count, "BOTTOM", 0, -5)
local bar = CreateFrame("StatusBar", nil, frame)
bar:SetPoint("TOPLEFT", 10, -75)
bar:SetPoint("TOPRIGHT", -10, -75)
bar:SetHeight(12)
bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
bar:SetStatusBarColor(0.25, 0.55, 0.30)
local track = bar:CreateTexture(nil, "BACKGROUND")
track:SetAllPoints()
track:SetColorTexture(0.19, 0.19, 0.22, 1)
local xpDetails = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
xpDetails:SetPoint("TOP", bar, "BOTTOM", 0, -9)
xpDetails:SetWidth(230)
local xpBar = CreateFrame("StatusBar", nil, frame)
xpBar:SetPoint("BOTTOMLEFT", 10, 38)
xpBar:SetPoint("BOTTOMRIGHT", -10, 38)
xpBar:SetHeight(16)
xpBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
local xpTrack = xpBar:CreateTexture(nil, "BACKGROUND")
xpTrack:SetAllPoints()
xpTrack:SetColorTexture(0.19, 0.19, 0.22, 1)
local xpLabel = xpBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
xpLabel:SetPoint("CENTER")
local estimateButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
estimateButton:SetSize(132, 22)
estimateButton:SetPoint("BOTTOM", 0, 8)
estimateButton:SetText("Use XP Estimate")
estimateButton:Disable()
frame:Hide()

local db
local tracking = false
local selectedGUID
local selectedName

local positions = {
    topcenter = { "TOP", 0, -48 },
    topleft = { "TOPLEFT", 24, -50 },
    topright = { "TOPRIGHT", -24, -160 },
    center = { "CENTER", 0, -170 },
}

local function anchorCounter(position)
    frame:ClearAllPoints()
    frame:SetPoint(position[1], UIParent, position[1], position[2], position[3])
    frame:SetUserPlaced(false)
end

local function placeCounter()
    local position = positions[db.position]
    if not position then
        local ok, gamepad = pcall(function()
            return InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled()
        end)
        position = positions[(not ok or gamepad) and "topcenter" or "center"]
    end
    anchorCounter(position)
end

local function readable(value)
    return not issecretvalue or not issecretvalue(value)
end

local function escapePattern(text)
    return (text:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1"))
end

local xpPatterns = {}
for _, suffix in ipairs({ "FIRSTPERSON", "FIRSTPERSON_GROUP", "FIRSTPERSON_RAID",
    "EXHAUSTION1", "EXHAUSTION2", "EXHAUSTION4", "EXHAUSTION5" }) do
    local variants = suffix:match("^EXHAUSTION") and { "", "_GROUP", "_RAID" } or { "" }
    for _, variant in ipairs(variants) do
        local format = _G["COMBATLOG_XPGAIN_" .. suffix .. variant]
        if type(format) == "string" then
            local parts, slots, cursor = { "^" }, {}, 1
            for first, slot, kind, nextCursor in format:gmatch("()%%(%d*%$?)([sd])()") do
                parts[#parts + 1] = escapePattern(format:sub(cursor, first - 1))
                parts[#parts + 1] = kind == "d" and "(%d+)" or "(.-)"
                slots[#slots + 1] = tonumber(slot:match("%d+")) or #slots + 1
                cursor = nextCursor
            end
            parts[#parts + 1] = escapePattern(format:sub(cursor)) .. "$"
            if #slots >= 2 then
                xpPatterns[#xpPatterns + 1] = { pattern = table.concat(parts), slots = slots }
            end
        end
    end
end

local function recordKillXP(message)
    if not readable(message) or type(message) ~= "string" then return end
    for _, template in ipairs(xpPatterns) do
        local captures = { message:match(template.pattern) }
        if #captures > 0 then
            local name, amount
            for index, slot in ipairs(template.slots) do
                if slot == 1 then name = captures[index] end
                if slot == 2 then amount = tonumber(captures[index]) end
            end
            if amount and amount > 0 and (not db.targetID or name == db.targetName) then
                db.lastKillXP = amount
            end
            return
        end
    end
end

local function getXPProgress()
    local current, maximum = UnitXP("player"), UnitXPMax("player")
    if not readable(current) or not readable(maximum) or type(current) ~= "number"
        or type(maximum) ~= "number" or maximum <= 0 then return end
    return current, maximum
end

local function estimateKills(current, maximum)
    if current and db.lastKillXP then
        return math.ceil(math.max(0, maximum - current) / db.lastKillXP)
    end
end

local function refreshXP()
    local current, maximum = getXPProgress()
    if not current then
        estimateButton:Disable()
        xpBar:SetMinMaxValues(0, 1)
        xpBar:SetValue(0)
        xpLabel:SetText("")
        xpDetails:SetText("XP progress unavailable")
        return
    end
    local rested = GetXPExhaustion()
    if readable(rested) and type(rested) == "number" and rested > 0 then
        xpBar:SetStatusBarColor(0.25, 0.49, 0.89)
    else
        xpBar:SetStatusBarColor(0.52, 0.26, 0.73)
    end
    xpBar:SetMinMaxValues(0, maximum)
    xpBar:SetValue(current)
    xpLabel:SetText(("%d / %d XP"):format(current, maximum))
    local kills = estimateKills(current, maximum)
    estimateButton:SetEnabled(kills ~= nil and kills > 0)
    if kills then
        xpDetails:SetText(("%d XP last kill  |  ~%d kills to level"):format(db.lastKillXP, kills))
    else
        xpDetails:SetText("Kill an XP-granting mob for an estimate")
    end
end

local function npcID(guid)
    if not readable(guid) or type(guid) ~= "string" then return end
    local id = guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
        or guid:match("^Vehicle%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    return tonumber(id)
end

local function rememberTarget()
    local guid = UnitGUID("target")
    if not npcID(guid) then return end
    local name = UnitName("target")
    if readable(name) and type(name) == "string" then
        selectedGUID, selectedName = guid, name
    end
end

local function goalProgress()
    local startKills = db.levelGoalStart or 0
    return db.kills - startKills, db.goal - startKills
end

local function refresh()
    local title = db.targetName
    if not title and db.lastKillName then
        title = "Last kill: " .. db.lastKillName
    end
    label:SetText(title or "Mob Kill Goal")
    local kills, goal = goalProgress()
    bar:SetMinMaxValues(0, goal)
    bar:SetValue(math.min(kills, goal))
    count:SetText(("%d / %d"):format(kills, goal))
    local left = goal - kills
    remaining:SetText(left > 0 and ("%d kills remaining"):format(left) or "Goal complete")
    refreshXP()
    frame:SetShown(not db.hidden)
end

local function addKill()
    db.kills = db.kills + 1
    refresh()
    if db.kills == db.goal then
        print(("Mob Kill Goal complete: %d / %d"):format(goalProgress()))
    end
end

local function useXPEstimate()
    local kills = estimateKills(getXPProgress())
    if not kills then
        print("Mob Kill Goal: earn XP from a tracked mob before setting a level goal.")
        return
    end
    if kills == 0 then
        print("Mob Kill Goal: no kills are needed at the current XP total.")
        return
    end
    db.levelGoalStart = db.kills
    db.goal = db.kills + kills
    db.hidden = false
    refresh()
    print(("Mob Kill Goal: %d more kills set as your goal (0 / %d)."):format(kills, kills))
end

estimateButton:SetScript("OnClick", useXPEstimate)

local function start(goal, id, name)
    db.goal, db.kills = goal, 0
    db.levelGoalStart = nil
    db.targetID, db.targetName = id, name
    db.lastKillName = nil
    db.lastKillXP = nil
    db.hidden = false
    refresh()
end

local function initialize()
    if not db then
        MobKillGoalDB = MobKillGoalDB or { goal = 25, kills = 0 }
        db = MobKillGoalDB
        db.hidden = false
        local ok = pcall(frame.RegisterEvent, frame, "PARTY_KILL")
        tracking = ok and frame:IsEventRegistered("PARTY_KILL")
        pcall(frame.RegisterEvent, frame, "CHAT_MSG_COMBAT_XP_GAIN")
    end
    rememberTarget()
    placeCounter()
    refresh()
end

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_TARGET_CHANGED")
frame:RegisterEvent("PLAYER_XP_UPDATE")
frame:RegisterEvent("UPDATE_EXHAUSTION")
frame:SetScript("OnEvent", function(self, event, first, second)
    if event == "ADDON_LOADED" then
        if first ~= (addonName or "MobKillGoal") then return end
        self:UnregisterEvent("ADDON_LOADED")
        initialize()
        return
    end
    if event == "PLAYER_LOGIN" then
        self:UnregisterEvent("PLAYER_LOGIN")
        initialize()
        return
    end
    if event == "PLAYER_TARGET_CHANGED" then
        rememberTarget()
        return
    end
    if not db then return end
    if event == "CHAT_MSG_COMBAT_XP_GAIN" then
        recordKillXP(first)
        refreshXP()
        return
    end
    if event == "PLAYER_XP_UPDATE" or event == "UPDATE_EXHAUSTION" then
        refreshXP()
        return
    end

    local id = npcID(second)
    if not id or (db.targetID and db.targetID ~= id) or not readable(first) then return end
    local player = UnitGUID("player")
    local pet = UnitGUID("pet")
    if first and ((readable(player) and first == player) or (readable(pet) and first == pet)) then
        if second == selectedGUID then
            db.lastKillName = selectedName
        else
            db.lastKillName = nil
        end
        addKill()
    end
end)

local function parseAmount(value, minimum)
    local amount = tonumber(value)
    if amount and amount >= minimum and amount <= 999999 and amount == math.floor(amount) then
        return amount
    end
end

local positionHelp = "/mobgoal position topcenter | topleft | topright | center | auto"

local function runCommand(message)
    if not db then initialize() end
    local command, argument = message:match("^%s*(%S*)%s*(.-)%s*$")
    command = command:lower()
    local goal = parseAmount(command, 1)

    if command == "position" then
        if not positions[argument] and argument ~= "auto" then
            print(positionHelp)
            return
        end
        db.position = argument ~= "auto" and argument or nil
        db.hidden = false
        placeCounter()
        refresh()
        local kills, activeGoal = goalProgress()
        print(("Mob Kill Goal: %d / %d at %s."):format(kills, activeGoal, argument))
        return
    elseif command == "level" then
        useXPEstimate()
        return
    elseif command == "goal" or command == "kills" then
        local minimum = command == "goal" and 1 or 0
        local amount = parseAmount(argument, minimum)
        if not amount then
            print(("Mob Kill Goal: enter a whole number from %d to 999999."):format(minimum))
            return
        end
        db[command] = (db.levelGoalStart or 0) + amount
        refresh()
        return
    elseif command == "target" then
        local id = npcID(UnitGUID("target"))
        goal = parseAmount(argument, 1)
        if not id then
            print("Mob Kill Goal: select an NPC to track first.")
            return
        end
        if goal then
            local name = UnitName("target")
            start(goal, id, readable(name) and name or ("NPC " .. id))
            return
        end
    elseif goal and argument == "" then
        start(goal)
        return
    elseif command == "reset" then
        db.kills = db.levelGoalStart or 0
        db.lastKillName = nil
        db.lastKillXP = nil
        refresh()
        return
    elseif command == "show" or command == "hide" then
        db.hidden = command == "hide"
        refresh()
        if not db.hidden then
            local kills, activeGoal = goalProgress()
            print(("Mob Kill Goal: %d / %d. Automatic tracking: %s."):format(
                kills, activeGoal, tracking and "event registered" or "unavailable"))
        end
        return
    elseif command == "add" then
        addKill()
        return
    end

    print("/mobgoal 25 | /mobgoal target 25 | /mobgoal goal 50 | /mobgoal kills 12")
    print("/mobgoal reset | /mobgoal show | /mobgoal hide | /mobgoal add")
    print("/mobgoal level - Set the remaining goal from the XP estimate.")
    print(positionHelp)
end

SLASH_MOBKILLGOAL1 = "/mobgoal"
SlashCmdList.MOBKILLGOAL = function(message)
    local ok, err = pcall(runCommand, message)
    if not ok then
        print("Mob Kill Goal error: " .. tostring(err))
    end
end

