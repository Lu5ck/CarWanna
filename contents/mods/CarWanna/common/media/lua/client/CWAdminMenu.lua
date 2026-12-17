--[[
    Admin tools in the world context menu, under the "Admin [Mods]" submenu
    that other mods share:
        Admin [Mods] > Generate PinkSlips > Vanilla / Mod / Both
    asks for a Yes and writes a pinkslip for every vanilla vehicle, every
    modded vehicle or both to CarWanna's mod storage (CWPinkSlipGenerator.lua).
    The files are written on the admin's own computer.
--]]
require "ISUI/ISModalDialog"
require "CWShared"
require "CWPinkSlipGenerator"

CWTitleVehicle = CWTitleVehicle or {}
CWTitleVehicle.UI = CWTitleVehicle.UI or {}

-- Not translated: mods find the shared submenu by this name.
CWTitleVehicle.UI.ADMIN_MENU = "Admin [Mods]"

-- Single player, or an admin in multiplayer.
function CWTitleVehicle.UI.canUseAdminMenu(playerObj)
    if not isClient() and not isServer() then
        return true
    end
    local role = playerObj and playerObj:getRole()
    return role ~= nil and string.lower(tostring(role:getName())) == "admin"
end

-- The "Admin [Mods]" submenu another mod already added, or a new one.
function CWTitleVehicle.UI.getAdminSubMenu(context, worldObjects)
    for i = 1, #context.options do
        local option = context.options[i]
        if option.name == CWTitleVehicle.UI.ADMIN_MENU and option.subOption then
            return context:getSubMenu(option.subOption)
        end
    end
    local option = context:addOption(CWTitleVehicle.UI.ADMIN_MENU, worldObjects, nil)
    local subMenu = ISContextMenu:getNew(context)
    context:addSubMenu(option, subMenu)
    return subMenu
end

function CWTitleVehicle.UI.addAdminMenu(playerNum, context, worldObjects, test)
    if not CWTitleVehicle.UI.canUseAdminMenu(getSpecificPlayer(playerNum)) then
        return
    end
    local adminMenu = CWTitleVehicle.UI.getAdminSubMenu(context, worldObjects)
    local option = adminMenu:addOption(getText("ContextMenu_CW_GeneratePinkSlips"), worldObjects, nil)
    local generateMenu = ISContextMenu:getNew(adminMenu)
    adminMenu:addSubMenu(option, generateMenu)
    for _, scopeName in ipairs(CWTitleVehicle.Generator.SCOPE_ORDER) do
        generateMenu:addOption(getText("ContextMenu_CW_Generate" .. scopeName), playerNum,
            CWTitleVehicle.UI.confirmGeneratePinkSlips, scopeName)
    end
end

-- A vanilla dialog, Yes / No when yesno is true, Ok otherwise.
-- onclick(target, button, playerObj, param) is called when it closes.
function CWTitleVehicle.UI.showDialog(playerNum, text, yesno, onclick, param)
    local dialog = ISModalDialog:new(0, 0, 250, 150, text, yesno, nil, onclick, playerNum, getSpecificPlayer(playerNum), param)
    dialog:initialise()
    dialog:addToUIManager()
    if JoypadState.players[playerNum + 1] then
        setJoypadFocus(playerNum, dialog)
    end
    return dialog
end

-- scopeName is a CWTitleVehicle.Generator.Scopes key: Vanilla, Mod or Both.
function CWTitleVehicle.UI.confirmGeneratePinkSlips(playerNum, scopeName)
    CWTitleVehicle.UI.showDialog(playerNum, getText("IGUI_CW_Generate_Confirm_" .. scopeName), true,
        CWTitleVehicle.UI.onConfirmGeneratePinkSlips, scopeName)
end

function CWTitleVehicle.UI.onConfirmGeneratePinkSlips(target, button, playerObj, scopeName)
    if not button or button.internal ~= "YES" then
        return
    end
    local count, result = CWTitleVehicle.Generator.generate(scopeName)
    local text
    if count == 0 then
        text = getText("IGUI_CW_Generate_None")
    elseif count then
        text = getText("IGUI_CW_Generate_Done", tostring(count), result, CWTitleVehicle.Generator.getDocumentPath("mods"))
    else
        text = getText("IGUI_CW_Generate_Failed", tostring(result))
    end
    CWTitleVehicle.UI.showDialog(playerObj:getPlayerNum(), text, false, nil)
end

CWTitleVehicle.addEventHandler("OnPreFillWorldObjectContextMenu", CWTitleVehicle.UI, "addAdminMenu")
