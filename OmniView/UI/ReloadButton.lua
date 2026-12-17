local _, ns = ...

-- Only called directly by the player's button click. Keep the saved order if the client declines.
local R = {}
ns.ReloadButton = R

function R.click()
    if type(InCombatLockdown) == "function" and InCombatLockdown() then return false end
    local reload = C_UI and C_UI.Reload or ReloadUI
    if type(reload) ~= "function" then return false end
    return pcall(reload)
end
