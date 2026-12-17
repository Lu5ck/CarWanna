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
    left out.

    Names: every vehicle gets its name in the language the game runs in.
    Modded vehicles also get their names in every other language the active
    mods translate them to, read from the mods' IG_UI.json files. Vanilla
    names can not be read that way (a mod's IG_UI.json hides the game's own
    at the same path), so for vanilla vehicles generate again with the game
    in another language. Names an earlier run wrote are kept unless this run
    has a name for that vehicle and language.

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
-- Vehicle names in the game's IG_UI.json files: IGUI_VehicleName<script name>.
CWTitleVehicle.Generator.VEHICLE_NAME_KEY = "IGUI_VehicleName"
-- What a pinkslip is called, before the vehicle name.
CWTitleVehicle.Generator.NAME_PREFIX = "PinkSlip: "
-- Only items in this module are added to the loot tables.
CWTitleVehicle.Generator.MODULE = "PinkSlip"

-- HasKey of a pinkslip: a key comes with vehicles that have an engine or a door.
function CWTitleVehicle.Generator.getHasKey(script)
    return CWTitleVehicle.scriptNeedsKey(script) and "true" or "false"
end

-- Parameters every generated pinkslip gets, after DisplayName and VehicleID.
-- DisplayName is only used where ItemName.json has no name for the item.
-- An entry can name a CWTitleVehicle.Generator function in fn instead of a value: it is
-- looked up for each pinkslip and called with the vehicle script, so replacing it later works.
-- A value can also be a function, called the same way.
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
    { "HasKey", fn = "getHasKey" },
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
    return CWTitleVehicle.Generator.NAME_PREFIX .. CWTitleVehicle.getVehicleScriptName(script)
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
        local value = parameter[2]
        if parameter.fn then
            value = CWTitleVehicle.Generator[parameter.fn](script)
        elseif type(value) == "function" then
            value = value(script)
        end
        table.insert(lines, CWTitleVehicle.Generator.scriptLine(parameter[1], value))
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

-- ItemName.json for the pinkslips: "PinkSlip.Van": "PinkSlip: <vehicle name>",
-- for the item keys that have a name in itemNames, in the order of keys.
function CWTitleVehicle.Generator.buildTranslation(keys, itemNames)
    local lines = {}
    for _, key in ipairs(keys) do
        if itemNames[key] then
            table.insert(lines, "    " .. CWTitleVehicle.Generator.jsonString(key) .. ": "
                .. CWTitleVehicle.Generator.jsonString(itemNames[key]))
        end
    end
    return "{\n" .. table.concat(lines, ",\n") .. "\n}\n"
end

-- What a JSON escape stands for. Line breaks and tabs become spaces, a name is one line.
CWTitleVehicle.Generator.JsonEscapes = CWTitleVehicle.Generator.JsonEscapes or {
    ['"'] = '"', ["'"] = "'", ["\\"] = "\\", ["/"] = "/", b = " ", f = " ", n = " ", r = " ", t = " ",
}

--[[
    The quoted string that starts at position start of line: a JSON string, or a
    single quoted one, which the game reads too. Returns its text and the position
    after it; the text is false when it holds a character this Lua can not make.
    Returns nil when the string does not end on the line.
--]]
function CWTitleVehicle.Generator.readQuoted(line, start)
    local quote = string.sub(line, start, start)
    local stops = quote == "'" and "[\\']" or '[\\"]'
    local parts = {}
    local usable = true
    local pos = start + 1
    while true do
        local at = string.find(line, stops, pos)
        if not at then
            return nil
        end
        table.insert(parts, string.sub(line, pos, at - 1))
        if string.sub(line, at, at) == quote then
            return usable and table.concat(parts) or false, at + 1
        end
        local escaped = string.sub(line, at + 1, at + 1)
        if escaped == "u" then
            local ok, char = pcall(string.char, tonumber(string.sub(line, at + 2, at + 5), 16))
            if ok then
                table.insert(parts, char)
            else
                usable = false
            end
            pos = at + 6
        else
            table.insert(parts, CWTitleVehicle.Generator.JsonEscapes[escaped] or escaped)
            pos = at + 2
        end
    end
end

--[[
    Put the "key": "value" pairs of a translation file line whose key starts with
    prefix in names. Like the game, a later file replaces a name but an empty value
    does not. A pair must be on one line, which is how translation files are written.
--]]
function CWTitleVehicle.Generator.readTranslationLine(line, prefix, names)
    local pos = 1
    while true do
        local start = string.find(line, "[\"']", pos)
        if not start then
            return
        end
        local key, afterKey = CWTitleVehicle.Generator.readQuoted(line, start)
        if not afterKey then
            return
        end
        pos = afterKey
        local _, valueStart = string.find(line, "^%s*[:=]>?%s*[\"']", afterKey)
        if valueStart then
            local value, afterValue = CWTitleVehicle.Generator.readQuoted(line, valueStart)
            if not afterValue then
                return
            end
            pos = afterValue
            if value then
                value = string.match(value, "^%s*(.-)%s*$")
            end
            if key and value and value ~= "" and string.sub(key, 1, string.len(prefix)) == prefix then
                names[key] = value
            end
        end
    end
end

function CWTitleVehicle.Generator.readTranslationLines(reader, prefix, names)
    local line = reader:readLine()
    while line ~= nil do
        -- prefix has no pattern characters that matter, this only skips other lines
        if string.find(line, prefix) then
            CWTitleVehicle.Generator.readTranslationLine(line, prefix, names)
        end
        line = reader:readLine()
    end
