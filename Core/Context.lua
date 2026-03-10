local _, NS = ...
local AutoSwitcher = NS.AutoSwitcher
local L = NS.L

function AutoSwitcher:GetAvailableSpecs()
    local specs = {}
    if type(GetNumSpecializations) ~= "function" or type(GetSpecializationInfo) ~= "function" then
        return specs
    end

    local numSpecializations = GetNumSpecializations() or 0
    for index = 1, numSpecializations do
        local specID, name, _, icon, _, role = GetSpecializationInfo(index)
        if specID then
            specs[#specs + 1] = {
                index = index,
                specID = specID,
                name = name,
                icon = icon,
                role = role,
            }
        end
    end

    return specs
end

function AutoSwitcher:GetCurrentSpecID()
    if type(GetSpecialization) ~= "function" or type(GetSpecializationInfo) ~= "function" then
        return nil
    end

    local currentSpecIndex = GetSpecialization()
    if not currentSpecIndex then
        return nil
    end

    local specID = GetSpecializationInfo(currentSpecIndex)
    return specID
end

function AutoSwitcher:GetSpecName(specID)
    if not specID then
        return L["label_unknown"]
    end

    for _, specInfo in ipairs(self:GetAvailableSpecs()) do
        if specInfo.specID == specID then
            return specInfo.name
        end
    end

    return string.format(L["spec_number"], specID)
end

function AutoSwitcher:GetInstanceProbeInfo()
    local isInInstance, instanceTypeFromIsInInstance = IsInInstance()
    local name, instanceType, difficultyID, difficultyName, maxPlayers, dynamicDifficulty, isDynamic, instanceMapID, instanceGroupSize, lfgDungeonID = GetInstanceInfo()

    return {
        isInInstance = isInInstance,
        instanceTypeFromIsInInstance = instanceTypeFromIsInInstance,
        name = name,
        instanceType = instanceType,
        difficultyID = difficultyID,
        difficultyName = difficultyName,
        maxPlayers = maxPlayers,
        dynamicDifficulty = dynamicDifficulty,
        isDynamic = isDynamic,
        instanceMapID = instanceMapID,
        instanceGroupSize = instanceGroupSize,
        lfgDungeonID = lfgDungeonID,
        isDelve = difficultyID == 208,
    }
end

function AutoSwitcher:GetCurrentBucket()
    local difficultyID = select(3, GetInstanceInfo())
    if difficultyID == 208 then
        return "delve"
    end

    local isInInstance, instanceType = IsInInstance()
    if not isInInstance then
        return "default"
    end

    if instanceType == "arena" then
        return "arena"
    end

    if instanceType == "pvp" then
        return "battleground"
    end

    if instanceType == "raid" then
        return "raid"
    end

    if instanceType == "party" then
        return "dungeon"
    end

    return "default"
end
