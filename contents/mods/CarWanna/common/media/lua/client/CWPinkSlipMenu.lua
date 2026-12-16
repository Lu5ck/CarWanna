--[[
    CarWanna, Multiplayer car spawning library for Project Zomboid.
    Copyright (C) 2022  Xyberviri

    Inventory context menu "Claim Vehicle" for pinkslips.
    Build 42 replacement for the Build 41 "Claim Vehicle" recipe: every item
    tagged carwanna:pinkslip gets the option.
--]]
require "ISUI/ISInventoryPaneContextMenu"
require "CWShared"

CWTitleVehicle = CWTitleVehicle or {}
CWTitleVehicle.UI = CWTitleVehicle.UI or {}

-- Context menu callback: move the pinkslip to the main inventory and claim it.
function CWTitleVehicle.UI.claimVehicle(player, item)
    ISInventoryPaneContextMenu.transferIfNeeded(player, item)
    ISTimedActionQueue.add(CWClaimVehicle:new(player, item))
end

function CWTitleVehicle.UI.addClaimOption(playerNum, context, items)
    local player = getSpecificPlayer(playerNum)
    if not player then return end

    local actualItems = ISInventoryPane.getActualItems(items)
    for _, item in ipairs(actualItems) do
        if CWTitleVehicle.isPinkSlip(item) then
            local option = context:addOption(getText("ContextMenu_CW_ClaimVehicle"), player, CWTitleVehicle.UI.claimVehicle, item)
            local reason
            if not CWTitleVehicle.isPinkSlipValid(item) then
                reason = getText("IGUI_CW_Tooltip_Invalid")
            elseif not CWTitleVehicle.canClaimHere(player) then
                reason = getText("Tooltip_ClaimOutSide")
            end
            if reason then
                option.notAvailable = true
                local tooltip = ISInventoryPaneContextMenu.addToolTip()
                tooltip.description = reason
                option.toolTip = tooltip
            end
            -- One option is enough, the first pinkslip is claimed.
            break
        end
    end
end

-- Server commands of the "CW" module, received on the client.
CWTitleVehicle.UI.ServerCommands = CWTitleVehicle.UI.ServerCommands or {}

function CWTitleVehicle.UI.ServerCommands.claimFailed(args)
    CWTitleVehicle.sayClaimFailed(getPlayer(), args and args.reason)
end

function CWTitleVehicle.UI.OnServerCommand(module, command, args)
    if module ~= "CW" then return end
    local handler = CWTitleVehicle.UI.ServerCommands[command]
    if handler then
        handler(args)
    end
end

CWTitleVehicle.addEventHandler("OnFillInventoryObjectContextMenu", CWTitleVehicle.UI, "addClaimOption")
CWTitleVehicle.addEventHandler("OnServerCommand", CWTitleVehicle.UI, "OnServerCommand")
