--[[
    CarWanna, Multiplayer car spawning library for Project Zomboid.
    Copyright (C) 2022  Xyberviri

    Admin tools in the world context menu, under the "Admin [Mods]" submenu
    that other mods share:
        Admin [Mods] > Generate PinkSlips
    asks "Generate all Pinkslips for all Vehicles?" and writes a pinkslip
    for every vehicle to CarWanna's mod storage (CWPinkSlipGenerator.lua).
    The file is written on the admin's own computer.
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
    local subMenu = CWTitleVehicle.UI.getAdminSubMenu(context, worldObjects)
    subMenu:addOption(getText("ContextMenu_CW_GeneratePinkSlips"), playerNum, CWTitleVehicle.UI.confirmGeneratePinkSlips)
end

-- A vanilla dialog, Yes / No when yesno is true, Ok otherwise.
-- onclick(target, button, playerObj) is called when it closes.
function CWTitleVehicle.UI.showDialog(playerNum, text, yesno, onclick)
    local dialog = ISModalDialog:new(0, 0, 250, 150, text, yesno, nil, onclick, playerNum, getSpecificPlayer(playerNum))
    dialog:initialise()
    dialog:addToUIManager()
    if JoypadState.players[playerNum + 1] then
        setJoypadFocus(playerNum, dialog)
    end
    return dialog
end

function CWTitleVehicle.UI.confirmGeneratePinkSlips(playerNum)
    CWTitleVehicle.UI.showDialog(playerNum, getText("IGUI_CW_Generate_Confirm"), true, CWTitleVehicle.UI.onConfirmGeneratePinkSlips)
end

function CWTitleVehicle.UI.onConfirmGeneratePinkSlips(target, button, playerObj)
    if not button or button.internal ~= "YES" then
        return
    end
    local count, result = CWTitleVehicle.Generator.generate()
    local text
    if count then
        text = getText("IGUI_CW_Generate_Done", tostring(count), result, CWTitleVehicle.Generator.getDocumentPath("mods"))
    else
        text = getText("IGUI_CW_Generate_Failed", tostring(result))
    end
    CWTitleVehicle.UI.showDialog(playerObj:getPlayerNum(), text, false, nil)
end

CWTitleVehicle.addEventHandler("OnPreFillWorldObjectContextMenu", CWTitleVehicle.UI, "addAdminMenu")
