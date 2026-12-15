--[[
    CarWanna registries (Build 42)

    Since B42 item tags are registry entries with a namespace. Custom tags
    have to be registered here, before item scripts are loaded, otherwise
    "Tags = carwanna:pinkslip" resolves to nothing.

    Any item tagged with carwanna:pinkslip and carrying a VehicleID can be
    claimed into a vehicle.
--]]

local PINKSLIP_TAG = "carwanna:pinkslip"

if not ItemTag.get(ResourceLocation.of(PINKSLIP_TAG)) then
    ItemTag.register(PINKSLIP_TAG)
end
