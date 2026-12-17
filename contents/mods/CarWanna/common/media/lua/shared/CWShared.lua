--[[
    Cross mod use: every function lives on the global CWTitleVehicle table and
    CarWanna always calls them through it, so another mod can wrap or replace
    any of them (keep the original and call it) and CarWanna will use the new
    version. Data tables (PartWhitelist, VehicleBlacklist, Loot containers...)
    can be extended the same way.

    Events, fired on the server in multiplayer (locally in single player):
      Events.OnCWVehicleRegistered.Add(function(player, vehicle, pinkslip) end)
          a vehicle became a pinkslip; the vehicle still exists and the
          pinkslip is not in the inventory yet, so data written to
          pinkslip:getModData() is kept on the pinkslip. Use a key of your
          own: CarWanna keeps its data under pinkslip:getModData().CarWanna.
      Events.OnCWVehicleClaimed.Add(function(player, vehicle, pinkslip) end)
          a pinkslip became a vehicle; the vehicle is fully restored and the
          pinkslip is still in the inventory.
--]]

CWTitleVehicle = CWTitleVehicle or {}
CWTitleVehicle.UI = CWTitleVehicle.UI or {}
CWTitleVehicle.PartWhitelist = CWTitleVehicle.PartWhitelist or {}
CWTitleVehicle.VehicleBlacklist = CWTitleVehicle.VehicleBlacklist or {}

-- Registered in media/registries.lua
CWTitleVehicle.PINKSLIP_TAG = "carwanna:pinkslip"
CWTitleVehicle.PLAYER_PINKSLIP = "Base.AutoTitle"
CWTitleVehicle.REGISTRATION_FORM = "Base.AutoForm"
-- Everything CarWanna writes on a pinkslip goes in modData[DATA_KEY].
CWTitleVehicle.DATA_KEY = "CarWanna"
-- The id in 42/mod.info: getModStorage only opens the storage of a loaded mod,
-- and generated pinkslip mods require it. It also names the mod storage folder.
CWTitleVehicle.MOD_ID = "CarWanna"

CWTitleVehicle.EVENT_REGISTERED = "OnCWVehicleRegistered"
CWTitleVehicle.EVENT_CLAIMED = "OnCWVehicleClaimed"

-- Messages for CWTitleVehicle.sayClaimFailed, by reason.
CWTitleVehicle.ClaimFailedText = CWTitleVehicle.ClaimFailedText or {
    outside = "IGUI_CW_Claim_Outside",
    invalid = "IGUI_CW_Tooltip_Invalid",
    spawn = "IGUI_CW_Claim_NoRoom",
}

CWTitleVehicle.wantNoise = getDebug() or false

function CWTitleVehicle.noise(msg)
    if CWTitleVehicle.wantNoise then
        print('[CarWanna]: ' .. tostring(msg))
    end
end

--[[
    Add a handler to a game event that looks the function up on every call:
    CWTitleVehicle.addEventHandler("OnTick", CWTitleVehicle.UI, "onTick")
    Wrapping or replacing owner[name] later still takes effect.
--]]
function CWTitleVehicle.addEventHandler(eventName, owner, name)
    local event = Events[eventName]
    if not event then
        print("[CarWanna]: Event " .. tostring(eventName) .. " does not exist.")
        return
    end
    event.Add(function(...)
        local handler = owner[name]
        if handler then
            return handler(...)
        end
    end)
end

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

function CWTitleVehicle.ensureLists()
    if not CWTitleVehicle.listsBuilt then
        CWTitleVehicle.refreshLists()
    end
end

--
-- Items
--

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

--[[
    The CarWanna data of a pinkslip. A player made pinkslip keeps it in
    modData.CarWanna. A premade pinkslip has none there: the game copies its
    item script values (VehicleID = Base.Van, ...) straight into the item's
    mod data, so that is read instead. Both use the same field names.
--]]
function CWTitleVehicle.getPinkSlipData(pinkslip)
    local modData = pinkslip:getModData()
    local data = modData[CWTitleVehicle.DATA_KEY]
    if type(data) == "table" then
        return data
    end
    return modData
end

-- Start a new, empty CarWanna data table on a pinkslip and return it.
function CWTitleVehicle.newPinkSlipData(pinkslip)
    local data = {}
    pinkslip:getModData()[CWTitleVehicle.DATA_KEY] = data
    return data
end

-- A pinkslip is usable when it points at a vehicle script that exists.
function CWTitleVehicle.isPinkSlipValid(item)
    if not CWTitleVehicle.isPinkSlip(item) then return false end
    return CWTitleVehicle.getVehicleScript(CWTitleVehicle.getPinkSlipData(item).VehicleID) ~= nil
end

-- Server side inventory changes (B42: the server owns inventories).
function CWTitleVehicle.removeItem(item)
    local container = item and item:getContainer()
    if container then
        container:Remove(item)
        sendRemoveItemFromContainer(container, item)
    end
