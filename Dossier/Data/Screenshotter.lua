local _, ns = ...

local C = ns.constants
local U = ns.utils

local Screenshotter = {}

Screenshotter.refusedEvents = {}

-- Triggers this close together share one screenshot, e.g. a level-up that
-- also earns an achievement.
-- The game reports SCREENSHOT_SUCCEEDED a moment after Screenshot(); the
-- Biography claims the reason within this window.
local REASON_SECONDS = 10
local HIDE_UI_SHOT_DELAY = 0.1
local HIDE_UI_RESTORE_DELAY = 0.3

Screenshotter.TRIGGERS = {
    { key = "levelUp", delay = 5, default = true },
    { key = "death", delay = 1, default = true },
    { key = "achievement", delay = 3, default = true },
    { key = "boss", delay = 2, default = true },
    { key = "pvp", delay = 3, default = true },
    { key = "duel", delay = 1, default = true },
    { key = "collection", delay = 1, default = true },
    { key = "login", delay = 5, default = false },
    { key = "interval", delay = 0, default = false },
}

Screenshotter.OPTIONS = {
    { key = "hideUI", default = true },
    { key = "stamp", default = true },
    { key = "sound", default = true },
    { key = "chat", default = true },
}

Screenshotter.INTERVAL_MIN = C.SHOTS_INTERVAL_MIN
Screenshotter.INTERVAL_MAX = C.SHOTS_INTERVAL_MAX
Screenshotter.INTERVAL_DEFAULT = C.SHOTS_INTERVAL_DEFAULT

local SOUND_KITS = { "IG_MAINMENU_OPTION_CHECKBOX_ON", "U_CHAT_SCROLL_BUTTON" }

local TRIGGER_BY_KEY = {}

for _, trigger in ipairs(Screenshotter.TRIGGERS) do
    TRIGGER_BY_KEY[trigger.key] = trigger
end

local lastShotAt = nil
local pendingReason = nil
local pendingReasonAt = nil
local stampFrame = nil
local listeners = {}

local function IsSecret(value)
    return type(issecretvalue) == "function" and issecretvalue(value) == true
end

