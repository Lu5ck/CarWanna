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

    Shared helpers used by the client UI, the timed actions (which run their
    complete() on the server in multiplayer) and the server code.
--]]

CWTitleVehicle = CWTitleVehicle or {}
CWTitleVehicle.UI = CWTitleVehicle.UI or {}
CWTitleVehicle.PartWhitelist = CWTitleVehicle.PartWhitelist or {}
CWTitleVehicle.VehicleBlacklist = CWTitleVehicle.VehicleBlacklist or {}

-- Registered in media/registries.lua
CWTitleVehicle.PINKSLIP_TAG = "carwanna:pinkslip"
CWTitleVehicle.PLAYER_PINKSLIP = "Base.AutoTitle"
CWTitleVehicle.REGISTRATION_FORM = "Base.AutoForm"

CWTitleVehicle.wantNoise = getDebug() or false

function CWTitleVehicle.noise(msg)
    if CWTitleVehicle.wantNoise then
        print('[CarWanna]: ' .. tostring(msg))
    end
end
local noise = CWTitleVehicle.noise

function CWTitleVehicle.getSandbox()
    return (SandboxVars and SandboxVars.CarWanna) or {}
end

-- Unknown item script parameters end up in the item mod data as strings or
-- numbers, so "HasKey = false" is the string "false". Treat those correctly.
function CWTitleVehicle.toBool(value)
    if type(value) == "string" then
        value = string.lower(value)
        return value == "true" or value == "1" or value == "yes"
    elseif type(value) == "number" then
        return value ~= 0
    end
    return value == true
end

function CWTitleVehicle.splitList(str)
    local result = {}
    if type(str) ~= "string" then return result end
    for entry in string.gmatch(str, "[^;]+") do
        entry = string.match(entry, "^%s*(.-)%s*$")
        if entry and entry ~= "" then
            table.insert(result, entry)
        end
    end
    return result
end

-- Build the part whitelist and vehicle blacklist from the sandbox options.
-- Other mods may add entries to these tables directly, so only add to them.
function CWTitleVehicle.refreshLists()
    local sandbox = CWTitleVehicle.getSandbox()
    for _, v in ipairs(CWTitleVehicle.splitList(sandbox.PartWhiteList)) do
        CWTitleVehicle.PartWhitelist[v] = true
    end
    for _, v in ipairs(CWTitleVehicle.splitList(sandbox.VehicleBlacklist)) do
        CWTitleVehicle.VehicleBlacklist[v] = true
    end
    CWTitleVehicle.listsBuilt = SandboxVars ~= nil
end

local function ensureLists()
    if not CWTitleVehicle.listsBuilt then
        CWTitleVehicle.refreshLists()
    end
end

function CWTitleVehicle.getPinkSlipTag()
    return ItemTag.get(ResourceLocation.of(CWTitleVehicle.PINKSLIP_TAG))
end

function CWTitleVehicle.isPinkSlip(item)
    if not item or not instanceof(item, "InventoryItem") then return false end
    local tag = CWTitleVehicle.getPinkSlipTag()
    return tag ~= nil and item:hasTag(tag)
end

function CWTitleVehicle.isPlayerPinkSlip(item)
    return item ~= nil and item:getFullType() == CWTitleVehicle.PLAYER_PINKSLIP
end

function CWTitleVehicle.getVehicleScript(vehicleID)
    if type(vehicleID) ~= "string" or vehicleID == "" then return nil end
    return getScriptManager():getVehicle(vehicleID)
end

-- A pinkslip is usable when it points at a vehicle script that exists.
function CWTitleVehicle.isPinkSlipValid(item)
    if not CWTitleVehicle.isPinkSlip(item) then return false end
    return CWTitleVehicle.getVehicleScript(item:getModData().VehicleID) ~= nil
end

function CWTitleVehicle.isAdmin(player)
    if not player then return false end
    local role = player:getRole()
    return role ~= nil and role:hasCapability(Capability.ManipulateVehicle)
end

-- Vehicles are claimed outside, on the ground floor, on foot.
function CWTitleVehicle.canClaimHere(player)
    if not player then return false end
    if player:getVehicle() then return false end
    return player:isOutside() and math.floor(player:getZ()) == 0
