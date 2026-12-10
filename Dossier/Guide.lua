local _, ns = ...

local C = ns.constants

local Guide = {}

local GUIDE_TEXT = [[
Dossier Reloaded is a free, unofficial work-in-progress fork of Dossier.
Type /dossier to open the character report. Select sections, choose Create Export
and copy the resulting text if needed. Reports may contain personal game data.
Stored character history is local. /dossier journal shows recording status.
Inventory and bank history use normal readable observations. Bank data is
refreshed while accessible. Historical kill records can still be viewed.
Third-party imports and automatic screenshot capture are disabled in this build.
]]

function Guide:GetDisplayText()
    local gold = "|cffd4b15a"
    local muted = "|cff8d9aa3"
    local lines = {}

    for line in (self:GetText() .. "\n"):gmatch("(.-)\n") do
        if line:match("^%d+%. ") or line:match("^%d%d%. ") then
            table.insert(lines, gold .. line .. "|r")
        elseif line:match("^-+$") or line:match("^=+$") then
            table.insert(lines, muted .. line .. "|r")
        elseif line:match("^/") then
            table.insert(lines, "|cff7ee0e6" .. line .. "|r")
        else
            table.insert(lines, line)
        end
    end

    return table.concat(lines, "\n")
end

function Guide:GetText()
    local title =
        string.format(
            "%s %s - How to use",
            C.ADDON_TITLE,
            C.VERSION
        )

    return
        title
        .. "\n"
        .. string.rep(
            "=",
            #title
        )
        .. "\n\n"
        .. GUIDE_TEXT
end

ns:RegisterModule(
    "Guide",
    Guide
)

ns.Guide = Guide