end

-- Read the names of a translation file (see readTranslationLine) and close it.
function CWTitleVehicle.Generator.readTranslationFile(reader, prefix, names)
    local ok, err = pcall(CWTitleVehicle.Generator.readTranslationLines, reader, prefix, names)
    reader:close()
    if not ok then
        print("[CarWanna]: Could not read a translation file: " .. tostring(err))
    end
end

-- The folder names of the languages the game has, like EN and KO.
function CWTitleVehicle.Generator.getLanguages()
    local result = {}
    local languages = Translator and Translator.getAvailableLanguage and Translator.getAvailableLanguage()
    if languages then
        for i = 0, languages:size() - 1 do
            table.insert(result, tostring(languages:get(i):name()))
        end
    end
    if #result == 0 then
        table.insert(result, CWTitleVehicle.Generator.getLanguage())
    end
    return result
end

--[[
    Vehicle names the active mods have, by language: { KO = { IGUI_VehicleNameVan = "..." } }.
    Mods are read in load order like the game does. A mod's 42 folder file is read
    when it has one, else its common folder file (the game reads both).
--]]
function CWTitleVehicle.Generator.readModVehicleNames()
    local result = {}
    local mods = getActivatedMods()
    if not mods then
        return result
    end
    for _, language in ipairs(CWTitleVehicle.Generator.getLanguages()) do
        local path = "media/" .. CWTitleVehicle.Generator.TRANSLATE_FOLDER .. "/" .. language .. "/IG_UI.json"
        for i = 0, mods:size() - 1 do
            local reader = getModFileReader(mods:get(i), path, false)
            if reader then
                result[language] = result[language] or {}
                CWTitleVehicle.Generator.readTranslationFile(reader, CWTitleVehicle.Generator.VEHICLE_NAME_KEY, result[language])
            end
        end
    end
    return result
end

-- The ItemName.json path of a language in a template mod folder.
function CWTitleVehicle.Generator.getTranslationPath(language)
    return CWTitleVehicle.Generator.MEDIA_FOLDER .. "/" .. CWTitleVehicle.Generator.TRANSLATE_FOLDER .. "/" .. language .. "/ItemName.json"
end

-- The item names an earlier run wrote for a language in the scope's template, by item key.
function CWTitleVehicle.Generator.readWrittenNames(scope, language)
    local names = {}
    local reader = getModStorage(CWTitleVehicle.MOD_ID):reader(scope.id .. "/" .. CWTitleVehicle.Generator.getTranslationPath(language))
    if reader then
        CWTitleVehicle.Generator.readTranslationFile(reader, CWTitleVehicle.Generator.MODULE .. ".", names)
    end
    return names
end

--[[
    ItemName.json text by language for the scripts and their item names:
    every vehicle in the language the game runs in, modded vehicles in every
    other language a mod names them in, and what an earlier run wrote.
--]]
function CWTitleVehicle.Generator.buildTranslations(scope, scripts, names)
    local current = CWTitleVehicle.Generator.getLanguage()
    local keys = {}
    local byLanguage = { [current] = {} }
    local hasModVehicles = false
    for i, script in ipairs(scripts) do
        keys[i] = CWTitleVehicle.Generator.MODULE .. "." .. names[i]
        byLanguage[current][keys[i]] = CWTitleVehicle.Generator.getPinkSlipName(script)
        hasModVehicles = hasModVehicles or not CWTitleVehicle.Generator.isVanillaScript(script)
    end

    if hasModVehicles then
        for language, vehicleNames in pairs(CWTitleVehicle.Generator.readModVehicleNames()) do
            if language ~= current then
                for i, script in ipairs(scripts) do
                    local vehicleName = vehicleNames[CWTitleVehicle.Generator.VEHICLE_NAME_KEY .. script:getName()]
                    if vehicleName and not CWTitleVehicle.Generator.isVanillaScript(script) then
                        byLanguage[language] = byLanguage[language] or {}
                        byLanguage[language][keys[i]] = CWTitleVehicle.Generator.NAME_PREFIX .. vehicleName
                    end
                end
            end
        end
    end

    local result = {}
    for language, itemNames in pairs(byLanguage) do
        for key, name in pairs(CWTitleVehicle.Generator.readWrittenNames(scope, language)) do
            if itemNames[key] == nil then
                itemNames[key] = name
            end
        end
        result[language] = CWTitleVehicle.Generator.buildTranslation(keys, itemNames)
    end
    return result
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
    local files = {
        [CWTitleVehicle.Generator.VERSION_FOLDER .. "/mod.info"] = CWTitleVehicle.Generator.buildModInfo(#scripts, scope),
        [CWTitleVehicle.Generator.MEDIA_FOLDER .. "/" .. scope.script] = CWTitleVehicle.Generator.buildScript(scripts, names),
    }
    for language, text in pairs(CWTitleVehicle.Generator.buildTranslations(scope, scripts, names)) do
        files[CWTitleVehicle.Generator.getTranslationPath(language)] = text
    end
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
    -- building reads translation files and the earlier run's files, which can fail too
    local built, files, count = pcall(CWTitleVehicle.Generator.buildFiles, scope)
    if not built then
        print("[CarWanna]: Could not build the pinkslip mod: " .. tostring(files))
        return nil, tostring(files)
    end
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
