--[[  
    Generate premade pinkslips for the vanilla vehicles, the modded vehicles
    or both, as a template mod in CarWanna's mod storage:
        <Zomboid folder>/mod_storage/carwanna/<template id>/
            42/mod.info
            common/media/scripts/<script file>                          the pinkslip items
            common/media/lua/shared/Translate/<language>/ItemName.json  their names
    See Generator.Scopes for the template id and script file of each option.

    The items use the premade pinkslip format (see README.md). Copy the folder
    to <Zomboid folder>/mods to add the pinkslips to the game; with the loot
    sandbox options on they also spawn as loot. Burnt and smashed wrecks are
    left out. The names are in the language the game runs in, the game only
    has vehicle names in that language. Generating again in another language
    adds that language's names next to the others.

    Admins run it from the world context menu:
        Admin [Mods] > Generate PinkSlips > Vanilla / Mod / Both
--]]
require "CWShared"

CWTitleVehicle = CWTitleVehicle or {}
CWTitleVehicle.Generator = CWTitleVehicle.Generator or {}

--[[
    What each Generate PinkSlips option makes: which vehicles, and the template
    mod they go in. A template is meant to be renamed before sharing; its id is
    also its folder in the mod storage. Each option has its own id and script
    file, so the Vanilla and Mod templates can be installed together: when two
    mods have a script file at the same path, the game only loads one of them.
--]]
CWTitleVehicle.Generator.Scopes = CWTitleVehicle.Generator.Scopes or {
    Vanilla = { vanilla = true, mod = false, id = "CWPinkSlipTemplateVanilla",
        name = "CarWanna PinkSlip Template Vanilla", script = "scripts/cw_pinkslips_vanilla.txt" },
    Mod = { vanilla = false, mod = true, id = "CWPinkSlipTemplateMod",
        name = "CarWanna PinkSlip Template Mod", script = "scripts/cw_pinkslips_mod.txt" },
    Both = { vanilla = true, mod = true, id = "CWPinkSlipTemplate",
        name = "CarWanna PinkSlip Template", script = "scripts/cw_pinkslips.txt" },
}
-- The options in menu order.
CWTitleVehicle.Generator.SCOPE_ORDER = CWTitleVehicle.Generator.SCOPE_ORDER or { "Vanilla", "Mod", "Both" }
-- The game marks scripts it loaded from its own files with this instead of a mod id.
CWTitleVehicle.Generator.VANILLA_SOURCE = "pz-vanilla"
-- Where the files go in the mod folder.
CWTitleVehicle.Generator.VERSION_FOLDER = "42"
CWTitleVehicle.Generator.MEDIA_FOLDER = "common/media"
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

-- The id of the mod whose script file first defined the vehicle, or VANILLA_SOURCE
-- for the game's own vehicles. A mod that only adds to a vanilla vehicle does not change it.
function CWTitleVehicle.Generator.getScriptSource(script)
    local bodies = script:getLoadedScriptBodies()
    if bodies and bodies:size() > 0 then
        -- mod id, body, mod id, body...
        return bodies:get(0)
    end
    return nil
end

function CWTitleVehicle.Generator.isVanillaScript(script)
    return CWTitleVehicle.Generator.getScriptSource(script) == CWTitleVehicle.Generator.VANILLA_SOURCE
end

function CWTitleVehicle.Generator.isInScope(script, scope)
    if CWTitleVehicle.Generator.isVanillaScript(script) then
        return scope.vanilla == true
    end
    return scope.mod == true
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

-- mod.info of the generated mod, it needs CarWanna to claim the pinkslips.
-- The game reads a line holding "name=" or "require=" as that key, so the description has no "=".
function CWTitleVehicle.Generator.buildModInfo(count, scope)
    local lines = {
        "name=" .. scope.name,
        "id=" .. scope.id,
        "description=CarWanna pinkslips for " .. count .. " vehicles, generated in game. "
            .. "Rename the folder and change the name and id before you share it.",
        "require=\\" .. CWTitleVehicle.MOD_ID,
        "loadModAfter=\\" .. CWTitleVehicle.MOD_ID,
        "category=vehicle",
        "versionMin=42.0",
        "",
    }
    return table.concat(lines, "\n")
end

-- The files of a scope's template, path in the mod folder = text, and how many pinkslips they hold.
function CWTitleVehicle.Generator.buildFiles(scope)
    -- Names come from every vehicle, so a pinkslip has the same item name whichever option made it.
    local allScripts = CWTitleVehicle.Generator.getVehicleScripts()
    local allNames = CWTitleVehicle.Generator.getItemNames(allScripts)
    local scripts, names = {}, {}
    for i, script in ipairs(allScripts) do
        if CWTitleVehicle.Generator.isInScope(script, scope) then
            table.insert(scripts, script)
            table.insert(names, allNames[i])
        end
    end
    local media = CWTitleVehicle.Generator.MEDIA_FOLDER .. "/"
    local translation = media .. CWTitleVehicle.Generator.TRANSLATE_FOLDER .. "/" .. CWTitleVehicle.Generator.getLanguage() .. "/ItemName.json"
    local modInfo = CWTitleVehicle.Generator.buildModInfo(#scripts, scope)
    local files = {
        [CWTitleVehicle.Generator.VERSION_FOLDER .. "/mod.info"] = modInfo,
        [media .. scope.script] = CWTitleVehicle.Generator.buildScript(scripts, names),
        [translation] = CWTitleVehicle.Generator.buildTranslation(scripts, names),
    }
    return files, #scripts
end

-- A path in the Zomboid folder, for showing to players.
function CWTitleVehicle.Generator.getDocumentPath(subPath)
    -- Forward slashes: the dialog would turn a "\n" in a Windows path into a new line.
    return (string.gsub(getMyDocumentFolder(), "\\", "/")) .. "/" .. subPath
end

-- Where a file or folder in CarWanna's mod storage is, for showing to players.
function CWTitleVehicle.Generator.getStoragePath(fileName)
    return CWTitleVehicle.Generator.getDocumentPath("mod_storage/" .. string.lower(CWTitleVehicle.MOD_ID) .. "/" .. fileName)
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
    Build the pinkslip mod of an option (a Scopes key, Both when nil) and write
    it to the mod storage. Returns the number of pinkslips and the mod folder's
    path, 0 when there are no such vehicles (nothing is written), or nil and the error.
--]]
function CWTitleVehicle.Generator.generate(scopeName)
    local scope = CWTitleVehicle.Generator.Scopes[scopeName or "Both"]
    if not scope then
        return nil, "unknown option " .. tostring(scopeName)
    end
    local folder = scope.id
    local files, count = CWTitleVehicle.Generator.buildFiles(scope)
    if count == 0 then
        return 0
    end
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
