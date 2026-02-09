local _, ProfCraftLib = ...

ProfCraftLib = ProfCraftLib or {}
ProfCraftLib.ProfessionScanner = ProfCraftLib.ProfessionScanner or {}

local Scanner = ProfCraftLib.ProfessionScanner
local IdResolver = ProfCraftLib.IdResolver
local ApiCompat = ProfCraftLib.ApiCompat

function Scanner:GetTradeSkillLines()
    local lines = {}

    local allLines = ApiCompat and ApiCompat:GetAllProfessionTradeSkillLines()
    if type(allLines) == "table" then
        for _, info in ipairs(allLines) do
            local skillLineID = IdResolver:NormalizeSkillLineID(info and (info.tradeSkillLineID or info.skillLineID or info.parentProfessionID))
            if skillLineID then
                lines[skillLineID] = {
                    skillLineID = skillLineID,
                    professionName = info.professionName or info.displayName or tostring(skillLineID),
                    rank = info.skillLevel or info.currentSkillLevel or 0,
                    maxRank = info.maxSkillLevel or info.maxRank or 0,
                }
            end
        end
        return lines
    end

    local indexes = ApiCompat and ApiCompat:GetLegacyProfessionIndexes() or nil
    if type(indexes) == "table" then
        for _, index in ipairs(indexes) do
            if index then
                local info = ApiCompat:GetLegacyProfessionInfo(index)
                local skillLineID = IdResolver:NormalizeSkillLineID(info and (info.skillLineID or index))
                if skillLineID then
                    lines[skillLineID] = {
                        skillLineID = skillLineID,
                        professionName = info.professionName or tostring(skillLineID),
                        rank = info.rank or 0,
                        maxRank = info.maxRank or 0,
                    }
                end
            end
        end
    end

    return lines
end

function Scanner:GetRecipeInfos(skillLineID)
    local recipes = {}
    local recipeIDs = ApiCompat and ApiCompat:GetFilteredRecipeIDs(skillLineID) or nil
    if type(recipeIDs) ~= "table" then
        return recipes
    end

    for _, recipeID in ipairs(recipeIDs) do
        local recipeInfo = ApiCompat:GetRecipeInfo(recipeID) or {}
        table.insert(recipes, {
            recipeID = IdResolver:NormalizeRecipeID(recipeInfo) or IdResolver:NormalizeRecipeID(recipeID),
            spellID = IdResolver:NormalizeSpellID(recipeInfo),
            recipeName = recipeInfo.name or tostring(recipeID),
            categoryID = recipeInfo.categoryID,
            categoryName = recipeInfo.categoryName,
            groupID = recipeInfo.groupID,
            learned = recipeInfo.learned == true or recipeInfo.isLearned == true,
            source = IdResolver:NormalizeSourceLinkage(recipeInfo),
        })
    end

    return recipes
end

function Scanner:BuildSnapshot(identity)
    local snapshot = {
        identity = identity,
        lastScanAt = time(),
        version = ProfCraftLib.DataStore:GetAddonVersion(),
        scanMode = {
            tradeSkillAPI = (ApiCompat and ApiCompat:HasModernTradeSkillAPI()) and "modern" or "legacy_or_none",
            recipeAPI = (ApiCompat and ApiCompat:HasModernRecipeListAPI()) and "modern" or "partial_or_none",
        },
        professions = {},
    }

    local lines = self:GetTradeSkillLines()
    for skillLineID, profession in pairs(lines) do
        snapshot.professions[skillLineID] = {
            skillLineID = skillLineID,
            professionName = profession.professionName,
            rank = profession.rank,
            maxRank = profession.maxRank,
            recipes = self:GetRecipeInfos(skillLineID),
        }
    end

    return snapshot
end
