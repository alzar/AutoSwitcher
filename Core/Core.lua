local _, NS = ...
local AutoSwitcher = NS.AutoSwitcher
local L = NS.L

local eventFrame = CreateFrame("Frame")

local function TryHookEditModeExit()
    if AutoSwitcher.editModeHooked or not EditModeManagerFrame then
        return
    end

    if type(EditModeManagerFrame.ExitEditMode) ~= "function" then
        return
    end

    hooksecurefunc(EditModeManagerFrame, "ExitEditMode", function()
        AutoSwitcher:Debug(L["debug_edit_mode_exited_retry"])
        AutoSwitcher:ApplyPending("editmode_exit")
    end)

    AutoSwitcher.editModeHooked = true
    AutoSwitcher:Debug(L["debug_hooked_edit_mode_exit"])
end

function eventFrame:ADDON_LOADED(addonName)
    if addonName == "Blizzard_EditMode" then
        TryHookEditModeExit()
    end
end

function eventFrame:PLAYER_LOGIN()
    AutoSwitcher:InitDB()
    AutoSwitcher:EnsureAPIAvailable()
    AutoSwitcher:InitializeOptions()
    AutoSwitcher:InitializeSlashCommands()
    TryHookEditModeExit()
    AutoSwitcher:ScheduleEvaluate("player_login", 0.2)
end

function eventFrame:PLAYER_ENTERING_WORLD()
    AutoSwitcher:ScheduleEvaluate("player_entering_world_fast", 0.2)
    AutoSwitcher:ScheduleEvaluate("player_entering_world_slow", 1.0)
end

function eventFrame:ZONE_CHANGED_NEW_AREA()
    AutoSwitcher:ScheduleEvaluate("zone_changed_fast", 0.2)
    AutoSwitcher:ScheduleEvaluate("zone_changed_slow", 1.0)
end

function eventFrame:GROUP_ROSTER_UPDATE()
    AutoSwitcher:ScheduleEvaluate("group_roster_update", 0.2)
end

function eventFrame:PLAYER_SPECIALIZATION_CHANGED(unit)
    if unit ~= "player" then
        return
    end

    AutoSwitcher.currentSpecID = AutoSwitcher:GetCurrentSpecID()
    if AutoSwitcher:GetMode() == AutoSwitcher.MODES.SPEC_AWARE and AutoSwitcher.currentSpecID then
        AutoSwitcher:EnsureSpecMappings(AutoSwitcher.currentSpecID)
    end

    AutoSwitcher:ScheduleEvaluate("player_specialization_changed", 0.2)
end

function eventFrame:PLAYER_REGEN_ENABLED()
    if AutoSwitcher.pending then
        AutoSwitcher:ApplyPending("player_regen_enabled")
    end
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local handler = eventFrame[event]
    if handler then
        handler(eventFrame, ...)
    end
end)

eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
eventFrame:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
