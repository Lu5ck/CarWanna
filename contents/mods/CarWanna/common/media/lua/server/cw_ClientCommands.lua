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

CWTitleVehicle = CWTitleVehicle or {}
CW_fueltankPartNames = {"1000FuelTank","500FuelTank"}
local CWCommands = {}
local Commands = {}

CWCommands.wantNoise = getDebug() or false

local noise = function(msg)
    if CWCommands.wantNoise then
        print('[CarWanna]: '..msg)
    end
end
--[[
  public void setEngineFeature(int var1, int var2, int var3) {
      this.engineQuality = PZMath.clamp(var1, 0, 100);
      this.engineLoudness = (int)((float)var2 / 2.7F);
      this.enginePower = var3;

         byte var6 = 100;
         int var7 = (int)((double)var1.getEngineLoudness() * SandboxOptions.getInstance().ZombieAttractionMultiplier.getValue());
         int var5 = (int)var1.getEngineForce();
         this.vehicle.setEngineFeature(var6, var7, var5);
         this.vehicle.transmitEngine();
   }
   ]]--
local function setEngineQuality(vehicle, engineQuality)
    engineQuality = math.max(engineQuality, 0)
    engineQuality = math.min(engineQuality, 100)

    local engineLoudness = vehicle:getScript():getEngineLoudness() or 100
    engineLoudness = engineLoudness * (SandboxVars.ZombieAttractionMultiplier or 1)

    local enginePower = vehicle:getScript():getEngineForce()
    vehicle:setEngineFeature(engineQuality, engineLoudness, enginePower)
    vehicle:transmitEngine()
end

-- Give the vehicle key to the player (B42: the server owns the inventory).
local function giveKey(player, car, sq)
    local newCarKey = car:createVehicleKey()
    if not newCarKey then return end

    if player then
        local inventory = player:getInventory()
        inventory:AddItem(newCarKey)
        sendAddItemToContainer(inventory, newCarKey)
    elseif sq then
        sq:AddWorldInventoryItem(newCarKey, ZombRand(1, 5), ZombRand(1, 5), 0)
    end
end

-- Spawn the vehicle with the requested colour. "Experimental color mode" sets
-- the script's forced colour for the spawn, then puts the old value back.
local function addVehicle(args, sq)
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

