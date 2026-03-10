local ADDON_NAME, NS = ...

local AutoSwitcher = {}
NS.AutoSwitcher = AutoSwitcher
_G.AutoSwitcher = AutoSwitcher
NS.L = NS.L or {}
local L = NS.L

local function GetAddonVersion()
    if C_AddOns and type(C_AddOns.GetAddOnMetadata) == "function" then
        return C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version")
    end

    return nil
end

AutoSwitcher.NAME = ADDON_NAME
AutoSwitcher.DISPLAY_NAME = ADDON_NAME
AutoSwitcher.VERSION = GetAddonVersion() or "0.0.0"
AutoSwitcher.DEFAULT_LAYOUT_OFFSET = 2 -- Blizzard's built-in defaults are not returned by GetLayouts().
AutoSwitcher.MODES = {
    SPEC_UNAWARE = "spec_unaware",
    SPEC_AWARE = "spec_aware",
}
AutoSwitcher.BUCKETS = { "default", "dungeon", "raid", "arena", "battleground", "delve" }
AutoSwitcher.BUCKET_LABELS = {
    default = "bucket_default",
    dungeon = "bucket_dungeon",
    raid = "bucket_raid",
    arena = "bucket_arena",
    battleground = "bucket_battleground",
    delve = "bucket_delve",
}
AutoSwitcher.DEFAULT_DB = {
    version = 2,
    enabled = true,
    mode = "spec_unaware",
    showNotifications = true,
    debug = false,
    mappings = {},
    specMappings = {},
    lastApplied = {
        mode = nil,
        specID = nil,
        bucket = nil,
        layoutID = nil,
        layoutName = nil,
    },
    missingLayoutWarnings = {},
}

local function CopyDefaults(defaults, target)
    if type(defaults) ~= "table" then
        return defaults
    end

    if type(target) ~= "table" then
        target = {}
    end

    for key, value in pairs(defaults) do
        if type(value) == "table" then
            target[key] = CopyDefaults(value, target[key])
        elseif target[key] == nil then
            target[key] = value
        end
    end

    return target
end

local function SafeCancelTimer(timer)
    if timer and type(timer.Cancel) == "function" then
        timer:Cancel()
    end
end

local function NormalizeBucketKey(bucket)
    if bucket == "world" then
        return "default"
    end

    return bucket
end

local function NormalizeMappingsTable(mappings)
    if type(mappings) ~= "table" then
        return {}
    end

    if mappings.world ~= nil and mappings.default == nil then
        mappings.default = mappings.world
    end

    mappings.world = nil
    return mappings
end

function AutoSwitcher:Print(message)
    local formatted = string.format("|cff33ff99%s|r: %s", self.DISPLAY_NAME, tostring(message))
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(formatted)
    else
        print(formatted)
    end
end

function AutoSwitcher:Debug(message)
    if self.db and self.db.debug then
        self:Print("|cff999999" .. tostring(message) .. "|r")
    end
end

function AutoSwitcher:NormalizeBucket(bucket)
    return NormalizeBucketKey(bucket)
end

function AutoSwitcher:GetBucketLabel(bucket)
    local labelKey = self.BUCKET_LABELS[self:NormalizeBucket(bucket)]
    if labelKey then
        return L[labelKey]
    end

    return bucket or L["label_unknown"]
end

function AutoSwitcher:GetMode()
    if self.db and self.db.mode == self.MODES.SPEC_AWARE then
        return self.MODES.SPEC_AWARE
    end

    return self.MODES.SPEC_UNAWARE
end

function AutoSwitcher:GetModeLabel(mode)
    if (mode or self:GetMode()) == self.MODES.SPEC_AWARE then
        return L["mode_per_spec"]
    end

    return L["mode_character_wide"]
end

function AutoSwitcher:GetContextLabel(mode, specID)
    local effectiveMode = mode or self:GetMode()
    if effectiveMode == self.MODES.SPEC_AWARE then
        return self:GetSpecName(specID or self:GetCurrentSpecID())
    end

    return L["mode_character_wide"]
end

function AutoSwitcher:GetMappingsForContext(mode, specID, create)
    if not self.db then
        return nil
    end

    local effectiveMode = mode or self:GetMode()
    if effectiveMode == self.MODES.SPEC_AWARE then
        if not specID then
            return nil
        end

        self.db.specMappings = type(self.db.specMappings) == "table" and self.db.specMappings or {}

        local mappings = self.db.specMappings[specID]
        if create and type(mappings) ~= "table" then
            mappings = {}
            self.db.specMappings[specID] = mappings
        end

        if type(mappings) == "table" then
            NormalizeMappingsTable(mappings)
        end

        return mappings
    end

    if create and type(self.db.mappings) ~= "table" then
        self.db.mappings = {}
    end

    if type(self.db.mappings) == "table" then
        NormalizeMappingsTable(self.db.mappings)
    end

    return self.db.mappings
end

function AutoSwitcher:GetStoredMapping(bucket, mode, specID)
    local mappings = self:GetMappingsForContext(mode, specID, false)
    if not mappings then
        return nil
    end

    return mappings[self:NormalizeBucket(bucket)]
end

function AutoSwitcher:SetStoredMapping(bucket, mapping, mode, specID)
    local mappings = self:GetMappingsForContext(mode, specID, true)
    if not mappings then
        return false
    end

    mappings[self:NormalizeBucket(bucket)] = mapping
    return true
end

