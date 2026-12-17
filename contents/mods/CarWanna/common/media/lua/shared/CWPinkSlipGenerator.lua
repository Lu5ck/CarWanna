--[[
    CarWanna, Multiplayer car spawning library for Project Zomboid.
    Copyright (C) 2022  Xyberviri

    Generate premade pinkslips for every vehicle in the game, vanilla and
    modded, as a mod's media folder in CarWanna's mod storage:
        <Zomboid folder>/mod_storage/cw/media/
            scripts/cw_pinkslips.txt                     the pinkslip items
            lua/shared/Translate/<language>/ItemName.json  their names

    The items use the premade pinkslip format (see README.md). Copy the media
    folder into a mod to add the pinkslips to the game; with the loot sandbox
    options on they also spawn as loot. Burnt and smashed wrecks are left out.
    The names are in the language the game runs in, the game only has vehicle
    names in that language.

    Admins run it from the world context menu: Admin [Mods] > Generate PinkSlips.
--]]
require "CWShared"

CWTitleVehicle = CWTitleVehicle or {}
CWTitleVehicle.Generator = CWTitleVehicle.Generator or {}

-- Files are written under this folder of the mod storage, laid out like a mod's media folder.
CWTitleVehicle.Generator.FOLDER = "media"
CWTitleVehicle.Generator.SCRIPT_FILE = "scripts/cw_pinkslips.txt"
CWTitleVehicle.Generator.TRANSLATE_FOLDER = "lua/shared/Translate"
-- Only items in this module are added to the loot tables.
CWTitleVehicle.Generator.MODULE = "PinkSlip"

-- Parameters every generated pinkslip gets, after DisplayName and VehicleID.
-- DisplayName is only used where ItemName.json has no name for the item.
-- Other mods can change or add entries before generating.
CWTitleVehicle.Generator.ItemParameters = CWTitleVehicle.Generator.ItemParameters or {
    { "DisplayCategory", "CarWanna" },
    { "Weight", "0.1" },
    { "ItemType", "base:normal" },
    { "Icon", "AutoTitle" },
    { "WorldStaticModel", "CW.AutoTitle" },
    { "Tooltip", "Tooltip_ClaimOutSide" },
    { "Condition", "100" },
    { "GasTank", "100" },
    { "HasKey", "true" },
    { "Tags", "carwanna:pinkslip" },
}

function CWTitleVehicle.Generator.compareScripts(a, b)
    return a:getFullName() < b:getFullName()
end

-- Every vehicle script that gets a pinkslip, sorted by full name.
function CWTitleVehicle.Generator.getVehicleScripts()
    local result = {}
    local scripts = getScriptManager():getAllVehicleScripts()
    for i = 0, scripts:size() - 1 do
        local script = scripts:get(i)
        if not CWTitleVehicle.isWreck(script:getName()) then
            table.insert(result, script)
        end
    end
    table.sort(result, CWTitleVehicle.Generator.compareScripts)
    return result
end

--[[
    Item names for the scripts, in the same order: the vehicle's script name,
    or Module_Name when two modules have a vehicle with the same name. Only
    letters, digits and _ are kept, and every name is unique.
--]]
function CWTitleVehicle.Generator.getItemNames(scripts)
    local count = {}
    for _, script in ipairs(scripts) do
        count[script:getName()] = (count[script:getName()] or 0) + 1
    end

    local names = {}
    local used = {}
    for i, script in ipairs(scripts) do
        local name = script:getName()
        if count[name] > 1 then
            name = script:getFullName()
        end
        name = (string.gsub(name, "[^%w_]", "_"))
        local unique = name
        local suffix = 2
        while used[unique] do
            unique = name .. "_" .. suffix
            suffix = suffix + 1
        end
        used[unique] = true
        names[i] = unique
    end
    return names
end

-- A script value ends at a comma and a block at a brace, and /* */ is a comment,
-- so those can not be in text values.
function CWTitleVehicle.Generator.cleanText(text)
    text = (string.gsub(tostring(text or ""), "[,{}=\r\n]", " "))
    text = (string.gsub(text, "%*/", "* /"))
    text = (string.gsub(text, "/%*", "/ *"))
    text = (string.gsub(text, "%s+", " "))
    return (string.gsub(text, "^%s*(.-)%s*$", "%1"))
end

function CWTitleVehicle.Generator.scriptLine(key, value)
    return "        " .. key .. " = " .. value .. ","
end

-- The name a pinkslip shows, in the language the game runs in.
function CWTitleVehicle.Generator.getPinkSlipName(script)
    return "PinkSlip: " .. CWTitleVehicle.getVehicleScriptName(script)
end