--[[
    Spawn a vehicle next to the player.
    Returns the vehicle, or nil if it could not be spawned.
    Runs on the server (or in single player).
--]]
function Commands.spawnVehicle(player, args)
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
            args.dir = player:getDir();
        else
            args.dir = IsoDirections.S;
        end
    end

    if args.skin == nil then
        args.skin = -1
    end

    local car = addVehicle(args, sq)
    if not car then
        print("[CarWanna]: Vehicle "..args.type.." could not be spawned here.")
        return nil
    end
    print("[CarWanna]: Vehicle Created ID: "..car:getId())

    if args.color and not CWTitleVehicle.getSandbox().ExperimentalColor then
        noise("Coloring Vehicle "..tostring(args.color.h).." "..tostring(args.color.s).." "..tostring(args.color.v))
        car:setColorHSV(args.color.h, args.color.s, args.color.v)
        car:transmitColorHSV()
    end

    if args.enginequality then
        setEngineQuality(car,args.enginequality)
    end

    --This repairs all parts on vehicles and also adds all upgrades since "missing" upgrades are parts with 0 health...
    if args.upgrade then
        car:repair()
    end
    --
    --Main part loop
    --
    for i = 0, car:getPartCount() -1
    do
        local part = car:getPartByIndex(i)
        local partId = part:getId()
        if part:getCategory() ~= "nodisplay" then
        --
        -- Visible parts that a player can repair.
        --
            if part:getItemType() and not part:getItemType():isEmpty() then
            --This is a "real" part
                if args.parts then
                    --
                    -- New Base.AutoTitle pinkslips, these items are player created.
                    --
                    local partdata = args.parts[partId]
                    if partdata then
                        if part:getInventoryItem() and part:getInventoryItem():getFullType() == partdata["Item"] then
                           noise(partdata["Item"].." already installed.")
                        else

                            if part:getInventoryItem() then
                                noise("swapping "..part:getInventoryItem():getFullType().." for "..partdata["Item"])
                                part:setInventoryItem(nil)
                                car:transmitPartItem(part)
                            else
                                noise("Installing "..partdata["Item"])
                            end

                            local item = instanceItem(partdata["Item"])
                            if item then
                                part:setInventoryItem(item)
                                local tbl = part:getTable("install")
                                if tbl and tbl.complete then
                                    VehicleUtils.callLua(tbl.complete, car, part)
                                end
                                car:transmitPartItem(part)
                            else
                                print("[CarWanna]: Part item "..tostring(partdata["Item"]).." does not exist, "..partId.." left empty.")
                            end
                        end

                        if part:getInventoryItem() then
                            --At this point we should have a InventoryItem on part and can safely do stuff.
                            part:setCondition(partdata["Condition"])
                            car:transmitPartCondition(part)

                            --fix this bullshit.
                            if part:getDoor() and part:getDoor():isLockBroken() then
                                noise("Fixing door at "..partId)
                                part:getDoor():setLockBroken(false)
                                car:transmitPartDoor(part)
                            end

                            --Parts that hold things, typically spawn with stuff, we'll need to clear those things.
                            local container = part:getItemContainer()
                            if container and container:getItems():size() ~= 0 and args.clear then
                                container:removeAllItems()
                            end

                            --Parts are like the avatar they can hold things like gas, air, fire, earth and water
                            local content = partdata["Content"]
                            if content then
                                part:setContainerContentAmount(content)
                                local wheelIndex = part:getWheelIndex()
                                if wheelIndex ~= -1 then
                                    noise("Setting tire pressure at index "..wheelIndex)
                                    car:setTireInflation(wheelIndex, part:getContainerContentAmount() / part:getContainerCapacity())
                                end
                            end
                            --So far the only thing i found using Delta is batteries, so its kinda sort of but not really safe to say these are for batteries.
                            local delta = partdata["Delta"]
                            if delta and part:getInventoryItem():IsDrainable() then
                                part:getInventoryItem():setCurrentUsesFloat(delta)
                                car:transmitPartUsedDelta(part)
                            end
                            --This wasn't required to work previously but vanilla does this so let's do that just in case.
                            car:transmitPartModData(part)
                        end
                    else
                        noise("removing "..partId..", part does not exist on pinkslip.")
                        part:setInventoryItem(nil)
                        --Make advanced vehicles like KI5 work
                        local tbl = part:getTable("uninstall")
                        if tbl and tbl.complete then
                            VehicleUtils.callLua(tbl.complete, car, part)
                        end
                        car:transmitPartItem(part)
                    end
                    --
                    -- end of player pinkslip
                    --
                else
                    --
                    -- Precreated pinkslips end up in here.
                    --
                    local item = part:getInventoryItem()
                    if item then
                    --
                    -- This part is "installed" on our vehicle.
                    --

                       local container = part:getItemContainer()
                        if container and container:getItems():size() ~= 0 and args.clear then
                            container:removeAllItems()
                        end

                        if args.condition then
                            part:setCondition(args.condition)
                            item:setCondition(args.condition)
                            car:transmitPartCondition(part)
                        end


                        if part:getDoor() and part:getDoor():isLockBroken() then
                            noise("Fixing door at "..partId)
                            part:getDoor():setLockBroken(false)
                            car:transmitPartDoor(part)
                        end

                        --This should set the charge on all "battery" items like the 3 on the KI5 Generator
                        if item:IsDrainable() and args.battery and string.find(partId, "Battery") then
                            item:setCurrentUsesFloat(args.battery)
                            car:transmitPartUsedDelta(part)
                        end

                        --This part holds fluids of some type and isn't a real container
                        if part:isContainer() and not container then
                            local wheelIndex = part:getWheelIndex()
                            if partId == "GasTank" then
                                if args.gastank then
                                    part:setContainerContentAmount(math.min(args.gastank,part:getContainerCapacity()))
                                end
                            elseif wheelIndex ~= -1 then
                                if  args.tirepsi then
                                    part:setContainerContentAmount(math.min(args.tirepsi,part:getContainerCapacity()))
                                    car:setTireInflation(wheelIndex, part:getContainerContentAmount() / part:getContainerCapacity())
                                end
                            elseif args.othertank then
                                part:setContainerContentAmount(math.min(args.othertank,part:getContainerCapacity()))
                            end
                        end

                        car:transmitPartModData(part)
                    --
                    -- End of "installed" parts
                    --
                    end
                    --
                    -- End of Precreated pinkslips
                    --
                end
            --End of real parts with real items.
            else
            --This is a part that can not be removed, we should have a condition for it if not its probably something we cant repair.
                if args.condition then
                    part:setCondition(args.condition)
                    car:transmitPartCondition(part)
                elseif args.parts and args.parts[partId] then
                    local newcondition = args.parts[partId]["Condition"] or nil
                    if newcondition then
                        part:setCondition(newcondition)
                        car:transmitPartCondition(part)
                    end
                end
            --
            --End of parts we can not remove.
            --
            end
        --
        -- End of visible parts
        --
        else
        --
        -- These parts are hidden from the mechanic overlay.
        --
            if CWTitleVehicle.getSandbox().FixNodisplay then
                part:setCondition(100)
                car:transmitPartCondition(part)
            end
            noise("Skipping "..partId..", since its set to nodisplay ")
        end
    end
    --
    --End main part loop
    --

    if args.rust then
        car:setRust(args.rust)
        car:transmitRust()
    end

    if args.blood then
        if args.blood.f > 0 then
            car:setBloodIntensity("Front",args.blood.f)
        end
        if args.blood.b > 0 then
            car:setBloodIntensity("Rear",args.blood.b)
        end
        if args.blood.l > 0 then
            car:setBloodIntensity("Left",args.blood.l)
        end
        if args.blood.r > 0 then
            car:setBloodIntensity("Right",args.blood.r)
        end
        car:transmitBlood()
    end

    if args.hotwire then
        car:setHotwired(true)
    elseif car:isHotwired() then
        car:setHotwired(false)
    end
    --Create a key and give it to the player..
    if args.makekey then
        giveKey(player, car, sq)
    end
    --Done
    return car