local function Read(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end

    local ok, value = pcall(fn, ...)

    if not ok or IsSecret(value) then
        return nil
    end

    return value
end

local function Clock()
    return Read(GetTime) or Read(time) or 0
end

local function After(seconds, callback)
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(seconds, callback)
    else
        callback()
    end
end

local function SafeName(value)
    if IsSecret(value) or not U.IsNonEmptyString(value) then
        return nil
    end

    return U.Trim(value)
end

function Screenshotter.FillDefaults(settings)
    if type(settings) ~= "table" then
        return settings
    end

    if settings.enabled == nil then
        settings.enabled = true
    end

    settings.triggers = type(settings.triggers) == "table" and settings.triggers or {}
    settings.options = type(settings.options) == "table" and settings.options or {}

    for _, trigger in ipairs(Screenshotter.TRIGGERS) do
        if settings.triggers[trigger.key] == nil then
            settings.triggers[trigger.key] = trigger.default
        end
    end

    for _, option in ipairs(Screenshotter.OPTIONS) do
        if settings.options[option.key] == nil then
            settings.options[option.key] = option.default
        end
    end

    if tonumber(settings.interval) == nil then
        settings.interval = Screenshotter.INTERVAL_DEFAULT
    end

    return settings
end

local function GetSettings()
    local db = ns.state and ns.state.db

    if type(db) ~= "table" then
        return nil
    end

    if type(db.screenshotter) ~= "table" then
        db.screenshotter = {}
    end

    return Screenshotter.FillDefaults(db.screenshotter)
end

local function Notify()
    for _, callback in ipairs(listeners) do
        pcall(callback)
    end
end

function Screenshotter:OnChanged(callback)
    if type(callback) == "function" then
        table.insert(listeners, callback)
    end
end

function Screenshotter:IsMementoLoaded()
    local isLoaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    return Read(isLoaded, "Memento") == true
end

function Screenshotter:IsEnabled()
    return false
end

function Screenshotter:IsPaused()
    return self:IsMementoLoaded()
end

function Screenshotter:IsActive()
    return ns:IsFeatureOn("screenshots") and self:IsEnabled() and not self:IsPaused()
end

function Screenshotter:IsTriggerOn(key)
    local settings = GetSettings()
    return settings ~= nil and settings.triggers[key] == true
end

function Screenshotter:IsOptionOn(key)
    local settings = GetSettings()
    return settings ~= nil and settings.options[key] == true
end

function Screenshotter:GetInterval()
    local settings = GetSettings()
    local minutes = settings and tonumber(settings.interval) or Screenshotter.INTERVAL_DEFAULT

    return math.max(Screenshotter.INTERVAL_MIN, math.min(Screenshotter.INTERVAL_MAX, math.floor(minutes)))
end

function Screenshotter:SetEnabled()
    Notify()
end

function Screenshotter:SetTrigger()
    Notify()
end

function Screenshotter:SetOption(key, enabled)
    local settings = GetSettings()

    if settings and settings.options[key] ~= nil then
        settings.options[key] = enabled == true
        Notify()
    end
end

function Screenshotter:SetInterval(minutes)
    local settings = GetSettings()

    if settings then
        settings.interval = math.max(Screenshotter.INTERVAL_MIN, math.min(Screenshotter.INTERVAL_MAX, math.floor(tonumber(minutes) or Screenshotter.INTERVAL_DEFAULT)))
        self:RefreshInterval()
        Notify()
    end
end

function Screenshotter.StampText()
    local name = SafeName(Read(UnitName, "player")) or "Unknown"
    local realm = SafeName(Read(GetRealmName))
    local level = Read(UnitLevel, "player")
    local parts = { realm and (name .. " " .. realm) or name }

    if tonumber(level) then
        table.insert(parts, "level " .. level)
    end

    table.insert(parts, Read(date, "%Y-%m-%d %H:%M") or "")

    return table.concat(parts, ", ")
end

-- Parented to nothing so it stays visible while UIParent is hidden.
local function ShowStamp()
    local Theme = ns.Theme

    if not Theme then
        return
    end

    if not stampFrame then
        stampFrame = Theme.CreatePanel(nil, "dark", "border")
        stampFrame:SetSize(300, 24)
        stampFrame:SetPoint("BOTTOM", 0, 60)
        stampFrame:SetFrameStrata("TOOLTIP")

        local text = Theme.CreateText(stampFrame, "GameFontHighlightSmall", "text")
        text:SetPoint("CENTER", 0, 0)
        text:SetJustifyH("CENTER")
        stampFrame.text = text
    end

    stampFrame.text:SetText(Screenshotter.StampText())
    stampFrame:SetWidth(math.max(160, (stampFrame.text:GetStringWidth() or 0) + 24))
    stampFrame:Show()
end

local function HideStamp()
    if stampFrame then
        stampFrame:Hide()
    end
end

local function PlayShutter()
    if type(PlaySound) ~= "function" or type(SOUNDKIT) ~= "table" then
        return
    end

    for _, name in ipairs(SOUND_KITS) do
        if SOUNDKIT[name] and pcall(PlaySound, SOUNDKIT[name]) then
            return
        end
    end
end

local function PrintShot(reason)
    if not DEFAULT_CHAT_FRAME or type(DEFAULT_CHAT_FRAME.AddMessage) ~= "function" then
        return
    end

    local accent = ns.Theme and ns.Theme.ColorCode("accent") or ""
    pcall(DEFAULT_CHAT_FRAME.AddMessage, DEFAULT_CHAT_FRAME, string.format(C.TEXT.SHOTS_CHAT, accent, reason))
end

local function Snap()
    pcall(Screenshot)

    if Screenshotter:IsOptionOn("sound") then
        PlayShutter()
    end
end

local function RestoreInterface()
    if UIParent and type(UIParent.Show) == "function" then
        pcall(UIParent.Show, UIParent)
    end

    HideStamp()
end

local function Capture(reason)
    reason = U.IsNonEmptyString(reason) and reason or C.TEXT.SHOTS_REASON_MANUAL
    lastShotAt = Clock()
    pendingReason = reason
    pendingReasonAt = lastShotAt
    Screenshotter.lastReason = reason

    if Screenshotter:IsOptionOn("chat") then
        PrintShot(reason)
    end

    local canHide = Screenshotter:IsOptionOn("hideUI")
        and UIParent
        and not Read(InCombatLockdown)

    if not canHide then
        Snap()
        return
    end

    local ok = pcall(function()
        UIParent:Hide()

        if Screenshotter:IsOptionOn("stamp") then
            ShowStamp()
        end
    end)

    if not ok then
        RestoreInterface()
        Snap()
        return
    end

    After(HIDE_UI_SHOT_DELAY, Snap)
    After(HIDE_UI_RESTORE_DELAY, RestoreInterface)
end

function Screenshotter:TakeNow(reason)
    Capture(reason)
end

-- Returns the reason for the screenshot the game just saved, once.
function Screenshotter:ConsumeReason()
    if not pendingReason or Clock() - (pendingReasonAt or 0) > REASON_SECONDS then
        pendingReason = nil
        return nil
    end

    local reason = pendingReason
    pendingReason = nil

    return reason
end

-- Manual capture is available from the UI. No automatic event or timer invokes it.
function Screenshotter:RefreshInterval() end

ns:RegisterModule("Data.Screenshotter", Screenshotter)

ns.Data = ns.Data or {}
ns.Data.Screenshotter = Screenshotter
