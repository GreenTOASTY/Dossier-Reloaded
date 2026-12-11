local _, ns = ...

-- Reload of the interface by the player's own click (wish 11.12.2026: no typing of /reload).
-- A plain add-on click cannot reload (measurement V2: ReloadUI from an OnClick did nothing), but a
-- secure action button running the macro "/reload" does exactly what the player could put on an
-- action bar: one click of the player, one reload. Nothing runs by itself.
-- The button is parented to UIParent and only anchored to its host window while that is visible
-- out of combat; at the start of combat it is hidden and unanchored, so the host stays a normal
-- window that may open, move and close in combat.
local R = {}
ns.ReloadButton = R
R.MACRO = "/reload"

local buttons = {}
local overlays = setmetatable({}, {__mode = "k"})

local function lockdown()
    return type(InCombatLockdown) == "function" and InCombatLockdown() and true or false
end

local function detach(button)
    button:Hide()
    button:ClearAllPoints()
end

local function place(button)
    if lockdown() or not button.wanted or not button.host:IsVisible() then return false end
    button:ClearAllPoints()
    button:SetPoint(unpack(button.anchor))
    button:SetFrameStrata(button.host:GetFrameStrata())
    button:SetFrameLevel(button.host:GetFrameLevel() + 20)
    button:Show()
    return true
end

local watcher
local function watch()
    if watcher or type(CreateFrame) ~= "function" then return end
    watcher = CreateFrame("Frame")
    watcher:RegisterEvent("PLAYER_REGEN_DISABLED")
    watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
    watcher:SetScript("OnEvent", function(_, event)
        for _, button in ipairs(buttons) do
            if event == "PLAYER_REGEN_DISABLED" then detach(button) else place(button) end
        end
    end)
end

-- Creates the button for `host` (nil in combat or without client support); `preClick` runs before
-- the reload, e.g. to store an export order first. anchor = SetPoint arguments relative to host.
function R.Create(host, label, width, height, style, preClick)
    if lockdown() or not ns.Theme or type(CreateFrame) ~= "function" then return nil end
    local ok, button = pcall(ns.Theme.CreateButton, UIParent, label, width, height, style, nil,
        "SecureActionButtonTemplate")
    if not ok or not button or type(button.SetAttribute) ~= "function" then return nil end
    button:RegisterForClicks("AnyUp", "AnyDown")
    button:SetAttribute("type", "macro")
    button:SetAttribute("macrotext", R.MACRO)
    button.host, button.wanted = host, false
    button:Hide()
    if preClick then
        -- registered for up and down (client setting ActionButtonUseKeyDown): run once per click
        local last = -1
        button:SetScript("PreClick", function(self)
            local now = type(GetTime) == "function" and GetTime() or 0
            if now - last > 0.5 then last = now; pcall(preClick, self) end
        end)
    end
    host:HookScript("OnHide", function() if not lockdown() then detach(button) end end)
    host:HookScript("OnShow", function() place(button) end)
    buttons[#buttons + 1] = button
    watch()
    return button
end

-- Shows the button at anchor (SetPoint arguments, relative frame = host); false in combat.
function R.Show(button, ...)
    if not button then return false end
    button.anchor = {...}
    button.wanted = true
    return place(button)
end

function R.Hide(button)
    if not button then return end
    button.wanted = false
    if not lockdown() then detach(button) end
end

-- Lays a secure reload button over an ordinary `fallback` button of the same size. The fallback
-- stays usable in combat (and when the client lacks the template); the secure button is created
-- at the first visible moment out of combat.
function R.Overlay(fallback, label, style, preClick)
    local function try()
        if overlays[fallback] or lockdown() then return end
        local button = R.Create(fallback, label, fallback:GetWidth(), fallback:GetHeight(), style, preClick)
        if button then
            overlays[fallback] = button
            R.Show(button, "CENTER", fallback, "CENTER", 0, 0)
        end
    end
    fallback:HookScript("OnShow", try)
    try()
end

function R.For(fallback)
    return fallback and overlays[fallback]
end

-- true when the secure button of `fallback` is showing (the player can reload with one click)
function R.Active(fallback)
    local button = R.For(fallback)
    return button and button:IsShown() and true or false
end

R.lockdown = lockdown
