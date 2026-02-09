local _, ProfCraftLib = ...

ProfCraftLib = ProfCraftLib or {}
ProfCraftLib.ApiCompat = ProfCraftLib.ApiCompat or {}

local ApiCompat = ProfCraftLib.ApiCompat

local function hasTableFn(tbl, key)
    return type(tbl) == "table" and type(tbl[key]) == "function"
end

function ApiCompat:HasModernTradeSkillAPI()
    return hasTableFn(C_TradeSkillUI, "GetAllProfessionTradeSkillLines")
end

function ApiCompat:HasModernRecipeListAPI()
    return hasTableFn(C_TradeSkillUI, "GetFilteredRecipeIDs") and hasTableFn(C_TradeSkillUI, "GetRecipeInfo")
end

function ApiCompat:GetAddonMetadata(addonName, key)
    if hasTableFn(C_AddOns, "GetAddOnMetadata") then
        return C_AddOns.GetAddOnMetadata(addonName, key)
    end

    if type(GetAddOnMetadata) == "function" then
        return GetAddOnMetadata(addonName, key)
    end

    return nil
end

function ApiCompat:GetAllProfessionTradeSkillLines()
    if not self:HasModernTradeSkillAPI() then
        return nil
    end

    local ok, result = pcall(C_TradeSkillUI.GetAllProfessionTradeSkillLines)
    if ok and type(result) == "table" then
        return result
    end

    return nil
end

function ApiCompat:GetFilteredRecipeIDs(skillLineID)
    if not self:HasModernRecipeListAPI() then
        return nil
    end

    local ok, ids = pcall(C_TradeSkillUI.GetFilteredRecipeIDs, skillLineID)
    if ok and type(ids) == "table" then
        return ids
    end

    return nil
end

function ApiCompat:GetRecipeInfo(recipeID)
    if not hasTableFn(C_TradeSkillUI, "GetRecipeInfo") then
        return nil
    end

    local ok, info = pcall(C_TradeSkillUI.GetRecipeInfo, recipeID)
    if ok and type(info) == "table" then
        return info
    end

    return nil
end

function ApiCompat:GetLegacyProfessionIndexes()
    if type(GetProfessions) ~= "function" then
        return nil
    end

    return { GetProfessions() }
end

function ApiCompat:GetLegacyProfessionInfo(index)
    if type(GetProfessionInfo) ~= "function" then
        return nil
    end

    local name, _, rank, maxRank, _, _, skillLineID = GetProfessionInfo(index)
    return {
        professionName = name,
        rank = rank,
        maxRank = maxRank,
        skillLineID = skillLineID,
    }
end

function ApiCompat:Schedule(delaySeconds, cb)
    if hasTableFn(C_Timer, "After") then
        C_Timer.After(delaySeconds, cb)
        return true
    end

    return false
end
