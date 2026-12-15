--[[
    CarWanna, Multiplayer car spawning library for Project Zomboid.
    Copyright (C) 2022  Xyberviri

    Record the state of a vehicle on a player made pinkslip, and put that
    state back on the vehicle spawned from it.

    Recorded: every part (hidden "nodisplay" parts too), the part items and
    their details, part and vehicle mod data (other mods), doors, windows,
    headlight focus, radio settings, headlights, lightbar, alarm, hotwiring,
    the mechanics id, and engine quality, loudness and power.

    Not recorded:
      - items inside the vehicle: registration is blocked until every
        container is empty (CWTitleVehicle.inspectVehicle);
      - keys: a new key is made for the new vehicle when the pinkslip had one.

    Everything here runs on the server in multiplayer (and locally in single
    player). The restore happens in the same tick the vehicle is spawned, so
    clients receive the restored state in the vehicle's first full update.
--]]
require "CWShared"

CWTitleVehicle = CWTitleVehicle or {}
local CW = CWTitleVehicle

-- 1: B41 style pinkslip (visible parts only), 2: full vehicle state.
CW.DATA_VERSION = 2

local MAX_DEPTH = 20

local function noise(msg)
    CW.noise(msg)
end

--
-- Mod data copies
--

-- Copy a mod data value into a plain table that can be saved on an item.
-- Functions and Java objects can not be saved, they are left out.
local function copyValue(value, depth, seen)
    local valueType = type(value)
    if valueType == "string" or valueType == "number" or valueType == "boolean" then
        return value
    end
    if valueType ~= "table" or depth > MAX_DEPTH or seen[value] then
        return nil
    end
    seen[value] = true
    local copy = {}
    for k, v in pairs(value) do
        local keyType = type(k)
        if keyType == "string" or keyType == "number" then
            local c = copyValue(v, depth + 1, seen)
            if c ~= nil then
                copy[k] = c
            end
        end
    end
    seen[value] = nil
    return copy
end

local function isEmpty(tbl)
    for _ in pairs(tbl) do
        return false
    end
    return true
end

-- Copy of a mod data table, nil when there is nothing to keep.
function CW.copyTable(tbl)
    if type(tbl) ~= "table" then
        return nil
    end
    local copy = copyValue(tbl, 1, {})
    if not copy or isEmpty(copy) then
        return nil
    end
    return copy
end

