--[[
    CarWanna, Multiplayer car spawning library for Project Zomboid. 
    Copyright (C) 2022  Xyberviri, Chuckleberry Finn
    
    This program is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation, either version 3 of the License, or
    (at your option) any later version.
    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    GNU General Public License for more details.
    
    You should have received a copy of the GNU General Public License
    along with this program.  If not, see <https://www.gnu.org/licenses/>.
    TLDR Version:
    https://tldrlegal.com/license/gnu-general-public-license-v3-(gpl-3)
    
                               //*,..       ..,*//                              
                      .*.                               .*.                     
   (@@@@@@@@@@@@@@#*       ,(%@@@@@@@@@@@@@@@@@@@@@%(,       *#@@@@@@@@@@@@@@#  
   (@@@@@@@@@@@/.     *%@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@%*.    ./@@@@@@@@@@@#  
   (@@@@@@@@/.    *&@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@*     /@@@@@@@@#  
   (@@@@@%,    *@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@*    ,#@@@@@#  
   (@@@%,    %@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@%.   .%@@@#  
   (@&,   .%@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@%.   ,&@#  
   (/    #@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@#    /#  
   *   ,@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@,   *  
  *   *@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@*   * 
 .   *@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@/   .
 .  .@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@.  .
*   %@@@@@#&@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@&(%@@@@@@&   
.  ,@@@@%.    /&@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@&/     *@@@@@@,  
   /@@@&.        ,&@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@*         (@@@@@(  
   (@@@#        .&@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@*        /@@@@@#  
   /@@@&,       .@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@/        #@@@@@(  
.  ,@@@@&.       .&@@@@@@@@@* /&@@@@@@@@@@@@@@@@/ .&@@@@@@@@@/        #@@@@@@,  
*   %@@@@@(         ./(((,       .@@@@@@@@@@@,       ,((#(*         /@@@@@@@&   
 .  .@@@@@@@&*                 /&@@@@@@@@@@@@@@#,                *%@@@@@@@@@.  .
 .   *@@@@@@@@@@&%(/*,,,**#%@@@@@@@@@@@@@@@@@@@@@@@&%#/****/#%@@@@@@@@@@@@@/   .
  *   *@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@*   * 
   *   ,@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@,   *  
   (/    #@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@#    /#  
   (@&,   .%@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@%.   ,&@#  
   (@@@%,    %@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@%.   .%@@@#  
   (@@@@@%,    *@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@*    ,#@@@@@#  
   (@@@@@@@@/.    *&@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@*     /@@@@@@@@#  
   (@@@@@@@@@@@/.     *%@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@%*.    ./@@@@@@@@@@@#  
   (@@@@@@@@@@@@@@#*       ,(%@@@@@@@@@@@@@@@@@@@@@%(,       *#@@@@@@@@@@@@@@#  
                      .*.                               .*.                     
    Tips Accepted by not required Happy Modding..... 
    
    https://ko-fi.com/xyberviri
    https://www.paypal.me/xyberviri
--]]
require "ISUI/ISModalDialog"
require "luautils"
require "CWShared"

CWTitleVehicle = CWTitleVehicle or {}
CWTitleVehicle.UI = CWTitleVehicle.UI or {}

-- Confirmation dialog callback: walk to the vehicle and turn it into a pinkslip.
function CWTitleVehicle.UI.onConfirmCreateTitle(player, button, vehicle)
    if button.internal == "NO" then return end
    if luautils.walkAdj(player, vehicle:getSquare()) then
        ISTimedActionQueue.add(CWCreateVehicleTitle:new(player, vehicle))
    end
end

function CWTitleVehicle.UI.confirmCreateTitle(player, vehicle)
    local message = string.format(getText("IGUI_CW_Confirm"), CWTitleVehicle.getVehicleName(vehicle))
    local playerNum = player:getPlayerNum()
    local width, height = 300, 150
    local x = (getCore():getScreenWidth() / 2) - (width / 2)
    local y = (getCore():getScreenHeight() / 2) - (height / 2)
    local modal = ISModalDialog:new(x, y, width, height, message, true, player, CWTitleVehicle.UI.onConfirmCreateTitle, playerNum, vehicle)
    modal:initialise();
    modal:addToUIManager();
end

function CWTitleVehicle.UI.addPartLines(text, header, parts, color)
    text = text .. " <LINE> <LINE> <RGB:1,1,1> " .. header
    for _, part in ipairs(parts) do
        text = text .. " <LINE> " .. color .. getText("IGUI_VehiclePart" .. part)
    end
    return text
end

-- Build the tooltip from the shared vehicle inspection report.
function CWTitleVehicle.UI.buildTooltipText(vehicle, report)
    local sandbox = CWTitleVehicle.getSandbox()
    local text = CWTitleVehicle.getVehicleName(vehicle)

    if report.owner then
        text = text .. " <LINE> <LINE> <RGB:1,1,1> " .. getText("Tooltip_CW_Aegis") .. " <LINE> <RGB:1,0,0> " .. tostring(report.owner)
    end
    if report.claimOwner then
        text = text .. " <LINE> <LINE> <RGB:1,1,1> " .. getText("Tooltip_CW_Claimed") .. " <LINE> <RGB:1,0,0> " .. tostring(report.claimOwner)
        text = text .. " <LINE> <RGB:1,0,0> " .. getText("Tooltip_CW_Unclaim")
    end

    text = text .. " <LINE> <LINE> <RGB:1,1,1> " .. getText("Tooltip_CW_Key")
    if report.hasKey then
        text = text .. " <LINE> <RGB:0,1,0> " .. getText("Tooltip_CW_KeyYes")
    else
        local keyColor = report.keyBlocks and "<RGB:1,0,0> " or "<RGB:1,1,0> "
        text = text .. " <LINE> " .. keyColor .. getText("Tooltip_CW_KeyNo")
    end

    if report.hotwired then
        local hotColor = report.hotwireBlocks and "<RGB:1,0,0> " or "<RGB:1,1,0> "
        text = text .. " <LINE> " .. hotColor .. getText("Tooltip_CW_KeyHot")
    end

    if #report.missingParts > 0 then
        text = CWTitleVehicle.UI.addPartLines(text, getText("Tooltip_CW_Install"), report.missingParts, "<RGB:1,0,0> ")
    end
    if #report.brokenParts > 0 then
        text = CWTitleVehicle.UI.addPartLines(text, getText("Tooltip_CW_Repair") .. (sandbox.MinmumCondition or 100) .. "%", report.brokenParts, "<RGB:1,0,0> ")
    end
    if #report.containerHasItems > 0 then
        text = CWTitleVehicle.UI.addPartLines(text, getText("Tooltip_CW_HasItems"), report.containerHasItems, "<RGB:1,0,0> ")
    end
    if report.hasAnimals then
        text = text .. " <LINE> <LINE> <RGB:1,0,0> " .. getText("Tooltip_CW_HasAnimals")
    end

    if report.blacklisted then
        text = text .. " <LINE> <LINE> <RGB:1,1,1> " .. getText("Tooltip_CW_BlackListed") .. " <LINE> <RGB:1,0,0> " .. report.fullType
    end

    if report.adminOverride then
        text = text .. " <LINE> <LINE> <RGB:0,1,0> " .. getText("Tooltip_CW_AdminOverride")
    end

    if not report.notAvailable then
        text = text .. " <LINE> <LINE> <RGB:1,1,1> " .. getText("Tooltip_CW_Inspection")
        text = text .. " <LINE> <RGB:0,1,0> " .. getText("Tooltip_CW_Pass")
    end
    return text
end

function CWTitleVehicle.UI.addOptionToMenuOutsideVehicle(player, context, vehicle)
    local report = CWTitleVehicle.inspectVehicle(player, vehicle)
    if report.hidden then return end

    CWTitleVehicle.noise("Vehicle: " .. CWTitleVehicle.getVehicleName(vehicle))
    CWTitleVehicle.noise("Vehicle ID: " .. vehicle:getScript():getName())

    local optionText = getText('ContextMenu_CW_CreateTitle')
    local option = context:addOption(optionText, player, CWTitleVehicle.UI.confirmCreateTitle, vehicle)

    local toolTip = ISToolTip:new()
    toolTip:initialise()
    toolTip:setVisible(false)
    toolTip:setName(optionText)
    toolTip.description = CWTitleVehicle.UI.buildTooltipText(vehicle, report)
    option.toolTip = toolTip
    option.notAvailable = report.notAvailable
end

-- Chain onto whatever ISVehicleMenu.FillMenuOutsideVehicle is when this loads
-- (vanilla or another mod's version), and keep its result.
-- The original is only taken once, so reloading this file does not wrap it twice.
if not CWTitleVehicle.UI.defaultMenuOutsideVehicle then
    CWTitleVehicle.UI.defaultMenuOutsideVehicle = ISVehicleMenu.FillMenuOutsideVehicle
end

function ISVehicleMenu.FillMenuOutsideVehicle(player, context, vehicle, test)
    local result = CWTitleVehicle.UI.defaultMenuOutsideVehicle(player, context, vehicle, test)
    CWTitleVehicle.UI.addOptionToMenuOutsideVehicle(getSpecificPlayer(player), context, vehicle)
    return result
end
