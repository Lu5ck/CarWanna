--[[
    CarWanna, Multiplayer car spawning library for Project Zomboid.
    Copyright (C) 2022  Xyberviri

    Pinkslip and registration form loot. Runs on OnInitGlobalModData, so
    other mods can add rooms to CWTitleVehicle.Loot.PinkSlipContainers or
    lists to CWTitleVehicle.Loot.FormContainers before that.
--]]
require 'Items/SuburbsDistributions'
require 'Items/Distributions'
require 'Items/ProceduralDistributions'
require "Items/ItemPicker"
require "CWShared"

CWTitleVehicle = CWTitleVehicle or {}
CWTitleVehicle.Loot = CWTitleVehicle.Loot or {}

-- Rooms and containers that can hold the PinkSlips procedural list.
-- Build 42 has no "crate" in mechanic or policestorage any more, crates and
-- other unlisted containers use "other". Missing entries are skipped.
CWTitleVehicle.Loot.PinkSlipContainers = CWTitleVehicle.Loot.PinkSlipContainers or {
    { room = "mechanic", containers = { "crate", "metal_shelves", "other" } },
    { room = "pawnshop", containers = { "counter", "displaycase" } },
    { room = "policestorage", containers = { "crate", "counter", "locker", "metal_shelves", "other" } },
}

-- Procedural lists that can hold the registration form.
CWTitleVehicle.Loot.FormContainers = CWTitleVehicle.Loot.FormContainers or { "OfficeDesk", "PoliceDesk" }

function CWTitleVehicle.Loot.insertItem(list, item, weight)
    table.insert(list.items, item)
    table.insert(list.items, weight)
end

-- Container loot (the PinkSlips procedural list).
function CWTitleVehicle.Loot.addToContainerLoot(item, weight)
    print("CarWanna "..item..", item added to container loot, weight is "..string.format("%f",weight))
    CWTitleVehicle.Loot.insertItem(ProceduralDistributions.list["PinkSlips"], item, weight)
end

-- Zombie loot (mechanic outfit).
function CWTitleVehicle.Loot.addToZombieLoot(item, weight)
    print("CarWanna "..item..", item added to zed loot, weight is "..string.format("%f",weight))
    CWTitleVehicle.Loot.insertItem(SuburbsDistributions["all"]["Outfit_Mechanic"], item, weight)
end

function CWTitleVehicle.Loot.addPinkSlipContainers(weightChance)
    for _, entry in ipairs(CWTitleVehicle.Loot.PinkSlipContainers) do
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

function CWTitleVehicle.Loot.addForms(sandbox)
    local formitem = CWTitleVehicle.REGISTRATION_FORM
    local formchance = sandbox.FormChance or 1
    print("Adding "..formitem.." to loot tables at "..formchance)
    for _, listName in ipairs(CWTitleVehicle.Loot.FormContainers) do
        local list = ProceduralDistributions.list[listName]
        if list and list.items then
            CWTitleVehicle.Loot.insertItem(list, formitem, formchance)
        end
    end
end

-- Add one pinkslip item script to the loot it is allowed in.
function CWTitleVehicle.Loot.addPinkSlip(itemname, sandbox, blacklist)
    if blacklist[itemname] then
        print("CarWanna "..itemname..", item is blacklisted by config.")
        return
    end

    local scriptItem = instanceItem(itemname)
    local modData = scriptItem and CWTitleVehicle.getPinkSlipData(scriptItem) or {}
    if not CWTitleVehicle.getVehicleScript(modData.VehicleID) then
        print("CarWanna "..itemname..", item Not Added, the vehicle it spawns, "..tostring(modData.VehicleID)..", was not found.")
        return
    end
    if CWTitleVehicle.toBool(modData.isBlacklisted) then
        print("CarWanna "..itemname..", item is blacklisted by pinkslip.")
        return
    end

    if sandbox.EnableFoundLoot then
        CWTitleVehicle.Loot.addToContainerLoot(itemname, tonumber(modData.LootChance) or 1)
    end
    if sandbox.EnableZedLoot then
        CWTitleVehicle.Loot.addToZombieLoot(itemname, sandbox.ZedLootChance)
    end
end

-- Every item in the PinkSlip module.
function CWTitleVehicle.Loot.addPinkSlips(sandbox)
    --Make sure mechanic outfit exists in loot table.
    if sandbox.EnableZedLoot then
        SuburbsDistributions.all.Outfit_Mechanic = SuburbsDistributions.all.Outfit_Mechanic or {rolls = 1,items = {},junk= {rolls =1, items={}}}
    end
    --Add Pinkslip loot distribution list
    if sandbox.EnableFoundLoot then
        ProceduralDistributions.list.PinkSlips = ProceduralDistributions.list.PinkSlips or {rolls = 1,items = {},junk = {rolls = 1, items={}}}
        CWTitleVehicle.Loot.addPinkSlipContainers(sandbox.FoundLootChance)
    end

    local blacklist = {}
    for _, v in ipairs(CWTitleVehicle.splitList(sandbox.LootBlackList)) do
        blacklist[v] = true
    end

    local items = getAllItems()
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        if item:getModuleName() == "PinkSlip" then
            CWTitleVehicle.Loot.addPinkSlip(item:getFullName(), sandbox, blacklist)
        end
    end
end

function CWTitleVehicle.Loot.OnInitGlobalModData(newGame)
    local sandbox = CWTitleVehicle.getSandbox()
    print( "CarWanna Options" )
    print( "enablefoundloot = ", sandbox.EnableFoundLoot )
    print( "enablezedloot   = ", sandbox.EnableZedLoot )
    print( "foundlootweight = ", sandbox.FoundLootChance )
    print( "zedlootrarity    = ", string.format("%f",sandbox.ZedLootChance or 0) )
    print( "pinkslip blacklist setting  = ", sandbox.LootBlackList )

    CWTitleVehicle.refreshLists()

    if sandbox.NeedForm and sandbox.FormLoot then
        CWTitleVehicle.Loot.addForms(sandbox)
    end

    if sandbox.EnableFoundLoot or sandbox.EnableZedLoot then
        CWTitleVehicle.Loot.addPinkSlips(sandbox)
    else
        print("CarWanna pinkslip loot options are disable.")
    end

    if (sandbox.NeedForm and sandbox.FormLoot) or sandbox.EnableZedLoot or sandbox.EnableFoundLoot then
        CWTitleVehicle.ReloadDistributionSettings()
    end
end

-- B41 name kept for other mods.
function CWTitleVehicle.ReloadDistributionSettings()
    print("CarWanna added loot, reloading loot tables")
    ItemPickerJava.Parse()
end

CWTitleVehicle.addEventHandler("OnInitGlobalModData", CWTitleVehicle.Loot, "OnInitGlobalModData")
