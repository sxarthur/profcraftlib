local _, ProfCraftLib = ...

ProfCraftLib = ProfCraftLib or {}
ProfCraftLib.IdResolver = ProfCraftLib.IdResolver or {}

local IdResolver = ProfCraftLib.IdResolver

local function tonumberOrNil(v)
    local n = tonumber(v)
    if n and n > 0 then
        return n
    end

    return nil
end

function IdResolver:NormalizeSkillLineID(raw)
    return tonumberOrNil(raw)
end

function IdResolver:NormalizeRecipeID(recipeInfo)
    if type(recipeInfo) == "number" then
        return tonumberOrNil(recipeInfo)
    end

    if type(recipeInfo) ~= "table" then
        return nil
    end

    return tonumberOrNil(recipeInfo.recipeID) or tonumberOrNil(recipeInfo.spellID) or tonumberOrNil(recipeInfo.recipeSpellID)
end

function IdResolver:NormalizeSpellID(recipeInfo)
    if type(recipeInfo) ~= "table" then
        return nil
    end

    return tonumberOrNil(recipeInfo.spellID) or tonumberOrNil(recipeInfo.recipeSpellID)
end

function IdResolver:NormalizeSourceLinkage(recipeInfo)
    if type(recipeInfo) ~= "table" then
        return {}
    end

    local sourceData = {
        learned = recipeInfo.learned == true or recipeInfo.isLearned == true,
        sourceType = recipeInfo.sourceType or recipeInfo.recipeSource,
        trainerID = tonumberOrNil(recipeInfo.trainerID),
        discoveryID = tonumberOrNil(recipeInfo.discoveryID),
        itemID = tonumberOrNil(recipeInfo.itemID),
        questID = tonumberOrNil(recipeInfo.questID),
        unlockID = tonumberOrNil(recipeInfo.unlockID),
    }

    local filtered = {}
    for k, v in pairs(sourceData) do
        if v ~= nil and v ~= false then
            filtered[k] = v
        end
    end

    return filtered
end

function IdResolver:BuildRecipeKey(skillLineID, recipeID, spellID)
    return table.concat({
        tostring(skillLineID or 0),
        tostring(recipeID or 0),
        tostring(spellID or 0),
    }, ":")
end
