local _, ProfCraftLib = ...

ProfCraftLib = ProfCraftLib or {}
ProfCraftLib.ProfessionScanner = ProfCraftLib.ProfessionScanner or {}

local Scanner = ProfCraftLib.ProfessionScanner
local IdResolver = ProfCraftLib.IdResolver

local function safeCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end

    return pcall(fn, ...)
end

function Scanner:GetProfessionDataSource()
    if C_TradeSkillUI and type(C_TradeSkillUI.GetAllProfessionTradeSkillLines) == "function" then
        return "C_TradeSkillUI"
    end

    if type(GetProfessions) == "function" then
        return "Legacy"
    end

    return "None"
end

function Scanner:GetTradeSkillLines()
    local source = self:GetProfessionDataSource()
    local lines = {}

    if source == "C_TradeSkillUI" then
        local ok, allLines = safeCall(C_TradeSkillUI.GetAllProfessionTradeSkillLines)
        if ok and type(allLines) == "table" then
            for _, info in ipairs(allLines) do
                local skillLineID = IdResolver:NormalizeSkillLineID(info and (info.tradeSkillLineID or info.skillLineID or info.parentProfessionID))
                if skillLineID then
                    lines[skillLineID] = {
                        skillLineID = skillLineID,
                        professionName = info.professionName or info.displayName or (C_TradeSkillUI.GetTradeSkillDisplayName and C_TradeSkillUI.GetTradeSkillDisplayName(skillLineID)) or tostring(skillLineID),
                        rank = info.skillLevel or info.currentSkillLevel or 0,
                        maxRank = info.maxSkillLevel or info.maxRank or 0,
                    }
                end
            end
        end
    elseif source == "Legacy" then
        local ids = {GetProfessions()}
        for _, profIndex in ipairs(ids) do
            if profIndex then
                local name, _, rank, maxRank, _, _, skillLineID = GetProfessionInfo(profIndex)
                skillLineID = IdResolver:NormalizeSkillLineID(skillLineID or profIndex)
                if skillLineID then
                    lines[skillLineID] = {
                        skillLineID = skillLineID,
                        professionName = name or tostring(skillLineID),
                        rank = rank or 0,
                        maxRank = maxRank or 0,
                    }
                end
            end
        end
    end

    return lines
end

function Scanner:GetRecipeInfos(skillLineID)
    if not C_TradeSkillUI then
        return {}
    end

    local recipes = {}

    if type(C_TradeSkillUI.GetFilteredRecipeIDs) == "function" then
        local okIDs, recipeIDs = safeCall(C_TradeSkillUI.GetFilteredRecipeIDs, skillLineID)
        if okIDs and type(recipeIDs) == "table" then
            for _, recipeID in ipairs(recipeIDs) do
                local _, recipeInfo = safeCall(C_TradeSkillUI.GetRecipeInfo, recipeID)
                recipeInfo = recipeInfo or {}

                table.insert(recipes, {
                    recipeID = IdResolver:NormalizeRecipeID(recipeInfo) or IdResolver:NormalizeRecipeID(recipeID),
                    spellID = IdResolver:NormalizeSpellID(recipeInfo),
                    recipeName = recipeInfo.name or (C_TradeSkillUI.GetRecipeDisplayName and C_TradeSkillUI.GetRecipeDisplayName(recipeID)) or tostring(recipeID),
                    categoryID = recipeInfo.categoryID,
                    categoryName = recipeInfo.categoryName,
                    groupID = recipeInfo.groupID,
                    learned = recipeInfo.learned == true or recipeInfo.isLearned == true,
                    source = IdResolver:NormalizeSourceLinkage(recipeInfo),
                })
            end
        end
    end

    return recipes
end

function Scanner:BuildSnapshot(identity)
    local snapshot = {
        identity = identity,
        lastScanAt = time(),
        version = ProfCraftLib.DataStore:GetAddonVersion(),
        professions = {},
    }

    local lines = self:GetTradeSkillLines()

    for skillLineID, profession in pairs(lines) do
        local recipes = self:GetRecipeInfos(skillLineID)

        snapshot.professions[skillLineID] = {
            skillLineID = skillLineID,
            professionName = profession.professionName,
            rank = profession.rank,
            maxRank = profession.maxRank,
            recipes = recipes,
        }
    end

    return snapshot
end
