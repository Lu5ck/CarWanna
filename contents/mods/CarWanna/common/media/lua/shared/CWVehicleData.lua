--[[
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

-- Format of the data recorded on a player made pinkslip (DataVersion).
-- Raise it when the format changes so older pinkslips can be told apart.
CWTitleVehicle.DATA_VERSION = 1

CWTitleVehicle.COPY_MAX_DEPTH = 20

--
-- Mod data copies
--

-- Copy a mod data value into a plain table that can be saved on an item.
-- Functions and Java objects can not be saved, they are left out.
function CWTitleVehicle.copyValue(value, depth, seen)
    local valueType = type(value)
    if valueType == "string" or valueType == "number" or valueType == "boolean" then
        return value
    end
    if valueType ~= "table" or depth > CWTitleVehicle.COPY_MAX_DEPTH or seen[value] then
        return nil
    end
    seen[value] = true
    local copy = {}
    for k, v in pairs(value) do
        local keyType = type(k)
        if keyType == "string" or keyType == "number" then
            local c = CWTitleVehicle.copyValue(v, depth + 1, seen)
            if c ~= nil then
                copy[k] = c
            end
        end
    end
    seen[value] = nil
    return copy
end

function CWTitleVehicle.isTableEmpty(tbl)
    for _ in pairs(tbl) do
        return false
    end
    return true
end

-- Copy of a mod data table, nil when there is nothing to keep.
function CWTitleVehicle.copyTable(tbl)
    if type(tbl) ~= "table" then
        return nil
    end
    local copy = CWTitleVehicle.copyValue(tbl, 1, {})
    if not copy or CWTitleVehicle.isTableEmpty(copy) then
        return nil
    end
    return copy
end

-- Make target hold exactly what source holds (source nil empties target).
function CWTitleVehicle.replaceTable(target, source)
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
            local c = CWTitleVehicle.copyValue(v, 1, {})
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
function CWTitleVehicle.recordItem(item)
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
        data.ModData = CWTitleVehicle.copyTable(item:getModData())
    end
    return data
end

function CWTitleVehicle.recordDevice(deviceData)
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

function CWTitleVehicle.recordPart(part)
    local data = {}
    local partItem = part:getInventoryItem()

    if part:getCategory() == "nodisplay" then
        data.Hidden = true
    end

    if CWTitleVehicle.partHasItemType(part) then
        if not partItem then
            data.Missing = true
        else
            data.Item = partItem:getFullType()
            data.Condition = partItem:getCondition()
            if partItem:IsDrainable() then
                data.Delta = partItem:getCurrentUsesFloat()
            end
            data.ItemData = CWTitleVehicle.recordItem(partItem)
        end
    else
        data.Condition = part:getCondition()
    end

    data.MechanicSkill = part:getMechanicSkillInstaller()
    if part:hasModData() then
        data.ModData = CWTitleVehicle.copyTable(part:getModData())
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
            data.Device = CWTitleVehicle.recordDevice(deviceData)
        end
    end

    return data
end

--[[
    Write everything needed to rebuild the vehicle into data, the pinkslip's
    CarWanna table (CWTitleVehicle.newPinkSlipData, modData.CarWanna).
    Missing and Broken only count the parts players can see and repair.
--]]
function CWTitleVehicle.recordVehicle(data, vehicle)
    data.DataVersion = CWTitleVehicle.DATA_VERSION
    data.VehicleID = vehicle:getScript():getFullName()
    data.VehicleName = CWTitleVehicle.getVehicleName(vehicle)
    data.Skin = vehicle:getSkinIndex()
    data.Rust = vehicle:getRust()
    data.BloodF = vehicle:getBloodIntensity("Front")
    data.BloodB = vehicle:getBloodIntensity("Rear")
    data.BloodL = vehicle:getBloodIntensity("Left")
    data.BloodR = vehicle:getBloodIntensity("Right")

    data.ColorH = vehicle:getColorHue()
    data.ColorS = vehicle:getColorSaturation()
    data.ColorV = vehicle:getColorValue()

    data.HotWired = vehicle:isHotwired()
    data.EngineQuality = vehicle:getEngineQuality()
    data.EngineLoudness = vehicle:getEngineLoudness()
    data.EnginePower = vehicle:getEnginePower()

    data.State = {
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
        data.VehicleModData = CWTitleVehicle.copyTable(vehicle:getModData())
    end

    local parts = {}
    local missingParts = 0
    local brokenParts = 0
    for i = 0, vehicle:getPartCount() - 1 do
        local part = vehicle:getPartByIndex(i)
        local data = CWTitleVehicle.recordPart(part)
        parts[part:getId()] = data

        if not data.Hidden then
            if data.Missing then
                missingParts = missingParts + 1
            elseif (data.Condition or 100) < 100 or part:getCondition() < 100 then
                brokenParts = brokenParts + 1
            end
        end
    end
    data.Parts = parts
    data.Missing = missingParts
    data.Broken = brokenParts
end

--
-- Restoring
--

function CWTitleVehicle.restoreItem(item, data)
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
    CWTitleVehicle.replaceTable(item:getModData(), data.ModData)
end

function CWTitleVehicle.restoreDevice(deviceData, data)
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
CWTitleVehicle.FOCUS_STEPS = { [1] = true, [4] = true, [10] = true, [30] = true, [100] = true, [0] = true }

function CWTitleVehicle.restoreLightFocus(light, focusing)
    if light:getFocusing() == focusing or not CWTitleVehicle.FOCUS_STEPS[focusing] then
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

--
-- Part helpers, also used for premade pinkslips and the spawnVehicle command
--

-- Fresh vehicles spawn with random loot in their containers.
function CWTitleVehicle.clearPartContainer(part)
    local container = part:getItemContainer()
    if container and not container:getItems():isEmpty() then
        container:removeAllItems()
    end
end

-- Gas, air and other fluids held by the part itself (not an item container).
function CWTitleVehicle.setPartContent(car, part, amount)
    part:setContainerContentAmount(math.min(amount, part:getContainerCapacity()))
    local wheelIndex = part:getWheelIndex()
    if wheelIndex ~= -1 then
        CWTitleVehicle.noise("Setting tire pressure at index " .. wheelIndex)
        car:setTireInflation(wheelIndex, part:getContainerContentAmount() / part:getContainerCapacity())
    end
end

-- Charge of a drainable part item, the battery.
function CWTitleVehicle.setPartCharge(car, part, charge)
    local item = part:getInventoryItem()
    if item and item:IsDrainable() then
        item:setCurrentUsesFloat(charge)
        car:transmitPartUsedDelta(part)
    end
end

-- A fresh spawn can roll a broken door lock.
function CWTitleVehicle.fixDoorLock(car, part)
    local door = part:getDoor()
    if door and door:isLockBroken() then
        CWTitleVehicle.noise("Fixing door at " .. part:getId())
        door:setLockBroken(false)
        car:transmitPartDoor(part)
    end
end

--[[
    Take the item off a part the way vanilla's uninstall action does
    (ISUninstallVehiclePart:complete), without the skill roll: the part's
    uninstall function gets the removed item, which is then discarded.
    Returns the removed item.
--]]
function CWTitleVehicle.removePartItem(car, part)
    local item = part:getInventoryItem()
    if not item then
        return nil
    end
    CWTitleVehicle.noise("removing " .. item:getFullType() .. " from " .. part:getId())
    if instanceof(item, "Radio") and item:getDeviceData() ~= nil then
        if part:getDeviceData() == nil then
            part:createSignalDevice()
        end
        item:getDeviceData():cloneDevicePresets(part:getDeviceData():getDevicePresets())
    end
    item:setItemCapacity(part:getContainerContentAmount())
    part:setInventoryItem(nil)
    local tbl = part:getTable("uninstall")
    if tbl and tbl.complete then
        VehicleUtils.callLua(tbl.complete, car, part, item)
    end
    car:transmitPartItem(part)
    return item
end

--[[
    Put a new item of fullType on a part the way vanilla's install action
    does (ISInstallVehiclePart:complete), without the skill roll. A different
    item already on the part is removed first, an item of the same type is
    kept. mechanicSkill is the installer's skill, it limits how often the
    part gives mechanics experience. Returns the item on the part.
--]]
function CWTitleVehicle.installPartItem(car, part, fullType, mechanicSkill)
    local current = part:getInventoryItem()
    if current and current:getFullType() == fullType then
        CWTitleVehicle.noise(fullType .. " already installed.")
        return current
    end
    if current then
        CWTitleVehicle.removePartItem(car, part)
    end

    local item = instanceItem(fullType)
    if not item then
        print("[CarWanna]: Part item " .. tostring(fullType) .. " does not exist, " .. part:getId() .. " left empty.")
        return nil
    end
    CWTitleVehicle.noise("Installing " .. fullType .. " on " .. part:getId())
    if instanceof(item, "Radio") and item:getDeviceData() ~= nil then
        if part:getDeviceData() == nil then
            part:createSignalDevice()
        end
        part:getDeviceData():cloneDevicePresets(item:getDeviceData():getDevicePresets())
    end
    part:setInventoryItem(item, mechanicSkill or 0)
    local tbl = part:getTable("install")
    if tbl and tbl.complete then
        VehicleUtils.callLua(tbl.complete, car, part)
    end
    car:transmitPartItem(part)
    return item
end

--[[
    Set a part's condition the way vanilla does (VehiclePart.repair and the
    setPartCondition cheat): the part item's stats are worked out again, so
    container capacity, suspension and muffler loudness follow the new
    condition. The fluid amount is kept, cut down to a smaller capacity.
--]]
function CWTitleVehicle.setPartCondition(car, part, condition)
    part:setCondition(condition)
    local item = part:getInventoryItem()
    if item then
        part:doInventoryItemStats(item, part:getMechanicSkillInstaller())
        car:transmitPartItem(part)
    end
    car:transmitPartCondition(part)
end

--[[
    Put one recorded part back. clear empties the random loot a fresh vehicle
    spawns with. Radios are done later by restoreDevices, they need the battery.
--]]
function CWTitleVehicle.restorePart(car, part, data, clear)
    local item = nil
    if CWTitleVehicle.partHasItemType(part) then
        if data.Missing or not data.Item then
            CWTitleVehicle.removePartItem(car, part)
        else
            item = CWTitleVehicle.installPartItem(car, part, data.Item, data.MechanicSkill)
        end
    end

    if data.MechanicSkill then
        part:setMechanicSkillInstaller(data.MechanicSkill)
    end
    CWTitleVehicle.replaceTable(part:getModData(), data.ModData)

    -- Nothing else to restore on an empty part slot.
    if CWTitleVehicle.partHasItemType(part) and not item then
        car:transmitPartModData(part)
        return
    end

    if data.Condition then
        CWTitleVehicle.setPartCondition(car, part, data.Condition)
    end

    if item then
        if data.ItemData then
            CWTitleVehicle.restoreItem(item, data.ItemData)
        end
        if data.Delta then
            CWTitleVehicle.setPartCharge(car, part, data.Delta)
        end
    end

    if clear then
        CWTitleVehicle.clearPartContainer(part)
    end

    if data.Content then
        CWTitleVehicle.setPartContent(car, part, data.Content)
    end

    local door = part:getDoor()
    if door and data.Door then
        door:setOpen(data.Door.Open == true)
        door:setLocked(data.Door.Locked == true)
        door:setLockBroken(data.Door.LockBroken == true)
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
        CWTitleVehicle.restoreLightFocus(light, data.Light.Focusing)
    end

    car:transmitPartModData(part)
end

-- Radio settings, after every part is back so the battery can power them.
function CWTitleVehicle.restoreDevices(car, parts)
    if not parts then
        return
    end
    for i = 0, car:getPartCount() - 1 do
        local part = car:getPartByIndex(i)
        local data = parts[part:getId()]
        local deviceData = part:getDeviceData()
        if data and data.Device and deviceData and part:getInventoryItem() then
            CWTitleVehicle.restoreDevice(deviceData, data.Device)
        end
    end
end

--[[
    Set the engine. setEngineFeature scales the loudness it is given (by
    1/2.7, rounded down), so step the value until the engine reports the
    loudness we want.
--]]
function CWTitleVehicle.setEngine(car, quality, loudness, power)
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

-- Vehicle wide state, recorded in the pinkslip data's State table.
function CWTitleVehicle.restoreVehicleState(car, state)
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

--[[
    Vehicle mod data keys that identify one vehicle. A vehicle restored from a
    pinkslip keeps its own value for these instead of taking the old vehicle's,
    so a duplicated pinkslip can not make two vehicles share an id. SQLID is the
    Another Vehicle Claim System id, AVCS gives the new vehicle its own when it
    needs one. Other mods can add their keys.
--]]
CWTitleVehicle.VehicleIdKeys = CWTitleVehicle.VehicleIdKeys or { SQLID = true }

-- Other mods' data on the vehicle, without the old vehicle's ids.
function CWTitleVehicle.restoreVehicleModData(car, modData)
    if type(modData) ~= "table" then
        return
    end
    local target = car:getModData()
    local ownIds = {}
    for key in pairs(CWTitleVehicle.VehicleIdKeys) do
        ownIds[key] = target[key]
    end
    CWTitleVehicle.replaceTable(target, modData)
    for key in pairs(CWTitleVehicle.VehicleIdKeys) do
        target[key] = ownIds[key]
    end
end