-- The item block of one pinkslip.
function CWTitleVehicle.Generator.buildItem(script, itemName)
    local displayName = CWTitleVehicle.Generator.cleanText(CWTitleVehicle.Generator.getPinkSlipName(script))
    local lines = {
        "    item " .. itemName,
        "    {",
        CWTitleVehicle.Generator.scriptLine("DisplayName", displayName),
        CWTitleVehicle.Generator.scriptLine("VehicleID", script:getFullName()),
    }
    for _, parameter in ipairs(CWTitleVehicle.Generator.ItemParameters) do
        table.insert(lines, CWTitleVehicle.Generator.scriptLine(parameter[1], parameter[2]))
    end
    table.insert(lines, "    }")
    return table.concat(lines, "\n")
end

-- The item script file for the scripts, with their item names.
function CWTitleVehicle.Generator.buildScript(scripts, names)
    local lines = {
        "/*",
        "    CarWanna pinkslips for " .. #scripts .. " vehicles, generated in game.",
        "    Put this file in a mod's media/scripts folder to add them to the game.",
        "*/",
        "module " .. CWTitleVehicle.Generator.MODULE .. " {",
        "    imports",
        "    {",
        "        Base",
        "    }",
    }
    for i, script in ipairs(scripts) do
        table.insert(lines, "")
        table.insert(lines, CWTitleVehicle.Generator.buildItem(script, names[i]))
    end
    table.insert(lines, "}")
    table.insert(lines, "")
    return table.concat(lines, "\n")
end

-- A JSON string: quotes and backslashes escaped, control characters dropped.
function CWTitleVehicle.Generator.jsonString(text)
    text = (string.gsub(tostring(text or ""), "%c", " "))
    text = (string.gsub(text, "\\", "\\\\"))
    text = (string.gsub(text, '"', '\\"'))
    return '"' .. text .. '"'
end

-- ItemName.json for the pinkslips: "PinkSlip.Van": "PinkSlip: <vehicle name>".
function CWTitleVehicle.Generator.buildTranslation(scripts, names)
    local lines = {}
    for i, script in ipairs(scripts) do
        local key = CWTitleVehicle.Generator.MODULE .. "." .. names[i]
        table.insert(lines, "    " .. CWTitleVehicle.Generator.jsonString(key) .. ": "
            .. CWTitleVehicle.Generator.jsonString(CWTitleVehicle.Generator.getPinkSlipName(script)))
    end
    return "{\n" .. table.concat(lines, ",\n") .. "\n}\n"
end

-- The game's language folder name, like EN or KO.
function CWTitleVehicle.Generator.getLanguage()
    local language = Translator and Translator.getLanguage and Translator.getLanguage()
    if language then
        return tostring(language:name())
    end
    return "EN"
end

-- The files to write, file name in the generated folder = text, and how many pinkslips they hold.
function CWTitleVehicle.Generator.buildFiles()
    local scripts = CWTitleVehicle.Generator.getVehicleScripts()
    local names = CWTitleVehicle.Generator.getItemNames(scripts)
    local translation = CWTitleVehicle.Generator.TRANSLATE_FOLDER .. "/" .. CWTitleVehicle.Generator.getLanguage() .. "/ItemName.json"
    local files = {
        [CWTitleVehicle.Generator.SCRIPT_FILE] = CWTitleVehicle.Generator.buildScript(scripts, names),
        [translation] = CWTitleVehicle.Generator.buildTranslation(scripts, names),
    }
    return files, #scripts
end

-- Where a file or folder in CarWanna's mod storage is, for showing to players.
function CWTitleVehicle.Generator.getStoragePath(fileName)
    -- Forward slashes: the dialog would turn a "\n" in a Windows path into a new line.
    local folder = (string.gsub(getMyDocumentFolder(), "\\", "/"))
    return folder .. "/mod_storage/" .. string.lower(CWTitleVehicle.MOD_ID) .. "/" .. fileName
end

-- Write text to a file in CarWanna's mod storage, folders in fileName are
-- created as needed. Raises an error when it fails.
function CWTitleVehicle.Generator.writeStorageFile(fileName, text)
    local writer = getModStorage(CWTitleVehicle.MOD_ID):writer(fileName)
    if not writer then
        error("the file could not be opened")
    end
    writer:write(text)
    writer:close()
end

--[[
    Build the pinkslip files and write them to the mod storage.
    Returns the number of pinkslips and the generated folder's path, or nil and the error.
--]]
function CWTitleVehicle.Generator.generate()
    local folder = CWTitleVehicle.Generator.FOLDER
    local files, count = CWTitleVehicle.Generator.buildFiles()
    for fileName, text in pairs(files) do
        local ok, err = pcall(CWTitleVehicle.Generator.writeStorageFile, folder .. "/" .. fileName, text)
        if not ok then
            print("[CarWanna]: Could not write " .. folder .. "/" .. fileName .. ": " .. tostring(err))
            return nil, tostring(err)
        end
    end
    local path = CWTitleVehicle.Generator.getStoragePath(folder)
    print("[CarWanna]: Generated " .. count .. " pinkslips in " .. path)
    return count, path
end
