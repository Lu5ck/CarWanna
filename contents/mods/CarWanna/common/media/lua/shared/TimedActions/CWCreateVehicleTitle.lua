--[[
    CarWanna, Multiplayer car spawning library for Project Zomboid.
    Copyright (C) 2022  Xyberviri

    Turn a vehicle into a player made pinkslip (Base.AutoTitle).

    Build 42: the action lives in shared so complete() runs on the server in
    multiplayer (and locally in single player). The server re-inspects the
    vehicle, creates the pinkslip, takes the key and form, and removes the
    vehicle.
--]]
require "TimedActions/ISBaseTimedAction"
require "CWShared"
require "CWVehicleData"

CWCreateVehicleTitle = ISBaseTimedAction:derive("CWCreateVehicleTitle")

function CWCreateVehicleTitle:isValid()
    if not self.vehicle or self.vehicle:isRemovedFromWorld() then
        return false
    end
    -- The client already checked this to build the menu, the server checks it again.
    if not isClient() then
        return CWTitleVehicle.canRegisterVehicle(self.character, self.vehicle)
    end
    return true
end

function CWCreateVehicleTitle:waitToStart()
    self.character:faceThisObject(self.vehicle)
    return self.character:shouldBeTurning()
end

function CWCreateVehicleTitle:update()
    self.character:faceThisObject(self.vehicle)
    self.character:setMetabolicTarget(Metabolics.LightDomestic)
    if not self.character:getEmitter():isPlaying(self.sound) then
        self.sound = self.character:playSound("CreatePinkSlip")
    end
end

function CWCreateVehicleTitle:start()
    self:setActionAnim("VehicleWorkOnMid")
    self.sound = self.character:playSound("CreatePinkSlip")
end

function CWCreateVehicleTitle:stopSound()
    if self.sound and self.sound ~= 0 then
        self.character:getEmitter():stopSound(self.sound)
    end
end

function CWCreateVehicleTitle:stop()
    self:stopSound()
    ISBaseTimedAction.stop(self)
end

function CWCreateVehicleTitle:perform()
    self:stopSound()
    ISBaseTimedAction.perform(self)
end

local function removeItem(item)
    local container = item:getContainer()
    if container then
        container:Remove(item)
        sendRemoveItemFromContainer(container, item)
    end
end

function CWCreateVehicleTitle:complete()
    local character = self.character
    local vehicle = self.vehicle
    if not vehicle or vehicle:isRemovedFromWorld() then
        return false
    end

    if not CWTitleVehicle.canRegisterVehicle(character, vehicle) then
        print("[CarWanna]: " .. tostring(character:getUsername()) .. " tried to register " .. vehicle:getScript():getFullName() .. " but it failed the vehicle inspection.")
        return false
    end

    local inventory = character:getInventory()
    local pinkSlip = instanceItem(CWTitleVehicle.PLAYER_PINKSLIP)
    if not pinkSlip then
        print("[CarWanna]: Could not create " .. CWTitleVehicle.PLAYER_PINKSLIP)
        return false
    end

    local pinkSlipModData = pinkSlip:getModData()
    CWTitleVehicle.recordVehicle(pinkSlipModData, vehicle)
    pinkSlip:setName("PinkSlip: " .. pinkSlipModData["VehicleName"] .. " (used)")
    pinkSlip:setCustomName(true)

    local key = inventory:haveThisKeyId(vehicle:getKeyId())
    if key then
        pinkSlipModData["HasKey"] = true
        removeItem(key)
    end

    --Get rid of the form if required.
    if CWTitleVehicle.getSandbox().NeedForm then
        local form = inventory:getFirstTypeRecurse("AutoForm")
        if form then
            removeItem(form)
        end
    end

    --Give the player the pinkSlip
    inventory:AddItem(pinkSlip)
    sendAddItemToContainer(inventory, pinkSlip)

    print("[CarWanna]: " .. tostring(character:getUsername()) .. " registered " .. pinkSlipModData["VehicleID"] .. " into a pinkslip.")
    -- Remove the vehicle
    vehicle:permanentlyRemove()

    if UdderlyVehicleRespawn and UdderlyVehicleRespawn.SpawnRandomVehicleAtRandomZoneInRandomCell and CWTitleVehicle.getSandbox().UdderlyRespawn then
        UdderlyVehicleRespawn.SpawnRandomVehicleAtRandomZoneInRandomCell()
    end

    return true
end

function CWCreateVehicleTitle:getDuration()
    if self.character:isTimedActionInstant() then
        return 1
    end
    return 600
end

function CWCreateVehicleTitle:new(character, vehicle)
    local o = {}
    setmetatable(o, self)
    self.__index = self
    o.stopOnWalk = true
    o.stopOnRun = true
    o.character = character
    o.vehicle = vehicle
    o.maxTime = o:getDuration()
    return o
end
