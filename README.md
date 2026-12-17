# CarWanna
Multiplayer car spawning library for Project Zomboid.

> This branch (`b42`) is the Build 42 version. The Build 41 version lives on `main`.

https://user-images.githubusercontent.com/1403624/162005443-c79dd891-2bb7-4220-a3de-e9e5748d1420.mp4

https://steamcommunity.com/sharedfiles/filedetails/?id=2786560561

See also
https://youtu.be/oXKdxwWSi8I
https://www.youtube.com/watch?v=dEaTzyuOmEM

## Folder layout
```
contents/mods/CarWanna/
    42/                              Build 42 mod.info (id CarWanna), poster and icon
    common/media/                    everything the mod loads
        registries.lua               registers the carwanna:pinkslip item tag
        lua/client                   context menus and the pinkslip tooltip
        lua/shared                   shared helpers and the timed actions
        lua/server                   vehicle spawning and loot tables
        lua/shared/Translate         JSON translations
        scripts, sound, textures
```

## Spawning vehicles from Lua
Vehicles can be spawned directly with Lua. The command runs on the server (or in single player) and the vehicle appears on the player:
```
sendClientCommand(player, "CW", "spawnVehicle",  {type = "Base.Van" } )
sendClientCommand(player, "CW", "spawnVehicle",  {type = "Base.Van", condition = 100} )
sendClientCommand(player, "CW", "spawnVehicle",  {type = "Base.Van", condition = 100, gastank = 100  } )
sendClientCommand(player, "CW", "spawnVehicle",  {type = "Base.Van", condition = 100, gastank = 100, othertank = 100  } )
sendClientCommand(player, "CW", "spawnVehicle",  {type = "Base.Van", condition = 100, gastank = 100, othertank = 100, makekey = true  } )
sendClientCommand(player, "CW", "spawnVehicle",  {type = "Base.Van", condition = 100, gastank = 100, othertank = 100, makekey = true, upgrade = true } )
```
Server side code can call `CWTitleVehicle.spawnVehicle(player, args)` with the same arguments, it returns the vehicle or `nil`.

## Pinkslips
A pinkslip is an item that turns into a vehicle. Right click it in your inventory and pick **Claim Vehicle** while standing outside, on the ground. Any item with the `carwanna:pinkslip` tag gets the option, no recipe is needed (Build 42 replaced the old `Claim Vehicle` recipe).

CarWanna does not ship premade pinkslips. An admin (or the player in single player) makes them in game: right click the world, pick **Admin [Mods] > Generate PinkSlips** and one of
- **Vanilla**: the game's own vehicles
- **Mod**: the vehicles added by mods (a vanilla vehicle a mod changes still counts as vanilla)
- **Both**: all of them

then answer **Yes**. CarWanna writes one pinkslip for each of those vehicles (burnt and smashed wrecks left out) to its mod storage on that computer, as a template mod:
```
<Zomboid folder>/mod_storage/carwanna/<template id>/
    42/mod.info
    common/media/scripts/<script file>                           the pinkslip items
    common/media/lua/shared/Translate/<language>/ItemName.json   their names
```
| Option | Template id and name | Script file |
| --- | --- | --- |
| Vanilla | `CWPinkSlipTemplateVanilla`, `CarWanna PinkSlip Template Vanilla` | `cw_pinkslips_vanilla.txt` |
| Mod | `CWPinkSlipTemplateMod`, `CarWanna PinkSlip Template Mod` | `cw_pinkslips_mod.txt` |
| Both | `CWPinkSlipTemplate`, `CarWanna PinkSlip Template` | `cw_pinkslips.txt` |

