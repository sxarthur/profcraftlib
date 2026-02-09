local ADDON_NAME, ProfCraftLib = ...

ProfCraftLib = ProfCraftLib or {}

local DataStore = ProfCraftLib.DataStore
local Scanner = ProfCraftLib.ProfessionScanner
local ApiCompat = ProfCraftLib.ApiCompat

local frame = CreateFrame("Frame")
ProfCraftLib.frame = frame

local SCAN_DEBOUNCE_SECONDS = 2
local SCAN_TIMER_ACTIVE = false
local LAST_SCAN_REQUEST_AT = 0
local pendingReason = nil
local debugEnabled = false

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

local function debugMsg(msg)
    if debugEnabled then
        printMsg("[debug] " .. msg)
    end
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
        printMsg(prefix .. " " .. payload:sub(index, index + chunkSize - 1))
        index = index + chunkSize
    end
end

local function countProfessions(tbl)
    local n = 0
    for _ in pairs(tbl or {}) do
        n = n + 1
    end
    return n
end

local function performScan(reason)
    SCAN_TIMER_ACTIVE = false

    local identity = DataStore:NormalizeIdentity()
    local snapshot = Scanner:BuildSnapshot(identity)
    local ok, status = DataStore:SaveCharacterSnapshot(snapshot)

    if ok and status == "updated" then
        printMsg(("Snapshot updated (%s): %d profession(s)"):format(reason or "manual", countProfessions(snapshot.professions)))
    elseif ok and status == "unchanged" then
        debugMsg("Snapshot unchanged; skipped full write")
    else
        printMsg("Snapshot update failed")
    end

    pendingReason = nil
end

local function requestScan(reason)
    local now = GetTime()
    pendingReason = reason or pendingReason or "event"

    if (now - LAST_SCAN_REQUEST_AT) < SCAN_DEBOUNCE_SECONDS then
        debugMsg("Debounced scan request: " .. tostring(pendingReason))
        return
    end

    LAST_SCAN_REQUEST_AT = now
    if SCAN_TIMER_ACTIVE then
        return
    end

    SCAN_TIMER_ACTIVE = true
    local scheduled = ApiCompat and ApiCompat:Schedule(0.25, function()
        performScan(pendingReason)
    end)

    if not scheduled then
        performScan(pendingReason)
    end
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
        emitChunked("EXPORT", toSimpleString(snapshot), 200)
        return
    end

    if msg == "debug on" then
        debugEnabled = true
        printMsg("Debug enabled")
        return
    end

    if msg == "debug off" then
        debugEnabled = false
        printMsg("Debug disabled")
        return
    end

    if msg == "prune" then
        DataStore:PruneStaleCharacters()
        printMsg("Pruned stale characters from account index")
        return
    end

    printMsg("Commands: /pcl scan | dump | export | debug on|off | prune")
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
