local ADDON_NAME, ProfCraftLib = ...

ProfCraftLib = ProfCraftLib or {}
ProfCraftLib.DataStore = ProfCraftLib.DataStore or {}

local DataStore = ProfCraftLib.DataStore

DataStore.SCHEMA_VERSION = 1

local function wipeShallow(tbl)
    if type(tbl) ~= "table" then
        return
    end

    for k in pairs(tbl) do
        tbl[k] = nil
    end
end

local function ensureTable(parent, key)
    if type(parent[key]) ~= "table" then
        parent[key] = {}
    end

    return parent[key]
end

local function now()
    return time()
end

function DataStore:GetAddonVersion()
    return (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version")) or "0.0.0"
end

function DataStore:NormalizeIdentity(playerMeta)
    local realmName = (playerMeta and playerMeta.realm) or GetRealmName() or "UnknownRealm"
    local charName = (playerMeta and playerMeta.name) or UnitName("player") or "Unknown"
    local faction = (playerMeta and playerMeta.faction) or UnitFactionGroup("player") or "Neutral"

    local guid = (playerMeta and playerMeta.guid) or UnitGUID("player") or (realmName .. ":" .. charName)

    return {
        guid = guid,
        name = charName,
        realm = realmName,
        faction = faction,
        class = (playerMeta and playerMeta.class) or select(2, UnitClass("player")) or "UNKNOWN",
        level = (playerMeta and playerMeta.level) or UnitLevel("player") or 0,
    }
end

function DataStore:Initialize()
    ProfCraftLibDB = ProfCraftLibDB or {}
    local db = ProfCraftLibDB

    db.schemaVersion = db.schemaVersion or 0
    db.meta = db.meta or {}
    db.characters = db.characters or {}
    db.aggregate = db.aggregate or {}

    db.meta.lastLoadedVersion = self:GetAddonVersion()
    db.meta.lastLoadedAt = now()

    self.db = db
    self:MigrateIfNeeded()
end

function DataStore:MigrateIfNeeded()
    local db = self.db
    local current = db.schemaVersion or 0

    if current > self.SCHEMA_VERSION then
        -- Forward compatibility: keep data as-is.
        return
    end

    if current < 1 then
        db.characters = db.characters or {}
        db.aggregate = db.aggregate or {}
        current = 1
    end

    db.schemaVersion = current
end

function DataStore:CreateCharacterSnapshot(identity)
    local ts = now()
    return {
        identity = identity,
        lastScanAt = ts,
        lastSeenAt = ts,
        version = self:GetAddonVersion(),
        professions = {},
    }
end

function DataStore:SaveCharacterSnapshot(snapshot)
    if not snapshot or not snapshot.identity or not snapshot.identity.guid then
        return false
    end

    local guid = snapshot.identity.guid
    snapshot.lastSeenAt = now()

    self.db.characters[guid] = snapshot
    self:RebuildAggregateForCharacter(snapshot)
    self:TouchPerCharacterCache(snapshot)
    return true
end

function DataStore:TouchPerCharacterCache(snapshot)
    ProfCraftLibCharDB = ProfCraftLibCharDB or {}
    local cache = ProfCraftLibCharDB

    cache.schemaVersion = self.db.schemaVersion
    cache.lastSnapshot = snapshot
    cache.lastScanAt = snapshot.lastScanAt
end

function DataStore:GetCharacterSnapshot(guid)
    if not self.db then
        return nil
    end

    return self.db.characters[guid]
end

function DataStore:RebuildAggregateForCharacter(snapshot)
    local guid = snapshot.identity.guid
    local aggregate = ensureTable(self.db.aggregate, guid)

    wipeShallow(aggregate)

    aggregate.identity = snapshot.identity
    aggregate.lastSeenAt = snapshot.lastSeenAt
    aggregate.lastScanAt = snapshot.lastScanAt
    aggregate.version = snapshot.version
    aggregate.professions = {}

    for skillLineID, profession in pairs(snapshot.professions or {}) do
        local compact = {
            professionName = profession.professionName,
            rank = profession.rank,
            maxRank = profession.maxRank,
            knownRecipeCount = 0,
            recipeIDs = {},
        }

        local dedup = {}
        for _, recipe in ipairs(profession.recipes or {}) do
            local key = recipe.recipeID or recipe.spellID
            if key and not dedup[key] then
                dedup[key] = true
                table.insert(compact.recipeIDs, key)
                compact.knownRecipeCount = compact.knownRecipeCount + 1
            end
        end

        aggregate.professions[skillLineID] = compact
    end
end

function DataStore:PruneStaleCharacters(maxAgeSeconds)
    local cutoff = now() - (maxAgeSeconds or (180 * 24 * 60 * 60))

    for guid, summary in pairs(self.db.aggregate or {}) do
        if (summary.lastSeenAt or 0) < cutoff then
            self.db.aggregate[guid] = nil
        end
    end
end

function DataStore:ExportCurrentCharacterSummary(guid)
    local snapshot = self:GetCharacterSnapshot(guid)
    if not snapshot then
        return nil
    end

    local result = {
        guid = snapshot.identity.guid,
        name = snapshot.identity.name,
        realm = snapshot.identity.realm,
        faction = snapshot.identity.faction,
        class = snapshot.identity.class,
        level = snapshot.identity.level,
        lastScanAt = snapshot.lastScanAt,
        version = snapshot.version,
        professions = {},
    }

    for skillLineID, profession in pairs(snapshot.professions or {}) do
        result.professions[tostring(skillLineID)] = {
            name = profession.professionName,
            rank = profession.rank,
            maxRank = profession.maxRank,
            recipes = #profession.recipes,
        }
    end

    return result
end
