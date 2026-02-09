local ADDON_NAME, ProfCraftLib = ...

ProfCraftLib = ProfCraftLib or {}

local DataStore = ProfCraftLib.DataStore
local Scanner = ProfCraftLib.ProfessionScanner

local frame = CreateFrame("Frame")
ProfCraftLib.frame = frame

local SCAN_DEBOUNCE_SECONDS = 2
local LAST_SCAN_REQUEST_AT = 0
local pendingReason = nil

local trackedEvents = {
    "ADDON_LOADED",
    "PLAYER_LOGIN",
    "PLAYER_ENTERING_WORLD",
    "SKILL_LINES_CHANGED",
    "TRADE_SKILL_LIST_UPDATE",
    "TRADE_SKILL_DATA_SOURCE_CHANGED",
    "TRADE_SKILL_SHOW",
    "CHAT_MSG_SKILL",
}

local function printMsg(msg)
    DEFAULT_CHAT_FRAME:AddMessage(("|cFF33CCFF%s|r: %s"):format(ADDON_NAME, msg))
end

local function toSimpleString(v)
    if type(v) ~= "table" then
        if type(v) == "string" then
            return string.format("%q", v)
        end
        return tostring(v)
    end

    local parts = {"{"}
    for k, val in pairs(v) do
        table.insert(parts, tostring(k) .. "=" .. toSimpleString(val) .. ",")
    end
    table.insert(parts, "}")
    return table.concat(parts)
end

local function emitChunked(prefix, payload, chunkSize)
    chunkSize = chunkSize or 220
    local index = 1

    while index <= #payload do
        local chunk = payload:sub(index, index + chunkSize - 1)
        printMsg(prefix .. " " .. chunk)
        index = index + chunkSize
    end
end

local function performScan(reason)
    local identity = DataStore:NormalizeIdentity()
    local snapshot = Scanner:BuildSnapshot(identity)

    if DataStore:SaveCharacterSnapshot(snapshot) then
        printMsg(("Snapshot updated (%s): %d profession(s)"):format(reason or "manual", snapshot.professions and (function(tbl) local n=0 for _ in pairs(tbl) do n=n+1 end return n end)(snapshot.professions) or 0))
    else
        printMsg("Snapshot update failed")
    end
end

local function requestScan(reason)
    local now = GetTime()
    pendingReason = reason or pendingReason or "event"

    if (now - LAST_SCAN_REQUEST_AT) < SCAN_DEBOUNCE_SECONDS then
        return
    end

    LAST_SCAN_REQUEST_AT = now
    C_Timer.After(0.25, function()
        performScan(pendingReason)
        pendingReason = nil
    end)
end

local function slashHandler(msg)
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")

    local guid = UnitGUID("player")

    if msg == "scan" or msg == "rescan" then
        requestScan("slash")
        return
    end

    if msg == "dump" then
        local summary = DataStore:ExportCurrentCharacterSummary(guid)
        if not summary then
            printMsg("No snapshot available for current character")
            return
        end

        printMsg("Current character summary: " .. toSimpleString(summary))
        return
    end

    if msg == "export" then
        local snapshot = DataStore:GetCharacterSnapshot(guid)
        if not snapshot then
            printMsg("No snapshot available for export")
            return
        end

        local payload = toSimpleString(snapshot)
        emitChunked("EXPORT", payload, 200)
        return
    end

    printMsg("Commands: /pcl scan | dump | export")
end

local function onAddonLoaded(name)
    if name ~= ADDON_NAME then
        return
    end

    DataStore:Initialize()
    SLASH_PROFCRAFTLIB1 = "/pcl"
    SlashCmdList.PROFCRAFTLIB = slashHandler

    printMsg("Loaded. Use /pcl for commands.")
end

frame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        onAddonLoaded(...)
        return
    end

    if event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        requestScan(event)
        return
    end

    if event == "SKILL_LINES_CHANGED" or event == "TRADE_SKILL_LIST_UPDATE" or event == "TRADE_SKILL_DATA_SOURCE_CHANGED" or event == "TRADE_SKILL_SHOW" or event == "CHAT_MSG_SKILL" then
        requestScan(event)
    end
end)

for _, eventName in ipairs(trackedEvents) do
    frame:RegisterEvent(eventName)
end