end

function CWTitleVehicle.giveItem(inventory, item)
    if inventory and item then
        inventory:AddItem(item)
        sendAddItemToContainer(inventory, item)
    end
end

--
-- Players and vehicles
--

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

-- The translated name of a vehicle script, its script name when there is no translation.
function CWTitleVehicle.getVehicleScriptName(script)
    local key = "IGUI_VehicleName" .. script:getName()
    local name = getText(key)
    if name == nil or name == "" or name == key then
        return script:getName()
    end
    return name
end

function CWTitleVehicle.getVehicleName(vehicle)
    return CWTitleVehicle.getVehicleScriptName(vehicle:getScript())
end

-- Burnt and smashed wrecks: they can not be registered and get no generated pinkslip.
-- The game leaves the same scripts out when it picks a random vehicle.
function CWTitleVehicle.isWreck(scriptName)
    local name = string.lower(scriptName or "")
    return string.find(name, "burnt") ~= nil or string.find(name, "smashed") ~= nil
end

-- A vehicle needs a key when it has an engine or a door: every door can be locked.
-- Other mods can add part ids that need a key here.
CWTitleVehicle.KeyPartIds = CWTitleVehicle.KeyPartIds or { Engine = true }
-- A vehicle script does not show its doors to Lua, but every door part has the
-- animation of a character opening it, which windows and other parts do not.
CWTitleVehicle.DoorAnims = CWTitleVehicle.DoorAnims or { "ActorOpen", "Lock" }

function CWTitleVehicle.isDoorScriptPart(scriptPart)
    for _, anim in ipairs(CWTitleVehicle.DoorAnims) do
        if scriptPart:getAnimById(anim) then
            return true
        end
    end
    return false
end

-- Whether vehicles of this script need a key, for pinkslips made without a vehicle.
function CWTitleVehicle.scriptNeedsKey(script)
    if not script then return false end
    for i = 0, script:getPartCount() - 1 do
        local scriptPart = script:getPart(i)
        if CWTitleVehicle.KeyPartIds[scriptPart:getId()] or CWTitleVehicle.isDoorScriptPart(scriptPart) then
            return true
        end
    end
    return false
end

-- Whether this vehicle needs a key. Its parts are there even when their items are not installed.
function CWTitleVehicle.vehicleNeedsKey(vehicle)
    for i = 0, vehicle:getPartCount() - 1 do
        local part = vehicle:getPartByIndex(i)
        if CWTitleVehicle.KeyPartIds[part:getId()] or part:getDoor() then
            return true
        end
    end
    return false
end

function CWTitleVehicle.hasPassengers(vehicle)
    for i = 0, vehicle:getMaxPassengers() - 1 do
        if vehicle:getCharacter(i) then
            return true
        end
    end
    return false
end

--[[
    Who owns the vehicle according to a claim mod, nil when nobody does.
    An owned vehicle can not be registered (unless the admin override is on).
    Claim mods can wrap this to report their owners, or to return nil when
    player is allowed to register the vehicle.
--]]
function CWTitleVehicle.getVehicleOwner(player, vehicle)
    if Valhalla and Valhalla.VehicleClaims then
        return Valhalla.VehicleClaims:getOwner(vehicle)
    end
    return nil
end

--[[
    The owner of the Another Vehicle Claim System (AVCS) claim on the vehicle,
    nil when it is not claimed or AVCS is not on. A claimed vehicle can never
    be registered, not even by its owner or with the admin override: AVCS would
    keep the claim of a vehicle that is gone. Unclaim it in AVCS first.
    AVCS keeps claims by the SQLID in the vehicle's mod data, a vehicle without
    one was never claimed. The id is read here rather than with AVCS.getVehicleID,
    which gives the vehicle an id when it has none.
--]]
function CWTitleVehicle.getClaimOwner(player, vehicle)
    if not AVCS or not AVCS.checkPermission then
        return nil
    end
    local vehicleID = vehicle:getModData().SQLID
    if vehicleID == nil then
        return nil
    end
    -- true when nobody claimed it, a table with the owner when somebody did
    local claim = AVCS.checkPermission(player, vehicleID)
    if type(claim) == "table" then
        return claim.ownerid or "?"
    end
    return nil
end

-- A part that holds an item (door, tire, seat...), as opposed to a fixed part.
function CWTitleVehicle.partHasItemType(part)
    return part:getItemType() ~= nil and not part:getItemType():isEmpty()
end

function CWTitleVehicle.isPartMissing(part)
    return CWTitleVehicle.partHasItemType(part) and part:getInventoryItem() == nil
end

