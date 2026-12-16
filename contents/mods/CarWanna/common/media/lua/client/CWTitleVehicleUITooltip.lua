--[[
    This file contains code by Chuckleberry Finn's Skill recovery journal 
    It has been modified to work with carwanna's player created pinkslips    
    the original source can be found here: https://github.com/ChuckTheSheep/Skill-Recovery-Journal/blob/main/Contents/mods/Skill%20Recovery%20Journal/media/lua/client/Skill%20Recovery%20Journal%20Tooltip.lua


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

require "ISUI/ISToolTipInv"
require "CWShared"

CWTitleVehicle  = CWTitleVehicle or {}
CWTitleVehicle.Tooltip = CWTitleVehicle.Tooltip or {}

---@param pinkslip InventoryItem
function CWTitleVehicle.generateTooltip(pinkslip)
    local pinkSlipData = CWTitleVehicle.getPinkSlipData(pinkslip)
    if not pinkSlipData["VehicleID"] then
        return getText("IGUI_CW_Tooltip_Invalid"), nil
    end

    local pinkslipRecords = getText("IGUI_CW_Tooltip_EngineQuality") .. tostring(pinkSlipData["EngineQuality"]) .. "\n"
    pinkslipRecords = pinkslipRecords .. getText("IGUI_CW_Tooltip_Missing") .. tostring(pinkSlipData["Missing"]) .. "\n"
    pinkslipRecords = pinkslipRecords .. getText("IGUI_CW_Tooltip_Broken") .. tostring(pinkSlipData["Broken"]) .. "\n"
    pinkslipRecords = pinkslipRecords .. getText("IGUI_CW_Tooltip_Skin") .. tostring(pinkSlipData["Skin"]) .. "\n"

    if CWTitleVehicle.toBool(pinkSlipData.HasKey) then
        pinkslipRecords = pinkslipRecords .. getText("IGUI_CW_Tooltip_Key") .. "\n"
    end

    if CWTitleVehicle.toBool(pinkSlipData.HotWired) then
        pinkslipRecords = pinkslipRecords .. getText("IGUI_CW_Tooltip_HotWired") .. "\n"
    end

    if CWTitleVehicle.getSandbox().ShowAllParts and pinkSlipData["Parts"] then
        for part, partData in pairs(pinkSlipData["Parts"]) do
            -- Hidden parts are not shown to players, missing ones are counted above.
            if not partData.Hidden and not partData.Missing and partData.Condition then
                pinkslipRecords = pinkslipRecords .. getText("IGUI_VehiclePart" .. part) .. " " .. tostring(partData.Condition) .. "%\n"
            end
        end
    end

    -- Show the vehicle name in the reader's language when the vehicle still exists.
    local tooltipStart = pinkSlipData["VehicleName"]
    local script = CWTitleVehicle.getVehicleScript(pinkSlipData["VehicleID"])
    if script then
        tooltipStart = getText("IGUI_VehicleName" .. script:getName())
    else
        tooltipStart = tostring(tooltipStart) .. " <" .. getText("IGUI_CW_Tooltip_Invalid") .. ">"
    end

    return tooltipStart, pinkslipRecords
end


function CWTitleVehicle.Tooltip.drawDetails(tooltip, tooltipStart, skillsRecord, x, y, fontType)
    local fontHeight = getTextManager():getFontHeight(fontType)
    local fnt = {r=0.9, g=0.9, b=0.9, a=1}
    tooltip:drawText(tooltipStart, x, y, fnt.r, fnt.g, fnt.b, fnt.a, fontType)
    if skillsRecord then
        y=y+(fontHeight*1.5)
        tooltip:drawText(skillsRecord, x+1, y, fnt.r, fnt.g, fnt.b, fnt.a, fontType)
    end
end

CWTitleVehicle.Tooltip.FONTS = { ["Small"] = UIFont.NewSmall, ["Medium"] = UIFont.NewMedium, ["Large"] = UIFont.NewLarge, }
CWTitleVehicle.Tooltip.FONT_PADDING = { ["Small"] = 28, ["Medium"] = 32, ["Large"] = 42, }

-- The vanilla Build 42 item tooltip, with a forced width.
function CWTitleVehicle.Tooltip.renderItemTooltip(self, hardSetWidth)
    if not ISContextMenu.instance or not ISContextMenu.instance.visibleCheck then
        local mx = getMouseX() + 24
        local my = getMouseY() + 24
        if not self.followMouse then
            mx = self:getX()
            my = self:getY()
            if self.anchorBottomLeft then
                mx = self.anchorBottomLeft.x
                my = self.anchorBottomLeft.y
            end
        end

        self.tooltip:setX(mx)
        self.tooltip:setY(my)
        self.tooltip:setWidth(50)
        self.tooltip:setMeasureOnly(true)
        self.item:DoTooltip(self.tooltip)
        self.tooltip:setMeasureOnly(false)

        local myCore = getCore()
        local maxX = myCore:getScreenWidth()
        local maxY = myCore:getScreenHeight()
        local tw = self.tooltip:getWidth()
        local th = self.tooltip:getHeight()

        self.tooltip:setX(math.max(0, math.min(mx, maxX - tw - 1)))
        if not self.followMouse and self.anchorBottomLeft then
            self.tooltip:setY(math.max(0, math.min(my - th, maxY - th - 1)))
        else
            self.tooltip:setY(math.max(0, math.min(my, maxY - th - 1)))
        end

        if self.contextMenu and self.contextMenu.joyfocus then
            local playerNum = self.contextMenu.player
            self.tooltip:setX(getPlayerScreenLeft(playerNum) + 60)
            self.tooltip:setY(getPlayerScreenTop(playerNum) + 60)
        elseif self.contextMenu and self.contextMenu.currentOptionRect then
            if self.contextMenu.currentOptionRect.height > 32 then
                self:setY(my + self.contextMenu.currentOptionRect.height)
            end
            self:adjustPositionToAvoidOverlap(self.contextMenu.currentOptionRect)
        end

        self:setX(self.tooltip:getX())
        self:setY(self.tooltip:getY())
        self:setWidth(hardSetWidth or tw)
        self:setHeight(th)

        if self.followMouse and (self.contextMenu == nil) then
            self:adjustPositionToAvoidOverlap({ x = mx - 24 * 2, y = my - 24 * 2, width = 24 * 2, height = 24 * 2 })
        end

        self:drawRect(0, 0, self.width, self.height, self.backgroundColor.a, self.backgroundColor.r, self.backgroundColor.g, self.backgroundColor.b)
        self:drawRectBorder(0, 0, self.width, self.height, self.borderColor.a, self.borderColor.r, self.borderColor.g, self.borderColor.b)
        self.item:DoTooltip(self.tooltip)
    end
end

-- The item tooltip plus the pinkslip details below it.
function CWTitleVehicle.Tooltip.renderPinkSlip(self)
    local itemObj = self.item
    local tooltipStart, skillsRecord = CWTitleVehicle.generateTooltip(itemObj)

    local font = getCore():getOptionTooltipFont()
    local fontType = CWTitleVehicle.Tooltip.FONTS[font] or UIFont.Medium
    local fontHeight = getTextManager():getFontHeight(fontType)
    local textWidth = math.max(getTextManager():MeasureStringX(fontType, itemObj:getName()), getTextManager():MeasureStringX(fontType, tooltipStart))
    if skillsRecord then
        textWidth = math.max(textWidth, getTextManager():MeasureStringX(fontType, skillsRecord))
    end
    local textHeight = fontHeight

    if skillsRecord then
        textHeight = (textHeight*0.5) + getTextManager():MeasureStringY(fontType, skillsRecord)
    end
    textHeight = textHeight + (fontHeight*1.5)

    local padding = CWTitleVehicle.Tooltip.FONT_PADDING
    local pinkslipTooltipWidth = textWidth + (padding[font] or padding["Medium"])
    CWTitleVehicle.Tooltip.renderItemTooltip(self, pinkslipTooltipWidth)

    local tooltipY = self.tooltip:getHeight()-1

    if self.x > 1 and self.y > 1 then
        local yoff = tooltipY + 8
        local bgColor = self.backgroundColor
        local bdrColor = self.borderColor

        self:drawRect(0, tooltipY, pinkslipTooltipWidth, textHeight, math.min(1,bgColor.a+0.4), bgColor.r, bgColor.g, bgColor.b)
        self:drawRectBorder(0, tooltipY, pinkslipTooltipWidth, textHeight, bdrColor.a, bdrColor.r, bdrColor.g, bdrColor.b)
        CWTitleVehicle.Tooltip.drawDetails(self, tooltipStart, skillsRecord, 15, yoff, fontType)
    end
end

-- Chain onto whatever ISToolTipInv.render is when this loads (vanilla or
-- another mod's version): every item that is not a player pinkslip goes to it.
if not CWTitleVehicle.Tooltip.defaultRender then
    CWTitleVehicle.Tooltip.defaultRender = ISToolTipInv.render
end

function ISToolTipInv:render(...)
    local itemObj = self.item
    if itemObj and instanceof(itemObj, "InventoryItem") and CWTitleVehicle.isPlayerPinkSlip(itemObj) then
        if not ISContextMenu.instance or not ISContextMenu.instance.visibleCheck then
            CWTitleVehicle.Tooltip.renderPinkSlip(self)
        end
        return
    end
    return CWTitleVehicle.Tooltip.defaultRender(self, ...)
end
