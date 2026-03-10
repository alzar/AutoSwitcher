local _, NS = ...
local AutoSwitcher = NS.AutoSwitcher
local L = NS.L

local function PrintStatus()
    local mode, specID = AutoSwitcher:GetActiveContext()
    local bucket = AutoSwitcher.currentBucket or AutoSwitcher:GetCurrentBucket()
    local mappedText = L["label_none"]
    local activeText = AutoSwitcher:GetActiveLayoutName() or L["label_unknown"]
    local pendingText = L["label_none"]
    local contextText = AutoSwitcher:GetContextLabel(mode, specID)

    local mapping = AutoSwitcher:GetStoredMapping(bucket, mode, specID)
    if mapping then
        mappedText = mapping.layoutName or tostring(mapping.layoutID)
    end

    if AutoSwitcher.pending then
        pendingText = string.format(
            "%s for %s (%s)",
            AutoSwitcher.pending.layoutName or AutoSwitcher.pending.layoutID or L["label_unknown"],
            AutoSwitcher:GetBucketLabel(AutoSwitcher.pending.bucket),
            AutoSwitcher:GetContextLabel(AutoSwitcher.pending.mode, AutoSwitcher.pending.specID)
        )
    end

    AutoSwitcher:Print(string.format(
        L["slash_status_summary"],
        AutoSwitcher:GetModeLabel(mode),
        contextText,
        AutoSwitcher:GetBucketLabel(bucket),
        mappedText,
        activeText,
        pendingText
    ))
end

local function PrintInstanceProbe()
    local info = AutoSwitcher:GetInstanceProbeInfo()

    AutoSwitcher:Print(string.format(
        L["slash_probe_instance"],
        tostring(info.isInInstance),
        tostring(info.instanceTypeFromIsInInstance),
        tostring(info.instanceType),
        tostring(info.difficultyID),
        tostring(info.difficultyName)
    ))

    AutoSwitcher:Print(string.format(
        L["slash_probe_details"],
        tostring(info.name),
        tostring(info.instanceMapID),
        tostring(info.instanceGroupSize),
        tostring(info.lfgDungeonID),
        tostring(info.isDelve)
    ))
end

function AutoSwitcher:InitializeSlashCommands()
    if self.slashCommandsInitialized then
        return
    end

    SLASH_AUTOSWITCHER1 = "/autoswitch"
    SLASH_AUTOSWITCHER2 = "/as"
    SlashCmdList.AUTOSWITCHER = function(message)
        local command = string.lower(strtrim(message or ""))

        if command == "" then
            AutoSwitcher:OpenSettings()
            return
        elseif command == "apply" then
            AutoSwitcher:Evaluate("slash_apply", true)
            return
        elseif command == "status" then
            PrintStatus()
            return
        elseif command == "probe" or command == "delve" then
            PrintInstanceProbe()
            return
        elseif command == "debug" then
            AutoSwitcher.db.debug = not AutoSwitcher.db.debug
            AutoSwitcher:Print(string.format(L["slash_debug_logging"], AutoSwitcher.db.debug and L["state_enabled"] or L["state_disabled"]))
            AutoSwitcher:NotifyOptionsChanged()
            return
        end

        AutoSwitcher:Print(L["slash_help"])
    end

    self.slashCommandsInitialized = true
end