end

function Commands.spawnVehicleLegacy(player, args)
    print("[CarWanna]: spawnVehicleLegacy called, WARNING THIS METHOD IS OBSOLETE AND WILL BE REMOVED IN A FUTURE UPDATE!!!")
    print('[CarWanna]: Spawning Vehicle : '..args.type..' at '..player:getX()..' x '..player:getY()..' for '..player:getUsername())
    local sq = getCell():getGridSquare(player:getX(), player:getY(), 0)
    if not sq then return nil end

    if args.dir == nil then
        if player then
            args.dir = player:getDir();
        else
            args.dir = IsoDirections.S;
        end
    end

    if args.skin == nil then
        args.skin = -1
    end

    local car = addVehicle({ type = args.type, dir = args.dir, skin = args.skin }, sq)
    if not car then return nil end

    if args.enginequality then
        setEngineQuality(car,args.enginequality)
    end

    --This repairs all parts on vehicles and also adds all upgrades since "missing" upgrades are parts with 0 health...
    if args.upgrade then
        car:repair()
    end

    --Clear out part inventories of random items that spawn in when we spawn vehicles in.
    if args.clear then
        for i = 0, car:getPartCount() -1
        do
            local part = car:getPartByIndex(i)
            local container = part:getItemContainer()
            if container then
                if container:getItems():size() ~= 0 then
                    container:removeAllItems()
                end
            end
        end
    end

    --Repair parts that actually exist on the vehicle
    --NOTE: this may or may not actually work properly see above method for proper method.
    if (type(args.condition) == "number") then
        for i = 0, car:getPartCount() -1
        do
            local part = car:getPartByIndex(i)
            if part:getCondition() > 0 then
                part:setCondition(args.condition)
                car:transmitPartCondition(part)
            end
        end
    end

    --Set battery charge
    if args.battery then
        local battery = car:getPartById("Battery")
        if battery and battery:getInventoryItem() then
            battery:getInventoryItem():setCurrentUsesFloat(args.battery);
            car:transmitPartUsedDelta(battery)
        end
    end

    --Create a key and give it to the player..
    if args.makekey then
        giveKey(player, car, sq)
    end

    --Change "GasTank" fill level if value exist.
    --IF this isnt set vehicle spawns in with random amount of gas
    if args.gastank then
        local gastank = car:getPartById("GasTank")
        if gastank then
            gastank:setContainerContentAmount(args.gastank)
            car:transmitPartModData(gastank)
        end
    end

    --Change fuel storage container amount, this is normally used by trailers.
    if args.fueltank then
        for i=1, #CW_fueltankPartNames
        do
          local fueltank = car:getPartById(CW_fueltankPartNames[i])
          if fueltank then
             fueltank:setContainerContentAmount(args.fueltank)
             car:transmitPartModData(fueltank)
          end
        end
    end
    return car
end

-- Server side API, also used by the CWClaimVehicle timed action.
CWTitleVehicle.spawnVehicle = Commands.spawnVehicle

CWCommands.OnClientCommand = function(module, command, player, args)
    if module == 'CW' and Commands[command] then
        local argStr = ''
        args = args or {}
        for k,v in pairs(args) do
            argStr = argStr..' '..k..'='..tostring(v)
        end
        noise('received '..module..' '..command..' '..tostring(player)..argStr)
        Commands[command](player, args)
    end
end

Events.OnClientCommand.Add(CWCommands.OnClientCommand)