-- Make target hold exactly what source holds (source nil empties target).
function CW.replaceTable(target, source)
    if type(target) ~= "table" then
        return
    end
    local keys = {}
    for k in pairs(target) do
        keys[#keys + 1] = k
    end
    for _, k in ipairs(keys) do
        target[k] = nil
    end
    if type(source) == "table" then
        for k, v in pairs(source) do
            local c = copyValue(v, 1, {})
            if c ~= nil then
                target[k] = c
            end
        end
    end
end

--
-- Recording
--

-- Details of an installed part item beyond its type and condition.
local function recordItem(item)
    local data = {}
    if item:getHaveBeenRepaired() ~= 0 then
        data.Repaired = item:getHaveBeenRepaired()
    end
    -- Drainable charge is kept in the part's "Delta" field.
    if not item:IsDrainable() and item:getCurrentUses() ~= 1 then
        data.Uses = item:getCurrentUses()
    end
    if item:isCustomName() then
        data.Name = item:getName()
    end
    if item:isCustomColor() then
        local color = item:getColor()
        data.Color = {
            r = color:getRedFloat(), g = color:getGreenFloat(), b = color:getBlueFloat(), a = color:getAlphaFloat(),
            red = item:getColorRed(), green = item:getColorGreen(), blue = item:getColorBlue(),
        }
    end
    if item:isCustomWeight() then
        data.Weight = item:getActualWeight()
    end
    if item:isActivated() then
        data.Activated = true
    end
    if item:hasModData() then
        data.ModData = CW.copyTable(item:getModData())
    end
    return data
end

local function recordDevice(deviceData)
    local data = {
        On = deviceData:getIsTurnedOn(),
        Channel = deviceData:getChannel(),
        Volume = deviceData:getDeviceVolume(),
        Headphone = deviceData:getHeadphoneType(),
        MicMuted = deviceData:getMicIsMuted(),
        NoTransmit = deviceData:isNoTransmit(),
    }
    local presets = deviceData:getDevicePresets()
    if presets then
        data.MaxPresets = presets:getMaxPresets()
        data.Presets = {}
        local list = presets:getPresets()
        for i = 0, list:size() - 1 do
            local entry = list:get(i)
            table.insert(data.Presets, { name = entry:getName(), frequency = entry:getFrequency() })
        end
    end
    return data
end

local function partHasItemType(part)
    return part:getItemType() ~= nil and not part:getItemType():isEmpty()
end

local function recordPart(part)
    local data = {}
    local partItem = part:getInventoryItem()

    if part:getCategory() == "nodisplay" then
        data.Hidden = true
    end

    if partHasItemType(part) then
        if not partItem then
            data.Missing = true
        else
            data.Item = partItem:getFullType()
            data.Condition = partItem:getCondition()
            if partItem:IsDrainable() then
                data.Delta = partItem:getCurrentUsesFloat()
            end
            data.ItemData = recordItem(partItem)
        end
    else
        data.Condition = part:getCondition()
    end

    data.MechanicSkill = part:getMechanicSkillInstaller()
    if part:hasModData() then
        data.ModData = CW.copyTable(part:getModData())
    end

    if not data.Missing then
        -- Fluids and air, parts with an item container hold items instead.
        if part:isContainer() and not part:getItemContainer() then
            data.Content = part:getContainerContentAmount()
        end

        local door = part:getDoor()
        if door then
            data.Door = { Open = door:isOpen(), Locked = door:isLocked(), LockBroken = door:isLockBroken() }
        end

        local window = part:getWindow()
        if window then
            data.Window = { Open = window:isOpen() }
        end

        local light = part:getLight()
        if light then
            data.Light = { Focusing = light:getFocusing() }
        end

        local deviceData = part:getDeviceData()
        if deviceData then
            data.Device = recordDevice(deviceData)
        end
    end

    return data
end

--[[
    Write everything needed to rebuild the vehicle into the pinkslip's mod data.
    Missing and Broken only count the parts players can see and repair.
--]]
function CW.recordVehicle(modData, vehicle)
    modData.CWDataVersion = CW.DATA_VERSION
    modData.VehicleID = vehicle:getScript():getFullName()
    modData.VehicleName = CW.getVehicleName(vehicle)
    modData.Skin = vehicle:getSkinIndex()
    modData.Rust = vehicle:getRust()
    modData.BloodF = vehicle:getBloodIntensity("Front")
    modData.BloodB = vehicle:getBloodIntensity("Rear")
    modData.BloodL = vehicle:getBloodIntensity("Left")
    modData.BloodR = vehicle:getBloodIntensity("Right")

    modData.ColorH = vehicle:getColorHue()
    modData.ColorS = vehicle:getColorSaturation()
    modData.ColorV = vehicle:getColorValue()

    modData.HotWired = vehicle:isHotwired()
    modData.EngineQuality = vehicle:getEngineQuality()
    modData.EngineLoudness = vehicle:getEngineLoudness()
    modData.EnginePower = vehicle:getEnginePower()

    modData.State = {
        HotwiredBroken = vehicle:isHotwiredBroken(),
        Alarmed = vehicle:isAlarmed(),
        HeadlightsOn = vehicle:getHeadlightsOn(),
        LightbarLights = vehicle:getLightbarLightsMode(),
        LightbarSiren = vehicle:getLightbarSirenMode(),
        MechanicalID = vehicle:getMechanicalID(),
        PreviouslyEntered = vehicle:isPreviouslyEntered(),
        PreviouslyMoved = vehicle:isPreviouslyMoved(),
    }

    if vehicle:hasModData() then
        modData.VehicleModData = CW.copyTable(vehicle:getModData())
    end

    local parts = {}
    local missingParts = 0
    local brokenParts = 0
    for i = 0, vehicle:getPartCount() - 1 do
        local part = vehicle:getPartByIndex(i)
        local data = recordPart(part)
        parts[part:getId()] = data

        if not data.Hidden then
            if data.Missing then
                missingParts = missingParts + 1
            elseif (data.Condition or 100) < 100 or part:getCondition() < 100 then
                brokenParts = brokenParts + 1
            end
        end
    end
    modData.Parts = parts
    modData.Missing = missingParts
    modData.Broken = brokenParts
end

--
-- Restoring
--

local function restoreItem(item, data)
    if data.Repaired then
        item:setHaveBeenRepaired(data.Repaired)
    end
    if data.Uses and not item:IsDrainable() then
        item:setCurrentUses(data.Uses)
    end
    if data.Name then
        item:setName(data.Name)
        item:setCustomName(true)
    end
    if data.Color then
        local c = data.Color
        item:setColor(Color.new(c.r or 1, c.g or 1, c.b or 1, c.a or 1))
        if c.red then item:setColorRed(c.red) end
        if c.green then item:setColorGreen(c.green) end
        if c.blue then item:setColorBlue(c.blue) end
        item:setCustomColor(true)
    end
    if data.Weight then
        item:setActualWeight(data.Weight)
        item:setCustomWeight(true)
    end
    item:setActivated(data.Activated == true)
    CW.replaceTable(item:getModData(), data.ModData)
end

local function restoreDevice(deviceData, data)
    local presets = deviceData:getDevicePresets()
    if presets and data.Presets then
        if data.MaxPresets then
            presets:setMaxPresets(data.MaxPresets)
        end
        while presets:getPresets():size() > 0 do
            presets:removePreset(0)
        end
        for _, preset in ipairs(data.Presets) do
            presets:addPreset(preset.name, preset.frequency)
        end
    end
    if data.Volume then deviceData:setDeviceVolume(data.Volume) end
    if data.Headphone then deviceData:setHeadphoneType(data.Headphone) end
    if data.MicMuted ~= nil then deviceData:setMicIsMuted(data.MicMuted) end
    if data.NoTransmit ~= nil then deviceData:setNoTransmit(data.NoTransmit) end
    if data.Channel then deviceData:setChannel(data.Channel, false) end
    -- Needs the battery, so this runs after every part is back.
    if data.On ~= nil then deviceData:setIsTurnedOn(data.On) end
end

-- Headlight focus can only be stepped: 1, 4, 10, 30, 100, 0. Any other value
-- is the vehicle script's default, which the new vehicle already has.
local FOCUS_STEPS = { [1] = true, [4] = true, [10] = true, [30] = true, [100] = true, [0] = true }

local function restoreLightFocus(light, focusing)
    if light:getFocusing() == focusing or not FOCUS_STEPS[focusing] then
        return
    end
    -- Down to 1, then up until it matches.
    for _ = 1, 6 do
        if light:getFocusing() == focusing or not light:canFocusingDown() then
            break
        end
        light:setFocusingDown()
    end
    for _ = 1, 6 do
        if light:getFocusing() == focusing or not light:canFocusingUp() then
            return
        end
        light:setFocusingUp()
    end
end

function CW.removePartItem(car, part)
    if not part:getInventoryItem() then
        return
    end
    noise("removing " .. part:getId() .. ", part is not on the pinkslip.")
    part:setInventoryItem(nil)
    -- Make advanced vehicles like KI5 work
    local tbl = part:getTable("uninstall")
    if tbl and tbl.complete then
        VehicleUtils.callLua(tbl.complete, car, part)
    end
    car:transmitPartItem(part)
end

function CW.installPartItem(car, part, fullType)
    local current = part:getInventoryItem()
    if current and current:getFullType() == fullType then
        noise(fullType .. " already installed.")
        return current
    end

    if current then
        noise("swapping " .. current:getFullType() .. " for " .. fullType)
        part:setInventoryItem(nil)
        car:transmitPartItem(part)
    else
        noise("Installing " .. fullType)
    end

    local item = instanceItem(fullType)
    if not item then
        print("[CarWanna]: Part item " .. tostring(fullType) .. " does not exist, " .. part:getId() .. " left empty.")
        return nil
    end
    part:setInventoryItem(item)
    local tbl = part:getTable("install")
    if tbl and tbl.complete then
        VehicleUtils.callLua(tbl.complete, car, part)
    end
    car:transmitPartItem(part)
    return item
end

--[[
    Put one recorded part back. clear empties the random loot a fresh vehicle
    spawns with. full is true for pinkslips that recorded everything
    (CWDataVersion 2), older pinkslips only restore what they recorded.
    Radios are done later by restoreDevices, they need the battery.
--]]
function CW.restorePart(car, part, data, clear, full)
    local item = nil
    if partHasItemType(part) then
        if data.Missing or not data.Item then
            CW.removePartItem(car, part)
        else
            item = CW.installPartItem(car, part, data.Item)
        end
    end

    if data.MechanicSkill then
        part:setMechanicSkillInstaller(data.MechanicSkill)
    end
    if full then
        CW.replaceTable(part:getModData(), data.ModData)
    end

    -- Nothing else to restore on an empty part slot.
    if partHasItemType(part) and not item then
        car:transmitPartModData(part)
        return
    end

    if data.Condition then
        part:setCondition(data.Condition)
        car:transmitPartCondition(part)
    end

    if item then
        if data.ItemData then
            restoreItem(item, data.ItemData)
        end
        if data.Delta and item:IsDrainable() then
            item:setCurrentUsesFloat(data.Delta)
            car:transmitPartUsedDelta(part)
        end
    end

    -- Parts that hold things typically spawn with stuff, clear it.
    local container = part:getItemContainer()
    if clear and container and not container:getItems():isEmpty() then
        container:removeAllItems()
    end

    -- Gas, air and other fluids
    if data.Content then
        part:setContainerContentAmount(data.Content)
        local wheelIndex = part:getWheelIndex()
        if wheelIndex ~= -1 then
            noise("Setting tire pressure at index " .. wheelIndex)
            car:setTireInflation(wheelIndex, part:getContainerContentAmount() / part:getContainerCapacity())
        end
    end

    local door = part:getDoor()
    if door then
        if data.Door then
            door:setOpen(data.Door.Open == true)
            door:setLocked(data.Door.Locked == true)
            door:setLockBroken(data.Door.LockBroken == true)
        elseif door:isLockBroken() then
            -- Older pinkslips: a fresh spawn can roll a broken lock.
            noise("Fixing door at " .. part:getId())
            door:setLockBroken(false)
        end
        car:transmitPartDoor(part)
    end

    local window = part:getWindow()
    if window and data.Window then
        local open = data.Window.Open == true
        window:setOpen(open)
        window:setOpenDelta(open and 1 or 0)
        car:transmitPartWindow(part)
    end

    local light = part:getLight()
    if light and data.Light and data.Light.Focusing then
        restoreLightFocus(light, data.Light.Focusing)
    end

    car:transmitPartModData(part)
end

-- Radio settings, after every part is back so the battery can power them.
function CW.restoreDevices(car, parts)
    if not parts then
        return
    end
    for i = 0, car:getPartCount() - 1 do
        local part = car:getPartByIndex(i)
        local data = parts[part:getId()]
        local deviceData = part:getDeviceData()
        if data and data.Device and deviceData and part:getInventoryItem() then
            restoreDevice(deviceData, data.Device)
        end
    end
end

--[[
    Set the engine. setEngineFeature scales the loudness it is given (by
    1/2.7, rounded down), so step the value until the engine reports the
    loudness we want.
--]]
function CW.setEngine(car, quality, loudness, power)
    quality = math.max(0, math.min(100, quality))
    power = power or car:getScript():getEngineForce()
    if not loudness then
        local scriptLoudness = car:getScript():getEngineLoudness() or 100
        car:setEngineFeature(quality, math.floor(scriptLoudness * (SandboxVars.ZombieAttractionMultiplier or 1)), power)
        car:transmitEngine()
        return
    end

    local raw = math.floor(loudness * 2.7 + 0.5)
    for _ = 1, 4 do
        car:setEngineFeature(quality, raw, power)
        local current = car:getEngineLoudness()
        if current == loudness then
            break
        end
        raw = raw + ((current < loudness) and 1 or -1)
    end
    car:transmitEngine()
end

-- Vehicle wide state recorded in modData.State.
function CW.restoreVehicleState(car, state)
    if type(state) ~= "table" then
        return
    end
    if state.HotwiredBroken ~= nil then car:setHotwiredBroken(state.HotwiredBroken) end
    if state.Alarmed ~= nil then car:setAlarmed(state.Alarmed) end
    if state.HeadlightsOn ~= nil then car:setHeadlightsOnSilently(state.HeadlightsOn) end
    if state.LightbarLights then car:setLightbarLightsMode(state.LightbarLights) end
    if state.LightbarSiren then car:setLightbarSirenMode(state.LightbarSiren) end
    if state.MechanicalID then car:setMechanicalID(state.MechanicalID) end
    if state.PreviouslyEntered ~= nil then car:setPreviouslyEntered(state.PreviouslyEntered) end
    if state.PreviouslyMoved ~= nil then car:setPreviouslyMoved(state.PreviouslyMoved) end
end

-- Other mods' data on the vehicle.
function CW.restoreVehicleModData(car, modData)
    if type(modData) ~= "table" then
        return
    end
    CW.replaceTable(car:getModData(), modData)
end
