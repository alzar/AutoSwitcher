local _, NS = ...
local AutoSwitcher = NS.AutoSwitcher
local L = NS.L

local function GetLayoutsData()
    if not (C_EditMode and type(C_EditMode.GetLayouts) == "function") then
        return nil
    end

    local ok, data = pcall(C_EditMode.GetLayouts)
    if not ok or type(data) ~= "table" then
        return nil
    end

    return data
end

local function BuildAvailableLayouts(data)
    local layouts = {}
    local rawLayouts = data.layouts

    if type(rawLayouts) ~= "table" then
        rawLayouts = data
    end

    for layoutID = 1, AutoSwitcher.DEFAULT_LAYOUT_OFFSET do
        layouts[#layouts + 1] = {
            builtin = true,
            layoutID = layoutID,
            layoutName = string.format(L["default_layout_number"], layoutID),
        }
    end

    if type(rawLayouts) ~= "table" then
        return layouts
    end

    for customIndex, layoutInfo in ipairs(rawLayouts) do
        local layoutName = layoutInfo.layoutName or layoutInfo.name or string.format(L["layout_number"], customIndex)
        layouts[#layouts + 1] = {
            customIndex = customIndex,
            layoutID = AutoSwitcher.DEFAULT_LAYOUT_OFFSET + customIndex,
            layoutName = layoutName,
            layoutInfo = layoutInfo,
        }
    end

    table.sort(layouts, function(left, right)
        return string.lower(left.layoutName) < string.lower(right.layoutName)
    end)

    return layouts
end

local function FindLayoutByID(layouts, layoutID)
    if not layoutID then
        return nil
    end

    for _, layout in ipairs(layouts) do
        if layout.layoutID == layoutID then
            return layout
        end
    end

    return nil
end