Copy the template folder to `<Zomboid folder>/mods` and turn the mod on next to CarWanna to add the pinkslips to the game, edit the files first to change or remove pinkslips. Each template requires CarWanna: rename the folder and change `name` and `id` in its `42/mod.info` before you share it, so it does not clash with other generated pinkslip mods. The Vanilla and Mod templates can be used together, their script files have different names (the game only loads one of two mods' script files at the same path). A vehicle gets the same item name whichever option made its pinkslip, so use Both on its own, not next to the other two. Each pinkslip uses the format below with `Condition = 100` and `GasTank = 100`, named `PinkSlip: <vehicle name>`. `HasKey` is `true` for vehicles that need a key (see Keys below) and `false` for the rest.

Every vehicle gets its name in the language the game runs in when you generate, written to that language's folder (`EN`, `KO`, ...). Modded vehicles also get their names in every other language the active mods translate them to: CarWanna reads the `IG_UI.json` vehicle names (`IGUI_VehicleName<script name>`) of every active mod in every language, in the game's load order, so translation pack mods count too. Vanilla vehicles only get the language the game runs in, because the game's own translation files can not be read reliably from Lua (a mod's `IG_UI.json` hides the game's file at the same path). To add vanilla names in another language, generate again with the game in that language: names an earlier run wrote are kept unless the new run has a name for that vehicle and language. The name in the game's language is also the item's `DisplayName`, which languages without a name fall back to.

A pinkslip item script looks like this:
```
module PinkSlip {
    imports
    {
        Base
    }

    item DodgeCC
    {
        DisplayCategory = CarWanna,
        Weight = 0.1,
        ItemType = base:normal,
        Icon = AutoTitle,
        VehicleID = Base.DodgeCC,
        Skin = 0,
        WorldStaticModel = CW.AutoTitle,
        Tooltip = Tooltip_ClaimOutSide,
        Condition = 100,
        GasTank = 100,
        OtherTank = 100,
        HasKey = true,
        Tags = carwanna:pinkslip,
        isBlacklisted = true,
    }
}
```
The item name comes from `media/lua/shared/Translate/<language>/ItemName.json`, or from `DisplayName` when that has none:
```
{
    "PinkSlip.DodgeCC": "PinkSlip: Dodge Challenger"
}
```

Item parameters control the spawn conditions of the vehicle:
```
        VehicleID = Base.Van,       /* REQUIRED: the vehicle to spawn */
        Condition = 100,            /* Optional Default: random, this value overrides the repair all of upgraded vehicles */
        GasTank = 100,              /* Optional Default: random, this is the fuel used by the vehicle */
        HasKey = true,              /* Optional Default: false, spawn a key for the vehicle, never for vehicles without an engine or doors */
        Upgraded = false,           /* Optional Default: false, add parts that are not normally found on the vehicle and fully repair the vehicle if condition is not set */
        OtherTank = 100,            /* Optional Default: random, stored fuel, ie trailers, mostly KI5 (FuelTank is also accepted) */
        TirePSI = 30,               /* Optional Default: random, tire pressure */
        Battery = 1,                /* Optional Default: random, battery charge from 0 to 1 */
        EngineQuality = 100,        /* Optional Default: random */
        EngineLoudness = 37,        /* Optional Default: from the vehicle script */
        EnginePower = 3600,         /* Optional Default: from the vehicle script */
        isBlacklisted = true,       /* These items will not spawn in the loot tables when pinkslip loot is enabled */
        LootChance = 1,             /* Optional Default: 1, weight in the loot tables */
        Skin = 0,                   /* Optional: which skin the vehicle spawns with, not setting this will randomize the skin */
```
Naming convention for items is `VehicleName` or `VehicleName#` where the # is the skin a vehicle will spawn.

Only items in the `PinkSlip` module are added to the loot tables, so the loot options do nothing until such pinkslips are installed.

## Vehicle registration
With `Enable Vehicle Registration` on, players can right click a vehicle and pick **Create PinkSlip** to turn it back into a pinkslip (`Base.AutoTitle`). The server checks the vehicle again before the pinkslip is made, so the sandbox requirements (key, parts, condition, blacklist) can not be skipped by a modified client.

The vehicle must be empty: no items in any container (hidden parts included), no tape or CD in the radio and no animals. This is always on and the admin override does not skip it, because items are never stored on the pinkslip.

With [Another Vehicle Claim System](https://github.com/Lu5ck/AnotherVehicleClaimSystem) on, a claimed vehicle can not be registered, not even by its owner or an admin: unclaim it in AVCS first. This is always on too, because AVCS would keep the claim of a vehicle that is gone and count it against the owner's claim limit.

A player made pinkslip records the whole vehicle and **Claim Vehicle** puts it back:
- model, skin, color, rust and blood
- every part, hidden (`nodisplay`) parts included: the installed item type, missing parts, condition, gas/air/fluid amounts, battery charge and the mechanic skill of the installer
- details of each part item: times repaired, custom name, color and weight, its mod data
- mod data on the vehicle and on each part, so data other mods keep there comes back, except ids of one vehicle: the AVCS id (`SQLID`) is not taken over and AVCS gives the new vehicle its own, so a duplicated pinkslip can not make two vehicles share a claim
- doors (open, locked, lock broken), windows (open), headlight focus, radio settings and presets
- headlights, lightbar and siren, alarm, hotwired and broken hotwiring, the mechanics id (so parts can not be reinstalled for experience again), and whether the vehicle was entered or moved before
- engine quality, loudness and power

Keys are not recorded: the player's key is taken and a new key is made for the new vehicle. The new vehicle gets a new vehicle id.

### Keys
A vehicle needs a key when it has an engine (to start it) or a door: every door can be locked, the hood too. Vehicles with neither, like the plain trailers, have no key: `Must have Key` does not ask for one, the tooltip shows the key as not needed, and no key is made when such a vehicle is claimed, whatever its pinkslip says. The animal trailers have a gate, so they need a key.

A vehicle in the world shows its doors directly. A vehicle script, which is all the generator has, does not show its doors to Lua, so a script part counts as a door when it has the `ActorOpen` or `Lock` animation. Every vanilla door has `ActorOpen` and no other part does. A mod door made without the vanilla door templates and without those animations is missed by the generator, but not by registration or claiming.

Everything CarWanna records is kept in one table on the pinkslip, `pinkslip:getModData().CarWanna`, using the same field names as the premade pinkslip parameters above (`VehicleID`, `Skin`, `EngineQuality`...) plus the recorded parts and state. Premade pinkslips have no such table: the game copies their item script parameters straight into the item's mod data. `CWTitleVehicle.getPinkSlipData(pinkslip)` returns the right table for both.

## Using CarWanna from other mods
Every CarWanna function lives on the global `CWTitleVehicle` table (`CWTitleVehicle.UI`, `CWTitleVehicle.Tooltip`, `CWTitleVehicle.Loot`, `CWTitleVehicle.Commands`) and CarWanna always calls them through it. Event handlers look the function up on each call too, so a mod can wrap or replace any function at load time and CarWanna uses the new one:
```
local original = CWTitleVehicle.getVehicleOwner
function CWTitleVehicle.getVehicleOwner(player, vehicle)
    -- report the owner from your claim mod, nil lets the player register the vehicle
    return MyClaims.getOwner(vehicle) or original(player, vehicle)
end
```
Useful entry points:
- `CWTitleVehicle.inspectVehicle(player, vehicle)`: the registration checks, returns a report table
- `CWTitleVehicle.getVehicleOwner(player, vehicle)`: claim mod hook, an owner blocks registration
- `CWTitleVehicle.getClaimOwner(player, vehicle)`: the owner of the AVCS claim on the vehicle, a claim always blocks registration
- `CWTitleVehicle.getPinkSlipData(pinkslip)`: the CarWanna data of a player made or premade pinkslip
- `CWTitleVehicle.recordVehicle(data, vehicle)` and `CWTitleVehicle.buildSpawnRequest(player, pinkslip)`: vehicle to pinkslip data and back
- `CWTitleVehicle.spawnVehicle(player, args)`: server side spawn, the `spawnVehicle` client command calls it
- `CWTitleVehicle.Generator.generate(option)`: write the pinkslip mod of `Vanilla`, `Mod` or `Both`, `CWTitleVehicle.Generator.Scopes` holds each option's vehicles, template id, name and script file and `CWTitleVehicle.Generator.ItemParameters` the parameters every generated pinkslip gets (an entry can name a `CWTitleVehicle.Generator` function in `fn` that gets the vehicle script, as `HasKey` does with `getHasKey`)
- `CWTitleVehicle.PartWhitelist`, `CWTitleVehicle.VehicleBlacklist`: add part ids or vehicle types
- `CWTitleVehicle.VehicleIdKeys`: vehicle mod data keys that identify one vehicle and are not restored from a pinkslip, add your mod's
- `CWTitleVehicle.vehicleNeedsKey(vehicle)` and `CWTitleVehicle.scriptNeedsKey(script)`: whether a vehicle has an engine or a door, `CWTitleVehicle.KeyPartIds` holds the part ids that need a key and `CWTitleVehicle.DoorAnims` the animations that mark a door in a script
- `CWTitleVehicle.Loot.PinkSlipContainers`, `CWTitleVehicle.Loot.FormContainers`: add rooms and lists for loot
- `CWTitleVehicle.Commands`: add commands to the `CW` client command module

Events, fired on the server in multiplayer (locally in single player):
```
-- A vehicle became a pinkslip. The vehicle still exists and the pinkslip is not in the
-- inventory yet: data written to pinkslip:getModData() stays on the pinkslip. Use a key of
-- your own, CarWanna keeps its data under pinkslip:getModData().CarWanna.
Events.OnCWVehicleRegistered.Add(function(player, vehicle, pinkslip) end)

-- A pinkslip became a vehicle. The vehicle is fully restored, the pinkslip is still in the inventory.
Events.OnCWVehicleClaimed.Add(function(player, vehicle, pinkslip) end)
```
Mod data on the vehicle and its parts is already carried over by the pinkslip, the events are for anything else.