end

function CWTitleVehicle.getVehicleName(vehicle)
    return getText("IGUI_VehicleName" .. vehicle:getScript():getName())
end

local function hasPassengers(vehicle)
    for i = 0, vehicle:getMaxPassengers() - 1 do
        if vehicle:getCharacter(i) then
            return true
        end
    end
    return false
end

local function printPartNoise(part, partItem, partId)
    if partItem then
        print("Part ID: " .. partId)
        print("Item Type: " .. partItem:getFullType())
        print("Item Name: " .. partItem:getName())
        if partItem:IsDrainable() then
            print("Drainable: " .. partItem:getCurrentUsesFloat())
        end
        local container = part:getItemContainer()
        if container then
            print("Container: " .. container:getItems():size())
        end
        if not container and part:isContainer() then
            print("Content: " .. part:getContainerContentAmount())
        end
    else
        print("Part ID: " .. partId)
        if part:getItemType() and not part:getItemType():isEmpty() then
            print("Item Type: MISSING")
        else
            print("Item Type: nopart")
        end
    end
end

--[[
    Inspect a vehicle for registration (turning it into a pinkslip).
    Used by the context menu tooltip on the client, and by the timed action
    on the server so the checks can not be skipped by a modified client.

    report.hidden       : the option should not be offered at all
    report.notAvailable : registration is blocked (after admin override)

    quiet skips the debug part dump, used by the per tick validation.
--]]
function CWTitleVehicle.inspectVehicle(player, vehicle, quiet)
    ensureLists()
    local sandbox = CWTitleVehicle.getSandbox()
    local report = {
        missingParts = {},
        brokenParts = {},
        containerHasItems = {},
        notAvailable = false,
        hidden = false,
    }

    if not sandbox.EnableRegistration or not vehicle or vehicle:isRemovedFromWorld() then
        report.hidden = true
        return report
    end

    local scriptName = string.lower(vehicle:getScriptName() or "")
    if string.find(scriptName, "burnt") or string.find(scriptName, "smashed") then
        report.hidden = true
        return report
    end

    if sandbox.NeedForm and not player:getInventory():containsTypeRecurse("AutoForm") then
        report.hidden = true
        return report
    end

    if hasPassengers(vehicle) then
        report.hidden = true
        return report
    end

    if Valhalla and Valhalla.VehicleClaims then
        local ownerData = Valhalla.VehicleClaims:getOwner(vehicle)
        if ownerData then
            report.owner = ownerData
            report.notAvailable = true
        end
    end

    report.hasKey = player:getInventory():haveThisKeyId(vehicle:getKeyId()) ~= nil
    if not report.hasKey and sandbox.MustHaveKey then
        report.keyBlocks = true
        report.notAvailable = true
    end

    report.hotwired = vehicle:isHotwired()
    if report.hotwired and not sandbox.AllowHotwire then
        report.hotwireBlocks = true
        report.notAvailable = true
    end

    local minCondition = sandbox.MinmumCondition or 100
    for i = 0, vehicle:getPartCount() - 1 do
        local part = vehicle:getPartByIndex(i)
        local partItem = part:getInventoryItem()
        local partId = part:getId()

        if CWTitleVehicle.wantNoise and not quiet then
            printPartNoise(part, partItem, partId)
        end

        -- nodisplay parts can not be repaired
        if part:getCategory() ~= "nodisplay" then
            if part:getItemType() and not part:getItemType():isEmpty() and not partItem then
                -- "Real" part, not installed
                if not CWTitleVehicle.PartWhitelist[partId] then
                    table.insert(report.missingParts, partId)
                end
            elseif part:getCondition() < minCondition and not CWTitleVehicle.PartWhitelist[partId] then
                -- Part with damage
                table.insert(report.brokenParts, partId)
            end
        end

        -- Items are never stored on the pinkslip, every part (hidden ones too) must be empty.
        local container = part:getItemContainer()
        local deviceData = part:getDeviceData()
        if (container and not container:getItems():isEmpty()) or (deviceData and deviceData:hasMedia()) then
            table.insert(report.containerHasItems, partId)
        end
    end

    local animals = vehicle:getAnimals()
    report.hasAnimals = animals ~= nil and not animals:isEmpty()

    if #report.missingParts > 0 and sandbox.MustHaveAllParts then
        report.notAvailable = true
    end
    if #report.brokenParts > 0 then
        report.notAvailable = true
    end

    report.fullType = vehicle:getScript():getFullName()
    if CWTitleVehicle.VehicleBlacklist[report.fullType] then
        report.blacklisted = true
        report.notAvailable = true
    end

    if report.notAvailable and sandbox.AdminOverride and CWTitleVehicle.isAdmin(player) then
        report.adminOverride = true
        report.notAvailable = false
    end

    -- Always on and not covered by the admin override: anything left inside would be deleted.
    if #report.containerHasItems > 0 or report.hasAnimals then
        report.itemsBlock = true
        report.adminOverride = nil
        report.notAvailable = true
    end

    return report
