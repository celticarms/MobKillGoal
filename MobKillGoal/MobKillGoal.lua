local addonName = ...
local frame = CreateFrame("Frame", "MobKillGoalFrame", UIParent, "BackdropTemplate")
frame:SetSize(250, 118)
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
bar:SetPoint("BOTTOMLEFT", 10, 10)
bar:SetPoint("BOTTOMRIGHT", -10, 10)
bar:SetHeight(12)
bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
bar:SetStatusBarColor(0.25, 0.55, 0.30)
local track = bar:CreateTexture(nil, "BACKGROUND")
track:SetAllPoints()
track:SetColorTexture(0.19, 0.19, 0.22, 1)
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

local function refresh()
    local title = db.targetName
    if not title and db.lastKillName then
        title = "Last kill: " .. db.lastKillName
    end
    label:SetText(title or "Mob Kill Goal")
    bar:SetMinMaxValues(0, db.goal)
    bar:SetValue(math.min(db.kills, db.goal))
    count:SetText(("%d / %d"):format(db.kills, db.goal))
    local left = db.goal - db.kills
    remaining:SetText(left > 0 and ("%d kills remaining"):format(left) or "Goal complete")
    frame:SetShown(not db.hidden)
end

local function addKill()
    db.kills = db.kills + 1
    refresh()
    if db.kills == db.goal then
        print(("Mob Kill Goal complete: %d / %d"):format(db.kills, db.goal))
    end
end

local function start(goal, id, name)
    db.goal, db.kills = goal, 0
    db.targetID, db.targetName = id, name
    db.lastKillName = nil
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
    end
    rememberTarget()
    placeCounter()
    refresh()
end

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_TARGET_CHANGED")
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
        print(("Mob Kill Goal: %d / %d at %s."):format(db.kills, db.goal, argument))
        return
    elseif command == "goal" or command == "kills" then
        local minimum = command == "goal" and 1 or 0
        local amount = parseAmount(argument, minimum)
        if not amount then
            print(("Mob Kill Goal: enter a whole number from %d to 999999."):format(minimum))
            return
        end
        db[command] = amount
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
        db.kills = 0
        db.lastKillName = nil
        refresh()
        return
    elseif command == "show" or command == "hide" then
        db.hidden = command == "hide"
        refresh()
        if not db.hidden then
            print(("Mob Kill Goal: %d / %d. Automatic tracking: %s."):format(
                db.kills, db.goal, tracking and "event registered" or "unavailable"))
        end
        return
    elseif command == "add" then
        addKill()
        return
    end

    print("/mobgoal 25 | /mobgoal target 25 | /mobgoal goal 50 | /mobgoal kills 12")
    print("/mobgoal reset | /mobgoal show | /mobgoal hide | /mobgoal add")
    print(positionHelp)
end

SLASH_MOBKILLGOAL1 = "/mobgoal"
SlashCmdList.MOBKILLGOAL = function(message)
    local ok, err = pcall(runCommand, message)
    if not ok then
        print("Mob Kill Goal error: " .. tostring(err))
    end
end

