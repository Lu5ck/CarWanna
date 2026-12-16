--[[
    CarWanna, Multiplayer car spawning library for Project Zomboid.
    Copyright (C) 2022  Xyberviri

    Claim a pinkslip: turn any item tagged carwanna:pinkslip back into its
    vehicle. This replaces the Build 41 "Claim Vehicle" recipe.

    complete() runs on the server in multiplayer (and locally in single
    player): it spawns the vehicle and only then takes the pinkslip.
--]]
require "TimedActions/ISBaseTimedAction"
require "CWShared"

CWClaimVehicle = ISBaseTimedAction:derive("CWClaimVehicle")

function CWClaimVehicle:isValid()
    if not self.item or not self.character:getInventory():contains(self.item) then
        return false
    end
    return CWTitleVehicle.canClaimHere(self.character)
end

function CWClaimVehicle:update()
    self.character:setMetabolicTarget(Metabolics.LightDomestic)
end

function CWClaimVehicle:start()
    self:setActionAnim("Craft")
    self.sound = self.character:playSound("CreatePinkSlip")
end

function CWClaimVehicle:stopSound()
    if self.sound and self.sound ~= 0 then
        self.character:getEmitter():stopSound(self.sound)
    end
end

function CWClaimVehicle:stop()
    self:stopSound()
    ISBaseTimedAction.stop(self)
end

function CWClaimVehicle:perform()
    self:stopSound()
    ISBaseTimedAction.perform(self)
end

-- Tell the player why nothing happened. Returning false rejects the action.
function CWClaimVehicle:fail(reason)
    print("[CarWanna]: " .. tostring(self.character:getUsername()) .. " could not claim " .. tostring(self.item and self.item:getFullType()) .. ": " .. reason)
    if isServer() then
        sendServerCommand(self.character, "CW", "claimFailed", { reason = reason })
    else
        CWTitleVehicle.sayClaimFailed(self.character, reason)
    end
    return false
end

function CWClaimVehicle:complete()
    local character = self.character
    local item = self.item

    if not item or not character:getInventory():contains(item) then
        return self:fail("missing")
    end
    if not CWTitleVehicle.isPinkSlipValid(item) then
        return self:fail("invalid")
    end
    if not CWTitleVehicle.canClaimHere(character) then
        return self:fail("outside")
    end
    if not CWTitleVehicle.spawnVehicle then
        return self:fail("noserver")
    end

    local request = CWTitleVehicle.buildSpawnRequest(character, item)
    local vehicle = CWTitleVehicle.spawnVehicle(character, request)
    if not vehicle then
        return self:fail("spawn")
    end

    CWTitleVehicle.triggerEvent(CWTitleVehicle.EVENT_CLAIMED, character, vehicle, item)

    CWTitleVehicle.removeItem(item)
    return true
end

function CWClaimVehicle:getDuration()
    if self.character:isTimedActionInstant() then
        return 1
    end
    return 50
end

function CWClaimVehicle:new(character, item)
    local o = {}
    setmetatable(o, self)
    self.__index = self
    o.stopOnWalk = true
    o.stopOnRun = true
    o.character = character
    o.item = item
    o.maxTime = o:getDuration()
    return o
end