function CWTitleVehicle.printPartNoise(part)
    local partItem = part:getInventoryItem()
    print("Part ID: " .. part:getId())
    if partItem then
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
    elseif CWTitleVehicle.partHasItemType(part) then
        print("Item Type: MISSING")
    else
        print("Item Type: nopart")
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
    CWTitleVehicle.ensureLists()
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

    if CWTitleVehicle.isWreck(vehicle:getScriptName()) then
        report.hidden = true
        return report
    end

    if sandbox.NeedForm and not player:getInventory():containsTypeRecurse("AutoForm") then
        report.hidden = true
        return report
    end

    if CWTitleVehicle.hasPassengers(vehicle) then
        report.hidden = true
        return report
    end

    local owner = CWTitleVehicle.getVehicleOwner(player, vehicle)
    if owner then
        report.owner = owner
        report.notAvailable = true
    end

    report.claimOwner = CWTitleVehicle.getClaimOwner(player, vehicle)

    report.needsKey = CWTitleVehicle.vehicleNeedsKey(vehicle)
    if report.needsKey then
        report.hasKey = player:getInventory():haveThisKeyId(vehicle:getKeyId()) ~= nil
        if not report.hasKey and sandbox.MustHaveKey then
            report.keyBlocks = true
            report.notAvailable = true
        end
    end

    report.hotwired = vehicle:isHotwired()
    if report.hotwired and not sandbox.AllowHotwire then
        report.hotwireBlocks = true
        report.notAvailable = true
    end

    local minCondition = sandbox.MinmumCondition or 100
    for i = 0, vehicle:getPartCount() - 1 do
        local part = vehicle:getPartByIndex(i)
        local partId = part:getId()

        if CWTitleVehicle.wantNoise and not quiet then
            CWTitleVehicle.printPartNoise(part)
        end

        -- nodisplay parts can not be repaired
        if part:getCategory() ~= "nodisplay" and not CWTitleVehicle.PartWhitelist[partId] then
            if CWTitleVehicle.isPartMissing(part) then
                table.insert(report.missingParts, partId)
            elseif part:getCondition() < minCondition then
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

    -- Always on too, see getClaimOwner.
    if report.claimOwner then
        report.claimBlocks = true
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
    local data = CWTitleVehicle.getPinkSlipData(pinkslip)
    local request = { type = data.VehicleID }

    if data.Parts then
        -- Player created pinkslip (see CWVehicleData.lua)
        request.parts = data.Parts
        request.state = data.State
        request.moddata = data.VehicleModData
    else
        -- Premade pinkslip
        if type(data.Condition) == "number" then
            request.condition = data.Condition
        end
        if type(data.GasTank) == "number" then
            request.gastank = data.GasTank
        end
        if type(data.TirePSI) == "number" then
            request.tirepsi = data.TirePSI
        end
        if type(data.OtherTank) == "number" or type(data.FuelTank) == "number" then
            request.othertank = data.OtherTank or data.FuelTank
        end
        if type(data.Battery) == "number" then
            request.battery = data.Battery
        end
        if CWTitleVehicle.toBool(data.Upgraded) then
            request.upgrade = true
        end
    end

    -- Both kinds of pinkslip from here down
    if data.ColorH and data.ColorS and data.ColorV then
        request.color = { h = data.ColorH, s = data.ColorS, v = data.ColorV }
    end
    if data.BloodF or data.BloodB or data.BloodL or data.BloodR then
        request.blood = {
            f = data.BloodF or 0,
            b = data.BloodB or 0,
            l = data.BloodL or 0,
            r = data.BloodR or 0,
        }
    end
    if type(data.EngineQuality) == "number" then
        request.enginequality = data.EngineQuality
    end
    if type(data.EngineLoudness) == "number" then
        request.engineloudness = data.EngineLoudness
    end
    if type(data.EnginePower) == "number" then
        request.enginepower = data.EnginePower
    end
    if type(data.Rust) == "number" then
        request.rust = data.Rust
    end
    if type(data.Skin) == "number" then
        request.skin = data.Skin
    end
    if CWTitleVehicle.toBool(data.HasKey) then
        request.makekey = true
    end
    if CWTitleVehicle.toBool(data.HotWired) then
        request.hotwire = true
    end

    request.x = player:getX()
    request.y = player:getY()
    request.dir = player:getDir()
    request.clear = true
    return request
end

-- Feedback when a pinkslip could not be claimed.
function CWTitleVehicle.sayClaimFailed(player, reason)
    if not player then return end
    player:Say(getText(CWTitleVehicle.ClaimFailedText[reason] or "IGUI_CW_Claim_Failed"))
end

-- Fire a CarWanna event (see the top of this file).
function CWTitleVehicle.triggerEvent(eventName, player, vehicle, pinkslip)
    triggerEvent(eventName, player, vehicle, pinkslip)
end

LuaEventManager.AddEvent(CWTitleVehicle.EVENT_REGISTERED)
LuaEventManager.AddEvent(CWTitleVehicle.EVENT_CLAIMED)

CWTitleVehicle.addEventHandler("OnInitGlobalModData", CWTitleVehicle, "refreshLists")

CWTitleVehicle.noise("shared loaded")
