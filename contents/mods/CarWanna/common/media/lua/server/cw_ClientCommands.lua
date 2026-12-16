--[[
    CarWanna, Multiplayer car spawning library for Project Zomboid. 
    Copyright (C) 2022  Xyberviri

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
if isClient() then return end

require "CWShared"
require "CWVehicleData"

CWTitleVehicle = CWTitleVehicle or {}

-- Client commands of the "CW" module. Other mods can add their own commands
-- to this table, or wrap the ones here.
CWTitleVehicle.Commands = CWTitleVehicle.Commands or {}

-- Fuel storage parts filled by the legacy spawn (B41 name kept).
CW_fueltankPartNames = CW_fueltankPartNames or {"1000FuelTank","500FuelTank"}
CWTitleVehicle.FuelTankPartNames = CW_fueltankPartNames

-- Give the vehicle key to the player (B42: the server owns the inventory).
function CWTitleVehicle.giveKey(player, car, sq)
    local newCarKey = car:createVehicleKey()
    if not newCarKey then return end

    if player then
        CWTitleVehicle.giveItem(player:getInventory(), newCarKey)
    elseif sq then
        sq:AddWorldInventoryItem(newCarKey, ZombRand(1, 5), ZombRand(1, 5), 0)
    end
end

-- Spawn the vehicle with the requested colour. "Experimental color mode" sets
-- the script's forced colour for the spawn, then puts the old value back.
function CWTitleVehicle.addVehicle(args, sq)
    local script = getScriptManager():getVehicle(args.type)
    if not script then
        print("[CarWanna]: Vehicle script "..tostring(args.type).." does not exist.")
        return nil
    end

    local forced = nil
    if args.color and CWTitleVehicle.getSandbox().ExperimentalColor then
        forced = { h = script:getForcedHue(), s = script:getForcedSat(), v = script:getForcedVal() }
        script:setForcedHue(args.color.h)
        script:setForcedSat(args.color.s)
        script:setForcedVal(args.color.v)
    end

    local car = addVehicleDebug(args.type, args.dir, args.skin, sq)

    if forced then
        script:setForcedHue(forced.h)
        script:setForcedSat(forced.s)
        script:setForcedVal(forced.v)
    end

    if not car then return nil end
    -- addVehicleDebug does not add the vehicle to the world when the spot is invalid.
    return getVehicleById(car:getId())
end

-- Hidden ("nodisplay") parts on vehicles that have no recorded data for them.
function CWTitleVehicle.fixHiddenPart(car, part)
    if CWTitleVehicle.getSandbox().FixNodisplay then
        part:setCondition(100)
        car:transmitPartCondition(part)
    end
    CWTitleVehicle.noise("Skipping " .. part:getId() .. ", since its set to nodisplay")
end

-- Visible parts of a vehicle spawned from a premade pinkslip or the spawnVehicle command.
function CWTitleVehicle.applyPremadePart(car, part, args)
    local partId = part:getId()
    if not CWTitleVehicle.partHasItemType(part) then
        -- A part that can not be removed
        if args.condition then
            part:setCondition(args.condition)
            car:transmitPartCondition(part)
        end
        return
    end

    local item = part:getInventoryItem()
    if not item then
        return
    end

    if args.clear then
        CWTitleVehicle.clearPartContainer(part)
    end

    if args.condition then
        part:setCondition(args.condition)
        item:setCondition(args.condition)
        car:transmitPartCondition(part)
    end

    CWTitleVehicle.fixDoorLock(car, part)

    --This should set the charge on all "battery" items like the 3 on the KI5 Generator
    if args.battery and string.find(partId, "Battery") then
        CWTitleVehicle.setPartCharge(car, part, args.battery)
    end

    --This part holds fluids of some type and isn't a real container
    if part:isContainer() and not part:getItemContainer() then
        if partId == "GasTank" then
            if args.gastank then
                CWTitleVehicle.setPartContent(car, part, args.gastank)
            end
        elseif part:getWheelIndex() ~= -1 then
            if args.tirepsi then
                CWTitleVehicle.setPartContent(car, part, args.tirepsi)
            end
        elseif args.othertank then
            CWTitleVehicle.setPartContent(car, part, args.othertank)
        end
    end

    car:transmitPartModData(part)
end

-- Set up one part of a freshly spawned vehicle from the spawn arguments.
function CWTitleVehicle.applyPart(car, part, args)
    local hidden = part:getCategory() == "nodisplay"
    if args.parts then
        -- Player made pinkslip (Base.AutoTitle), see CWVehicleData.lua
        local partdata = args.parts[part:getId()]
        if partdata then
            CWTitleVehicle.restorePart(car, part, partdata, args.clear, args.fullstate)
        elseif hidden then
            -- Pinkslip made before hidden parts were recorded
            CWTitleVehicle.fixHiddenPart(car, part)
        elseif CWTitleVehicle.partHasItemType(part) then
            -- Part was not on the vehicle
            CWTitleVehicle.removePartItem(car, part)
        end
    elseif hidden then
        CWTitleVehicle.fixHiddenPart(car, part)
    else
        CWTitleVehicle.applyPremadePart(car, part, args)
    end
end

--[[
    Spawn a vehicle next to the player.
    Returns the vehicle, or nil if it could not be spawned.
    Runs on the server (or in single player). Used by the "CW" spawnVehicle
    client command and the CWClaimVehicle timed action.
--]]
function CWTitleVehicle.spawnVehicle(player, args)
    if not args or not args.type then
        print("[CarWanna]: spawnVehicle called without a vehicle type.")
        return nil
    end

    -- The vehicle always spawns on the player, args.x/args.y are only used without a player.
    local x = (player and player:getX()) or args.x
    local y = (player and player:getY()) or args.y
    if not x or not y then
        print("[CarWanna]: spawnVehicle called without a position.")
        return nil
    end

    print('[CarWanna]: Spawning Vehicle : '..args.type..' at '..x..' x '..y..' for '..(player and player:getUsername() or "nobody"))
    local sq = getCell():getGridSquare(x, y, 0)
    if not sq then
        print("[CarWanna]: No square at "..x.." x "..y..", vehicle not spawned.")
        return nil
    end

    if args.dir == nil then
        if player then
            args.dir = player:getDir()
        else
            args.dir = IsoDirections.S
        end
    end

    if args.skin == nil then
        args.skin = -1
    end

    local car = CWTitleVehicle.addVehicle(args, sq)
    if not car then
        print("[CarWanna]: Vehicle "..args.type.." could not be spawned here.")
        return nil
    end
    print("[CarWanna]: Vehicle Created ID: "..car:getId())

    if args.color and not CWTitleVehicle.getSandbox().ExperimentalColor then
        CWTitleVehicle.noise("Coloring Vehicle "..tostring(args.color.h).." "..tostring(args.color.s).." "..tostring(args.color.v))
        car:setColorHSV(args.color.h, args.color.s, args.color.v)
        car:transmitColorHSV()
    end

    --This repairs all parts on vehicles and also adds all upgrades since "missing" upgrades are parts with 0 health...
    if args.upgrade then
        car:repair()
    end

    for i = 0, car:getPartCount() - 1 do
        CWTitleVehicle.applyPart(car, car:getPartByIndex(i), args)
    end

    -- Radios need the battery, so they come after the parts.
    if args.parts then
        CWTitleVehicle.restoreDevices(car, args.parts)
    end

    if args.enginequality or args.engineloudness or args.enginepower then
        CWTitleVehicle.setEngine(car, args.enginequality or car:getEngineQuality(), args.engineloudness, args.enginepower)
    end

    if args.rust then
        car:setRust(args.rust)
        car:transmitRust()
    end

    if args.blood then
        car:setBloodIntensity("Front", args.blood.f or 0)
        car:setBloodIntensity("Rear", args.blood.b or 0)
        car:setBloodIntensity("Left", args.blood.l or 0)
        car:setBloodIntensity("Right", args.blood.r or 0)
        car:transmitBlood()
    end

    if args.hotwire then
        car:setHotwired(true)
    elseif car:isHotwired() then
        car:setHotwired(false)
    end

    -- Lights, alarm, mechanics id and other vehicle wide state
    CWTitleVehicle.restoreVehicleState(car, args.state)
    -- Other mods' data on the vehicle
    CWTitleVehicle.restoreVehicleModData(car, args.moddata)

    --Create a key and give it to the player..
    if args.makekey then
        CWTitleVehicle.giveKey(player, car, sq)
    end
    return car
end

function CWTitleVehicle.spawnVehicleLegacy(player, args)
    print("[CarWanna]: spawnVehicleLegacy called, WARNING THIS METHOD IS OBSOLETE AND WILL BE REMOVED IN A FUTURE UPDATE!!!")
    print('[CarWanna]: Spawning Vehicle : '..args.type..' at '..player:getX()..' x '..player:getY()..' for '..player:getUsername())
    local sq = getCell():getGridSquare(player:getX(), player:getY(), 0)
    if not sq then return nil end

    local car = CWTitleVehicle.addVehicle({ type = args.type, dir = args.dir or player:getDir(), skin = args.skin or -1 }, sq)
    if not car then return nil end

    if args.enginequality then
        CWTitleVehicle.setEngine(car, args.enginequality)
    end

    --This repairs all parts on vehicles and also adds all upgrades since "missing" upgrades are parts with 0 health...
    if args.upgrade then
        car:repair()
    end

    for i = 0, car:getPartCount() - 1 do
        local part = car:getPartByIndex(i)
        --Clear out part inventories of random items that spawn in when we spawn vehicles in.
        if args.clear then
            CWTitleVehicle.clearPartContainer(part)
        end
        --Repair parts that actually exist on the vehicle
        if type(args.condition) == "number" and part:getCondition() > 0 then
            part:setCondition(args.condition)
            car:transmitPartCondition(part)
        end
    end

    if args.battery then
        local battery = car:getPartById("Battery")
        if battery then
            CWTitleVehicle.setPartCharge(car, battery, args.battery)
        end
    end

    if args.makekey then
        CWTitleVehicle.giveKey(player, car, sq)
    end

    --IF this isnt set vehicle spawns in with random amount of gas
    if args.gastank then
        local gastank = car:getPartById("GasTank")
        if gastank then
            CWTitleVehicle.setPartContent(car, gastank, args.gastank)
            car:transmitPartModData(gastank)
        end
    end

    --Change fuel storage container amount, this is normally used by trailers.
    if args.fueltank then
        for _, partName in ipairs(CWTitleVehicle.FuelTankPartNames) do
            local fueltank = car:getPartById(partName)
            if fueltank then
                CWTitleVehicle.setPartContent(car, fueltank, args.fueltank)
                car:transmitPartModData(fueltank)
            end
        end
    end
    return car
end

-- The "CW" client commands call the functions above through the table.
function CWTitleVehicle.Commands.spawnVehicle(player, args)
    return CWTitleVehicle.spawnVehicle(player, args)
end

function CWTitleVehicle.Commands.spawnVehicleLegacy(player, args)
    return CWTitleVehicle.spawnVehicleLegacy(player, args)
end

function CWTitleVehicle.OnClientCommand(module, command, player, args)
    if module ~= 'CW' or not CWTitleVehicle.Commands[command] then
        return
    end
    args = args or {}
    if CWTitleVehicle.wantNoise then
        local argStr = ''
        for k, v in pairs(args) do
            argStr = argStr..' '..tostring(k)..'='..tostring(v)
        end
        CWTitleVehicle.noise('received '..module..' '..command..' '..tostring(player)..argStr)
    end
    CWTitleVehicle.Commands[command](player, args)
end

CWTitleVehicle.addEventHandler("OnClientCommand", CWTitleVehicle, "OnClientCommand")