function AutoSwitcher:GetActiveContext()
    local mode = self:GetMode()
    local specID = nil

    if mode == self.MODES.SPEC_AWARE then
        specID = self:GetCurrentSpecID()
    end

    return mode, specID
end

function AutoSwitcher:GetActiveLayoutMapping()
    local layoutID = self:GetActiveLayoutID()
    if not layoutID then
        return nil
    end

    return {
        layoutID = layoutID,
        layoutName = self:GetActiveLayoutName() or string.format(L["layout_number"], layoutID),
    }
end

function AutoSwitcher:SeedDefaultMapping(mappings)
    if type(mappings) ~= "table" then
        return false
    end

    if mappings.default then
        return false
    end

    local mapping = self:GetActiveLayoutMapping()
    if not mapping then
        return false
    end

    mappings.default = {
        layoutID = mapping.layoutID,
        layoutName = mapping.layoutName,
    }
    return true
end

function AutoSwitcher:EnsureSpecMappings(specID)
    if not specID then
        return nil
    end

    local mappings = self:GetMappingsForContext(self.MODES.SPEC_AWARE, specID, true)
    if mappings and next(mappings) == nil then
        self:SeedDefaultMapping(mappings)
    end

    return mappings
end

function AutoSwitcher:SetMode(mode)
    if not self.db then
        return false
    end

    local targetMode = mode == self.MODES.SPEC_AWARE and self.MODES.SPEC_AWARE or self.MODES.SPEC_UNAWARE
    if targetMode == self.db.mode then
        return true
    end

    if targetMode == self.MODES.SPEC_AWARE then
        local specID = self:GetCurrentSpecID()
        if not specID then
            self:Print(L["error_no_spec_per_spec_layouts"])
            return false
        end

        self:EnsureSpecMappings(specID)
        self.selectedSpecID = specID
    end

    self.db.mode = targetMode
    self.pending = nil
    return true
end

function AutoSwitcher:InitDB()
    local isNewDB = type(AutoSwitcherDB) ~= "table"

    AutoSwitcherDB = CopyDefaults(self.DEFAULT_DB, AutoSwitcherDB)
    AutoSwitcherDB.version = 2
    AutoSwitcherDB.mode = AutoSwitcherDB.mode == self.MODES.SPEC_AWARE and self.MODES.SPEC_AWARE or self.MODES.SPEC_UNAWARE
    AutoSwitcherDB.mappings = NormalizeMappingsTable(AutoSwitcherDB.mappings)
    AutoSwitcherDB.specMappings = type(AutoSwitcherDB.specMappings) == "table" and AutoSwitcherDB.specMappings or {}
    AutoSwitcherDB.lastApplied = CopyDefaults(self.DEFAULT_DB.lastApplied, AutoSwitcherDB.lastApplied)
    AutoSwitcherDB.lastApplied.bucket = NormalizeBucketKey(AutoSwitcherDB.lastApplied.bucket)
    AutoSwitcherDB.missingLayoutWarnings = {}

    for specID, mappings in pairs(AutoSwitcherDB.specMappings) do
        AutoSwitcherDB.specMappings[specID] = NormalizeMappingsTable(mappings)
    end

    self.db = AutoSwitcherDB
    self.selectedSpecID = self:GetCurrentSpecID()

    if isNewDB then
        self:SeedDefaultMapping(self.db.mappings)
    end
end

function AutoSwitcher:NotifyOptionsChanged()
    if self.optionsPanel and self.optionsPanel.Refresh then
        self.optionsPanel:Refresh()
    end
end

function AutoSwitcher:ScheduleEvaluate(reason, delay)
    self.scheduledEvaluations = self.scheduledEvaluations or {}

    local safeReason = reason or "unknown"
    local safeDelay = tonumber(delay) or 0
    local key = string.format("%s:%.1f", safeReason, safeDelay)

    SafeCancelTimer(self.scheduledEvaluations[key])

    self.scheduledEvaluations[key] = C_Timer.NewTimer(safeDelay, function()
        self.scheduledEvaluations[key] = nil
        self:Evaluate(safeReason)
    end)

    self:Debug(string.format(L["debug_scheduled_evaluation"], safeReason, safeDelay))
end

function AutoSwitcher:Evaluate(reason, force)
    if not self.db then
        return false
    end

    local bucket = self:GetCurrentBucket()
    if not bucket then
        self:Debug(L["debug_evaluate_skipped_no_bucket"])
        return false
    end

    local mode, specID = self:GetActiveContext()
    self.currentBucket = bucket
    self.currentMode = mode
    self.currentSpecID = specID
    self:Debug(string.format(L["debug_resolved_bucket"], bucket, reason or "unknown"))
    local applied = self:ApplyLayoutForBucket(bucket, reason or "evaluate", force)
    self:NotifyOptionsChanged()
    return applied
end

function AutoSwitcher:ApplyPending(reason)
    if not self.pending then
        return false
    end

    local pending = self.pending
    self:Debug(string.format(L["debug_retrying_pending_layout"], pending.layoutName or pending.layoutID or "unknown", pending.bucket or "unknown"))
    local applied = self:ApplyLayoutForBucket(pending.bucket, reason or pending.reason or "pending", true)
    self:NotifyOptionsChanged()
    return applied
end

function AutoSwitcher:OpenSettings()
    if not (Settings and self.settingsCategory) then
        self:Print(L["error_settings_unavailable"])
        return
    end

    Settings.OpenToCategory(self.settingsCategory:GetID())
end