end

function CWTitleVehicle.canRegisterVehicle(player, vehicle)
    local report = CWTitleVehicle.inspectVehicle(player, vehicle, true)
    return not report.hidden and not report.notAvailable
end

--[[
    Turn the data stored on a pinkslip into the arguments for spawnVehicle.
    See README.md for the meaning of each pinkslip parameter.
--]]
function CWTitleVehicle.buildSpawnRequest(player, pinkslip)
    local toBool = CWTitleVehicle.toBool
    local modData = pinkslip:getModData()
    local request = { type = modData.VehicleID }

    if modData.Parts then
        -- Player created pinkslip (see CWVehicleData.lua)
        request.parts = modData.Parts
        request.fullstate = (tonumber(modData.CWDataVersion) or 1) >= 2
        request.state = modData.State
        request.moddata = modData.VehicleModData
    else
        -- Premade pinkslip
        if type(modData.Condition) == "number" then
            request.condition = modData.Condition
        end
        if type(modData.GasTank) == "number" then
            request.gastank = modData.GasTank
        end
        if type(modData.TirePSI) == "number" then
            request.tirepsi = modData.TirePSI
        end
        if type(modData.OtherTank) == "number" or type(modData.FuelTank) == "number" then
            request.othertank = modData.OtherTank or modData.FuelTank
        end
        if type(modData.Battery) == "number" then
            request.battery = modData.Battery
        end
        if toBool(modData.Upgraded) then
            request.upgrade = true
        end
    end

    -- Both kinds of pinkslip from here down
    if modData.ColorH and modData.ColorS and modData.ColorV then
        request.color = { h = modData.ColorH, s = modData.ColorS, v = modData.ColorV }
    end
    if modData.BloodF or modData.BloodB or modData.BloodL or modData.BloodR then
        request.blood = {
            f = modData.BloodF or 0,
            b = modData.BloodB or 0,
            l = modData.BloodL or 0,
            r = modData.BloodR or 0,
        }
    end
    if type(modData.EngineQuality) == "number" then
        request.enginequality = modData.EngineQuality
    end
    if type(modData.EngineLoudness) == "number" then
        request.engineloudness = modData.EngineLoudness
    end
    if type(modData.EnginePower) == "number" then
        request.enginepower = modData.EnginePower
    end
    if type(modData.Rust) == "number" then
        request.rust = modData.Rust
    end
    if type(modData.Skin) == "number" then
        request.skin = modData.Skin
    end
    if toBool(modData.HasKey) then
        request.makekey = true
    end
    if toBool(modData.HotWired) then
        request.hotwire = true
    end

    request.x = player:getX()
    request.y = player:getY()
    request.dir = player:getDir()
    request.clear = true
    return request
end

local claimFailedText = {
    outside = "IGUI_CW_Claim_Outside",
    invalid = "IGUI_CW_Tooltip_Invalid",
    spawn = "IGUI_CW_Claim_NoRoom",
}

-- Feedback when a pinkslip could not be claimed.
function CWTitleVehicle.sayClaimFailed(player, reason)
    if not player then return end
    player:Say(getText(claimFailedText[reason] or "IGUI_CW_Claim_Failed"))
end

Events.OnInitGlobalModData.Add(CWTitleVehicle.refreshLists)

noise("shared loaded")
