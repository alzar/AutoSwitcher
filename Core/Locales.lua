local _, NS = ...

local locale = GetLocale()
local L = NS.L or {}

NS.L = L
NS.locale = locale
NS.localeBase = "enUS"

local function ApplyTranslations(translations)
    if type(translations) ~= "table" then
        return
    end

    for key, value in pairs(translations) do
        L[key] = value
    end
end

function NS.RegisterLocale(localeName, translations)
    if type(localeName) ~= "string" or type(translations) ~= "table" then
        return
    end

    if localeName == NS.localeBase then
        ApplyTranslations(translations)
    end

    if localeName == locale then
        ApplyTranslations(translations)
    end

    if NS.AutoSwitcher and L["addon_name"] then
        NS.AutoSwitcher.DISPLAY_NAME = L["addon_name"]
    end
end

setmetatable(L, {
    __index = function(_, key)
        return key
    end,
})