local function FindLayoutsByName(layouts, layoutName)
    local matches = {}
    if not layoutName or layoutName == "" then
        return matches
    end

    for _, layout in ipairs(layouts) do
        if layout.layoutName == layoutName then
            matches[#matches + 1] = layout
        end
    end

    return matches
end

local function GetMissingWarningKey(bucket, mode, specID)
    if mode == AutoSwitcher.MODES.SPEC_AWARE then
        return string.format("%s:%s:%s", mode, tostring(specID or 0), bucket)
    end

    return string.format("%s:%s", mode or AutoSwitcher.MODES.SPEC_UNAWARE, bucket)
end

function AutoSwitcher:GetAvailableLayouts()
    local data = GetLayoutsData()
    if not data then
        return {}
    end

    return BuildAvailableLayouts(data)
end

function AutoSwitcher:GetActiveLayoutID()
    local data = GetLayoutsData()
    if not data then
        return nil
    end

    return data.activeLayout
end

function AutoSwitcher:GetActiveLayoutName()
    local activeLayoutID = self:GetActiveLayoutID()
    if not activeLayoutID then
        return nil
    end

    local layout = FindLayoutByID(self:GetAvailableLayouts(), activeLayoutID)
    return layout and layout.layoutName or nil
end

function AutoSwitcher:IsEditModeActive()
    if not EditModeManagerFrame then
        return false
    end

    if type(EditModeManagerFrame.IsEditModeActive) == "function" then
        return EditModeManagerFrame:IsEditModeActive()
    end

    if EditModeManagerFrame.editModeActive ~= nil then
        return EditModeManagerFrame.editModeActive
    end

    return false
end

function AutoSwitcher:EnsureAPIAvailable()
    if C_EditMode and type(C_EditMode.GetLayouts) == "function" and type(C_EditMode.SetActiveLayout) == "function" then
        return true
    end

    if self.db then
        self.db.enabled = false
    end

    if not self.apiUnavailableNotified then
        self.apiUnavailableNotified = true
        self:Print(L["error_edit_mode_api_unavailable"])
    end

    return false
end

function AutoSwitcher:CanApplyLayout()
    if not self.db or not self.db.enabled then
        return false, "disabled"
    end

    if not self:EnsureAPIAvailable() then
        return false, "api_unavailable"
    end

    if InCombatLockdown() then
        return false, "combat"
    end

    if self:IsEditModeActive() then
        return false, "edit_mode_active"
    end

    return true, nil
end

local function ClearMissingWarning(bucket, mode, specID)
    if AutoSwitcher.db and AutoSwitcher.db.missingLayoutWarnings then
        AutoSwitcher.db.missingLayoutWarnings[GetMissingWarningKey(bucket, mode, specID)] = nil
    end
end

function AutoSwitcher:WarnMissingLayout(bucket, mapping, errorCode, mode, specID)
    if not self.db then
        return
    end

    local warningKey = GetMissingWarningKey(bucket, mode, specID)
    self.db.missingLayoutWarnings = self.db.missingLayoutWarnings or {}
    if self.db.missingLayoutWarnings[warningKey] then
        return
    end

    self.db.missingLayoutWarnings[warningKey] = true

    local contextText = self:GetContextLabel(mode, specID)
    local message
    if errorCode == "ambiguous_name" then
        message = string.format(L["warning_mapping_ambiguous"], self:GetBucketLabel(bucket), contextText, mapping.layoutName or L["label_unknown"])
    else
        message = string.format(L["warning_mapping_missing"], self:GetBucketLabel(bucket), contextText, mapping.layoutName or mapping.layoutID or L["label_unknown"])
    end

    self:Print(message)
end

function AutoSwitcher:ResolveMappedLayout(bucket, mode, specID)
    local normalizedBucket = self:NormalizeBucket(bucket)
    local effectiveMode = mode or self:GetMode()
    local effectiveSpecID = specID

    if effectiveMode == self.MODES.SPEC_AWARE and not effectiveSpecID then
        effectiveSpecID = self:GetCurrentSpecID()
    end

    local mapping = self:GetStoredMapping(normalizedBucket, effectiveMode, effectiveSpecID)
    if type(mapping) ~= "table" or (not mapping.layoutID and not mapping.layoutName) then
        return nil, "unmapped"
    end

    local layouts = self:GetAvailableLayouts()
    local byID = FindLayoutByID(layouts, mapping.layoutID)
    if byID and (not mapping.layoutName or byID.layoutName == mapping.layoutName) then
        mapping.layoutName = byID.layoutName
        ClearMissingWarning(normalizedBucket, effectiveMode, effectiveSpecID)
        return byID
    end

    local byName = FindLayoutsByName(layouts, mapping.layoutName)
    if #byName == 1 then
        mapping.layoutID = byName[1].layoutID
        mapping.layoutName = byName[1].layoutName
        ClearMissingWarning(normalizedBucket, effectiveMode, effectiveSpecID)
        self:Debug(string.format(L["debug_repaired_mapping"], normalizedBucket, self:GetContextLabel(effectiveMode, effectiveSpecID), byName[1].layoutID))
        return byName[1]
    end

    if #byName > 1 then
        self:WarnMissingLayout(normalizedBucket, mapping, "ambiguous_name", effectiveMode, effectiveSpecID)
        return nil, "ambiguous_name"
    end

    self:WarnMissingLayout(normalizedBucket, mapping, "missing_layout", effectiveMode, effectiveSpecID)
    return nil, "missing_layout"
end

function AutoSwitcher:ApplyLayoutForBucket(bucket, reason, force)
    if not self.db or not self.db.enabled then
        return false
    end

    local normalizedBucket = self:NormalizeBucket(bucket)
    local mode, specID = self:GetActiveContext()
    if mode == self.MODES.SPEC_AWARE and not specID then
        self:Debug(L["debug_no_active_spec_per_spec"])
        return false
    end

    local layoutInfo, errorCode = self:ResolveMappedLayout(normalizedBucket, mode, specID)
    if not layoutInfo then
        if errorCode ~= "unmapped" then
            self:Debug(string.format(L["debug_no_valid_layout"], normalizedBucket, self:GetContextLabel(mode, specID)))
        end

        if self.pending and self.pending.bucket == normalizedBucket and self.pending.mode == mode and self.pending.specID == specID then
            self.pending = nil
        end

        return false
    end

    local lastApplied = self.db.lastApplied or {}
    if not force and lastApplied.mode == mode and lastApplied.specID == specID and lastApplied.bucket == normalizedBucket and lastApplied.layoutID == layoutInfo.layoutID then
        self:Debug(string.format(L["debug_skip_redundant_apply"], normalizedBucket, self:GetContextLabel(mode, specID)))
        return true
    end

    local canApply, blockedReason = self:CanApplyLayout()
    if not canApply then
        if blockedReason == "api_unavailable" or blockedReason == "disabled" then
            return false
        end

        self.pending = {
            bucket = normalizedBucket,
            mode = mode,
            specID = specID,
            layoutID = layoutInfo.layoutID,
            layoutName = layoutInfo.layoutName,
            reason = reason,
        }
        self:Debug(string.format(L["debug_queued_pending_switch"], normalizedBucket, blockedReason or "unknown"))
        return false
    end

    local ok, result = pcall(C_EditMode.SetActiveLayout, layoutInfo.layoutID)
    if not ok or result == false then
        self.pending = {
            bucket = normalizedBucket,
            mode = mode,
            specID = specID,
            layoutID = layoutInfo.layoutID,
            layoutName = layoutInfo.layoutName,
            reason = reason,
        }
        self:Debug(string.format(L["debug_set_active_layout_failed"], normalizedBucket, tostring(result)))
        return false
    end

    self.db.lastApplied.mode = mode
    self.db.lastApplied.specID = specID
    self.db.lastApplied.bucket = normalizedBucket
    self.db.lastApplied.layoutID = layoutInfo.layoutID
    self.db.lastApplied.layoutName = layoutInfo.layoutName
    self.pending = nil

    if self.db.showNotifications then
        local contextSuffix = mode == self.MODES.SPEC_AWARE and (" (" .. self:GetContextLabel(mode, specID) .. ")") or ""
        self:Print(string.format(L["notification_applied_layout"], layoutInfo.layoutName, self:GetBucketLabel(normalizedBucket), contextSuffix))
    end

    self:Debug(string.format(L["debug_applied_layout"], layoutInfo.layoutName, layoutInfo.layoutID, normalizedBucket, reason or "unknown"))
    return true
end
