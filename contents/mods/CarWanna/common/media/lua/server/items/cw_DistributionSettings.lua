require 'Items/SuburbsDistributions'
require 'Items/Distributions'
require 'Items/ProceduralDistributions'
require "Items/ItemPicker"
require "CWShared"

CWTitleVehicle = CWTitleVehicle or {}

local toBool = CWTitleVehicle.toBool

-- Rooms and containers that can hold the PinkSlips procedural list.
-- Build 42 has no "crate" in mechanic or policestorage any more, crates and
-- other unlisted containers use "other". Missing entries are skipped.
local PinkSlipContainers = {
    { room = "mechanic", containers = { "crate", "metal_shelves", "other" } },
    { room = "pawnshop", containers = { "counter", "displaycase" } },
    { room = "policestorage", containers = { "crate", "counter", "locker", "metal_shelves", "other" } },
}

local FormContainers = { "OfficeDesk", "PoliceDesk" }

local function insertItem(list, item, weight)
    table.insert(list.items, item)
    table.insert(list.items, weight)
end

local function CarWanna_InsertTo_ProceduralDistributions(item, weight)
    print("CarWanna "..item..", item added to container loot, weight is "..string.format("%f",weight))
    insertItem(ProceduralDistributions.list["PinkSlips"], item, weight)
end

local function CarWanna_InsertTo_SuburbsDistributions(item, weight)
    print("CarWanna "..item..", item added to zed loot, weight is "..string.format("%f",weight))
    insertItem(SuburbsDistributions["all"]["Outfit_Mechanic"], item, weight)
end

local function addPinkSlipContainers(weightChance)
    for _, entry in ipairs(PinkSlipContainers) do
        local room = SuburbsDistributions[entry.room]
        if room then
            for _, containerName in ipairs(entry.containers) do
                local container = room[containerName]
                if container and container.procList then
                    --Setting this to min=1, max=1 makes these spawn almost too much.
                    table.insert(container.procList, {name="PinkSlips", min=0, max=1, weightChance=weightChance})
                end
            end
        else
            print("CarWanna room "..entry.room.." not found in distributions, skipped.")
        end
    end
end

local OnInitGlobalModData = function(newGame)
    local sandbox = CWTitleVehicle.getSandbox()
    print( "CarWanna Options" )
    print( "enablefoundloot = ", sandbox.EnableFoundLoot )
    print( "enablezedloot   = ", sandbox.EnableZedLoot )
    print( "foundlootweight = ", sandbox.FoundLootChance )
    print( "zedlootrarity    = ", string.format("%f",sandbox.ZedLootChance or 0) )
    print( "pinkslip blacklist setting  = ", sandbox.LootBlackList )

    CWTitleVehicle.refreshLists()

    if sandbox.NeedForm and sandbox.FormLoot then
        local formitem = CWTitleVehicle.REGISTRATION_FORM
        local formchance = sandbox.FormChance or 1
        print("Adding "..formitem.." to loot tables at "..formchance)
        for _, listName in ipairs(FormContainers) do
            local list = ProceduralDistributions.list[listName]
            if list and list.items then
                insertItem(list, formitem, formchance)
            end
        end
    end

    if ( sandbox.EnableFoundLoot or sandbox.EnableZedLoot  ) then
        --Make sure mechanic outfit exists in loot table.
        if sandbox.EnableZedLoot then
            SuburbsDistributions.all.Outfit_Mechanic = SuburbsDistributions.all.Outfit_Mechanic or {rolls = 1,items = {},junk= {rolls =1, items={}}}
        end
        --Add Pinkslip loot distribution list
        if sandbox.EnableFoundLoot then
            ProceduralDistributions.list.PinkSlips = ProceduralDistributions.list.PinkSlips or {rolls = 1,items = {},junk = {rolls = 1, items={}}}
            addPinkSlipContainers(sandbox.FoundLootChance)
        end

        --Build blacklist
        local blacklist = {}
        for _, v in ipairs(CWTitleVehicle.splitList(sandbox.LootBlackList)) do
            blacklist[v] = true
        end

        local items = getAllItems()
        for i=0,items:size()-1 do
            local item = items:get(i);
            if (item:getModuleName() == "PinkSlip") then
                local itemname = item:getFullName()
                if blacklist[itemname] then
                    print("CarWanna "..itemname..", item is blacklisted by config.")
                else
                    local scriptItem = instanceItem(itemname)
                    local modData = scriptItem and scriptItem:getModData() or {}
                    local vehicle = CWTitleVehicle.getVehicleScript(modData.VehicleID)
                    if vehicle then
                    --Spawned Vehicle Exists
                        if not toBool(modData.isBlacklisted) then
                        --Not on any blacklist
                            if sandbox.EnableFoundLoot then
                                CarWanna_InsertTo_ProceduralDistributions(itemname, tonumber(modData.LootChance) or 1)
                            end
                            if sandbox.EnableZedLoot then
                                CarWanna_InsertTo_SuburbsDistributions(itemname, sandbox.ZedLootChance)
                            end
                        else
                            print("CarWanna "..itemname..", item is blacklisted by pinkslip.")
                        end
                    else
                        print("CarWanna "..itemname..", item Not Added, the vehicle it spawns, "..tostring(modData.VehicleID)..", was not found.")
                    end
                end
            end
        end
    else
        print("CarWanna pinkslip loot options are disable.")
    end

    if (sandbox.NeedForm and sandbox.FormLoot) or sandbox.EnableZedLoot or sandbox.EnableFoundLoot then
        CWTitleVehicle.ReloadDistributionSettings()
    end
end

CWTitleVehicle.ReloadDistributionSettings = function()
    print("CarWanna added loot, reloading loot tables")
    ItemPickerJava.Parse()
end

Events.OnInitGlobalModData.Add(OnInitGlobalModData)
