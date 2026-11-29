local LrApplication = import "LrApplication"
local LrBinding = import "LrBinding"
local LrDialogs = import "LrDialogs"
local LrView = import "LrView"
local LrFunctionContext = import "LrFunctionContext"
local LrTasks = import "LrTasks"
local LrFileUtils = import "LrFileUtils"
local LrPathUtils = import "LrPathUtils"

local f = LrView.osFactory()

local function makeCurve(base)
    base = math.max(1, math.min(254, math.floor(base + 0.5)))
    return { 0, 255, base, 0, 255, 0 }
end

local function makeCurveSettings(red, green, blue)
    return {
        ToneCurveName2012 = "Custom",
        ToneCurvePV2012 = { 0, 0, 255, 255 },
        ToneCurvePV2012Red = makeCurve(red),
        ToneCurvePV2012Green = makeCurve(green),
        ToneCurvePV2012Blue = makeCurve(blue),
    }
end

local FILM_STYLES = {
    Neutral = { title = "Neutral", contrast = 0, saturation = 0, warmth = 0, fade = 0 },
    NaturalPortrait = { title = "Natural Portrait", contrast = -16, saturation = -20, warmth = 8, fade = 0 },
    WarmConsumer = { title = "Warm Consumer", contrast = -8, saturation = 20, warmth = 24, fade = 0 },
    VividColor = { title = "Vivid Color", contrast = 25, saturation = 48, warmth = 0, fade = 0 },
    FadedVintage = { title = "Faded Vintage", contrast = -36, saturation = -32, warmth = 18, fade = 2 },
    ClassicBW = { title = "Classic B&W", contrast = 18, saturation = -100, warmth = 0, fade = 0 },
    Sepia = { title = "Sepia", contrast = 8, saturation = -100, warmth = 0, fade = 0,
        shadowHue = 32, shadowSaturation = 28, highlightHue = 42, highlightSaturation = 18 },
    CrossProcess = { title = "Cross Process (E-6)", contrast = -16, saturation = -12, warmth = 14, fade = 1,
        shadowHue = 28, shadowSaturation = 16, highlightHue = 38, highlightSaturation = 22 },
    Kodachrome = { title = "Kodachrome", contrast = 18, saturation = 18, warmth = 8, fade = 0,
        shadowHue = 215, shadowSaturation = 8, highlightHue = 42, highlightSaturation = 12 },
    Polaroid = { title = "Polaroid Instant", contrast = -24, saturation = -24, warmth = 10, fade = 2,
        shadowHue = 325, shadowSaturation = 14, highlightHue = 44, highlightSaturation = 16 },
    BlueGreenGlow = { title = "Blue-Green Glow", contrast = 28, saturation = -8, warmth = -10, fade = 0,
        shadowHue = 190, shadowSaturation = 28, highlightHue = 155, highlightSaturation = 20,
        clarity = -10, highlights = 12 },
}

local function getFilmStyle(style, strength)
    local profile = FILM_STYLES[style] or FILM_STYLES.Neutral
    local amount = math.max(0, math.min(100, strength or 100)) / 100
    return {
        contrast = profile.contrast * amount,
        saturation = profile.saturation * amount,
        warmth = profile.warmth * amount,
        fade = profile.fade * amount,
        monochrome = style == "ClassicBW",
        sepia = style == "Sepia",
        splitTone = profile.shadowHue ~= nil,
        shadowHue = profile.shadowHue,
        shadowSaturation = (profile.shadowSaturation or 0) * amount,
        highlightHue = profile.highlightHue,
        highlightSaturation = (profile.highlightSaturation or 0) * amount,
        clarity = (profile.clarity or 0) * amount,
        highlights = (profile.highlights or 0) * amount,
    }
end

local function applySettings(catalog, photos, settings, originalExposures, exposureOffset,
    originalTemperatures, temperatureOffset, originalWhites, whitesOffset, originalBlacks, blacksOffset,
    style, styleStrength, originalContrasts, originalSaturations,
    originalSplitShadowHues, originalSplitShadowSaturations,
    originalSplitHighlightHues, originalSplitHighlightSaturations,
    originalClarities, originalHighlights)
    local filmStyle = getFilmStyle(style, styleStrength)
    local status
    local ok, err = LrTasks.pcall(function()
        status = catalog:withWriteAccessDo("Convert color negative to positive", function()
            for index, photo in ipairs(photos) do
                local photoSettings = {}
                for key, value in pairs(settings) do photoSettings[key] = value end
                if originalExposures and exposureOffset then
                    local original = originalExposures[index]
                    -- The inversion curve reverses the visual effect of input exposure.
                    photoSettings[original.key] = original.value - exposureOffset
                end
                if originalTemperatures and temperatureOffset then
                    local original = originalTemperatures[index]
                    if original.raw then
                        photoSettings[original.key] = math.max(2000, math.min(50000,
                            original.value * (2 ^ (-temperatureOffset / 400))))
                    else
                        photoSettings[original.key] = math.max(-100, math.min(100,
                            original.value - temperatureOffset))
                    end
                end
                if originalWhites and whitesOffset then
                    -- Inversion swaps the endpoint regions and reverses their direction.
                    local original = originalBlacks[index]
                    photoSettings[original.key] = math.max(-100, math.min(100,
                        original.value - whitesOffset))
                end
                if originalBlacks and blacksOffset then
                    local original = originalWhites[index]
                    photoSettings[original.key] = math.max(-100, math.min(100,
                        original.value - blacksOffset))
                end
                if originalContrasts then
                    local original = originalContrasts[index]
                    photoSettings[original.key] = math.max(-100, math.min(100,
                        original.value + filmStyle.contrast))
                end
                if originalClarities and filmStyle.clarity ~= 0 then
                    local original = originalClarities[index]
                    photoSettings[original.key] = math.max(-100, math.min(100,
                        original.value + filmStyle.clarity))
                end
                if originalHighlights and filmStyle.highlights ~= 0 then
                    local original = originalHighlights[index]
                    photoSettings[original.key] = math.max(-100, math.min(100,
                        original.value + filmStyle.highlights))
                end
                if originalSaturations then
                    local original = originalSaturations[index]
                    if filmStyle.monochrome or filmStyle.sepia then
                        photoSettings[original.key] = -100
                    else
                        photoSettings[original.key] = math.max(-100, math.min(100,
                            original.value + filmStyle.saturation))
                    end
                end
                if filmStyle.splitTone then
                    local function blendHue(original, target)
                        local delta = (target - original + 180) % 360 - 180
                        return (original + delta * (styleStrength / 100)) % 360
                    end
                    local shadowHue = originalSplitShadowHues[index]
                    local shadowSaturation = originalSplitShadowSaturations[index]
                    local highlightHue = originalSplitHighlightHues[index]
                    local highlightSaturation = originalSplitHighlightSaturations[index]
                    photoSettings.SplitToningShadowHue = blendHue(shadowHue.value, filmStyle.shadowHue)
                    photoSettings.SplitToningShadowSaturation = shadowSaturation.value +
                        (filmStyle.shadowSaturation - shadowSaturation.value) * (styleStrength / 100)
                    photoSettings.SplitToningHighlightHue = blendHue(highlightHue.value, filmStyle.highlightHue)
                    photoSettings.SplitToningHighlightSaturation = highlightSaturation.value +
                        (filmStyle.highlightSaturation - highlightSaturation.value) * (styleStrength / 100)
                end
                if filmStyle.warmth ~= 0 and originalTemperatures then
                    local original = originalTemperatures[index]
                    if original.raw then
                        photoSettings[original.key] = math.max(2000, math.min(50000,
                            original.value * (2 ^ ((filmStyle.warmth - (temperatureOffset or 0)) / 400))))
                    else
                        photoSettings[original.key] = math.max(-100, math.min(100,
                            original.value - (temperatureOffset or 0) + filmStyle.warmth))
                    end
                end
                if filmStyle.fade > 0 then
                    photoSettings.ToneCurvePV2012 = {
                        0, math.floor(12 * filmStyle.fade + 0.5),
                        64, math.floor(68 * filmStyle.fade + 64 * (1 - filmStyle.fade) + 0.5),
                        192, math.floor(187 * filmStyle.fade + 192 * (1 - filmStyle.fade) + 0.5),
                        255, math.floor(249 * filmStyle.fade + 255 * (1 - filmStyle.fade) + 0.5),
                    }
                end
                photo:applyDevelopSettings(photoSettings)
            end
        end, { timeout = 30 })
    end)
    if not ok then return false, tostring(err) end
    if status ~= "executed" then
        return false, "Lightroom could not obtain catalog write access within 30 seconds."
    end
    return true
end

local function createPreview(photo)
    local jpegData, previewError
    local complete = false
    local request = photo:requestJpegThumbnail(1440, 960, function(data, err)
        jpegData, previewError, complete = data, err, true
    end)
    while not complete do LrTasks.sleep(0.1) end
    request = nil
    if not jpegData then return nil, previewError or "Lightroom could not generate a preview." end

    local path = LrFileUtils.chooseUniqueFileName(LrPathUtils.child(
        LrPathUtils.getStandardFilePath("temp"), "NegativeToPositivePreview.jpg"))
    local file, err = io.open(path, "wb")
    if not file then return nil, err or "Could not create the preview file." end
    local wrote, writeError = file:write(jpegData)
    file:close()
    if not wrote then
        LrFileUtils.delete(path)
        return nil, writeError or "Could not write the preview file."
    end
    return path
end

local function quoteArgument(value)
    return '"' .. tostring(value):gsub('"', '\\"') .. '"'
end

local function helperPath()
    local helperName = WIN_ENV and "NegativeToPositiveHelper.exe" or "NegativeToPositiveHelper"
    return LrPathUtils.child(LrPathUtils.child(
        LrPathUtils.child(_PLUGIN.path, "Helpers"), "NegativeToPositiveHelper"), helperName)
end

local function helperCommand(operation, arguments)
    local command = quoteArgument(helperPath()) .. " " .. operation .. " " .. arguments
    -- LrTasks.execute passes the string through the OS shell. On Windows,
    -- Lightroom's SDK requires the entire command to be quoted as well.
    return WIN_ENV and ('"' .. command .. '"') or command
end

local function readRGB(path)
    local file = io.open(path, "r")
    if not file then return nil end
    local contents = file:read("*a")
    file:close()
    local red, green, blue = contents:match("^(%d+),(%d+),(%d+)$")
    return tonumber(red), tonumber(green), tonumber(blue)
end

local function readHelperError(path)
    local file = io.open(path .. ".error", "r")
    if not file then return nil end
    local contents = file:read("*a")
    file:close()
    LrFileUtils.delete(path .. ".error")
    return contents ~= "" and contents or nil
end

local function getTemperatureSetting(photo)
    local settings = photo:getDevelopSettings()
    if settings.Temperature and settings.Temperature > 1000 then
        return { key = "Temperature", value = settings.Temperature, raw = true }
    end
    if settings.IncrementalTemperature ~= nil then
        return { key = "IncrementalTemperature", value = settings.IncrementalTemperature, raw = false }
    end
    if settings.Temperature ~= nil then
        return { key = "Temperature", value = settings.Temperature, raw = false }
    end
    return { key = "IncrementalTemperature", value = 0, raw = false }
end

local function getToneSetting(photo, modernKey, legacyKey)
    local settings = photo:getDevelopSettings()
    if settings[modernKey] ~= nil then
        return { key = modernKey, value = settings[modernKey] }
    end
    return { key = legacyKey, value = settings[legacyKey] or 0 }
end

local function askBase(previewPath, previewError)
    local answer
    LrFunctionContext.callWithContext("Negative to Positive dialog", function(context)
        local tempPaths = {}
        if previewPath then tempPaths[#tempPaths + 1] = previewPath end
        context:addCleanupHandler(function()
            for _, path in ipairs(tempPaths) do LrFileUtils.delete(path) end
        end)

        local props = LrBinding.makePropertyTable(context)
        props.red, props.green, props.blue = 242, 178, 92
        props.exposure = 0
        props.temperature = 0
        props.whites, props.blacks = 0, 0
        props.filmStyle, props.styleStrength = "Neutral", 50
        props.previewPath = previewPath
        local bundledHelperPath = helperPath()
        local helperAvailable = LrFileUtils.exists(bundledHelperPath)
        if not previewPath then
            props.status = "Preview unavailable: " .. tostring(previewError or "unknown error")
        elseif helperAvailable then
            props.status = "Sample the original rendered image or update the conversion preview."
        else
            props.status = "Bundled helper not found at " .. bundledHelperPath .. ". Enter RGB manually; preview and sampling are unavailable."
        end
        props.busy = false
        props.canPick = previewPath ~= nil and helperAvailable
        props.canPreview = helperAvailable
        props.canApply = true
        props.dialogFinished = false
        local sliderPreviewTaskRunning = false

        local function renderPreview(red, green, blue, exposure, temperature, whites, blacks)
            if not helperAvailable then return end
            local filmStyle = props.filmStyle or "Neutral"
            local styleStrength = tonumber(props.styleStrength) or 100
            props.busy, props.canPick, props.canPreview, props.canApply = true, false, false, false
            props.status = "Rendering converted preview..."
            LrTasks.startAsyncTask(function()
                local succeeded, err = LrTasks.pcall(function()
                    if not previewPath then error(previewError or "No source preview is available.") end
                    local outputPath = LrFileUtils.chooseUniqueFileName(LrPathUtils.child(
                        LrPathUtils.getStandardFilePath("temp"), "NegativeToPositiveConverted.jpg"))
                    tempPaths[#tempPaths + 1] = outputPath
                    local command = helperCommand("render",
                        quoteArgument(previewPath) .. " " .. quoteArgument(outputPath) .. " " ..
                        red .. " " .. green .. " " .. blue .. " " ..
                        string.format("%.3f", -exposure) .. " " ..
                        string.format("%.3f", temperature) .. " " .. whites .. " " .. blacks .. " " ..
                        quoteArgument(filmStyle) .. " " .. string.format("%.1f", styleStrength))
                    local ok, exitCode = LrTasks.pcall(function()
                        return LrTasks.execute(command)
                    end)
                    if not ok or exitCode ~= 0 or not LrFileUtils.exists(outputPath) then
                        error("Could not run the bundled helper at " .. bundledHelperPath ..
                            ". Exit code: " .. tostring(exitCode))
                    end
                    props.previewPath = outputPath
                end)
                props.status = succeeded
                    and "Converted preview updated (approximate). Adjust RGB and update again, or Apply to selected photos."
                    or "Preview update failed. See the error details."
                props.busy = false
                props.canPick = previewPath ~= nil
                props.canPreview, props.canApply = true, true
                if not succeeded then
                    LrDialogs.message("Preview helper failed",
                        "The bundled helper could not render the preview.\n\nExpected executable:\n" ..
                        bundledHelperPath .. "\n\nDetails:\n" .. tostring(err), "critical")
                end
            end)
        end

        local function estimateOrangeBase()
            if props.busy or not previewPath or not helperAvailable then return end
            props.busy, props.canPick, props.canPreview, props.canApply = true, false, false, false
            props.status = "Searching for bright, less-saturated orange pixels..."
            LrTasks.startAsyncTask(function()
                local command = "(not constructed)"
                local succeeded, rgb = LrTasks.pcall(function()
                    local resultPath = LrFileUtils.chooseUniqueFileName(LrPathUtils.child(
                        LrPathUtils.getStandardFilePath("temp"), "NegativeToPositiveRGB.txt"))
                    tempPaths[#tempPaths + 1] = resultPath
                    command = helperCommand("estimate",
                        quoteArgument(previewPath) .. " " .. quoteArgument(resultPath))
                    local ok, exitCode = LrTasks.pcall(function()
                        return LrTasks.execute(command)
                    end)
                    if not ok or exitCode ~= 0 then
                        local helperError = readHelperError(resultPath)
                        error(helperError or ("Helper exited without writing a diagnostic file. Exit code: " ..
                            tostring(exitCode)))
                    end
                    local red, green, blue = readRGB(resultPath)
                    LrFileUtils.delete(resultPath)
                    if not red or not green or not blue or red < 1 or red > 254 or
                        green < 1 or green > 254 or blue < 1 or blue > 254 then
                        error("Could not read the orange-pixel estimate.")
                    end
                    return { red, green, blue }
                end)

                if succeeded then
                    props.red, props.green, props.blue = rgb[1], rgb[2], rgb[3]
                    renderPreview(rgb[1], rgb[2], rgb[3], tonumber(props.exposure) or 0,
                        tonumber(props.temperature) or 0, tonumber(props.whites) or 0,
                        tonumber(props.blacks) or 0)
                else
                    props.status = "Orange estimate unavailable. See the error details."
                    props.busy = false
                    props.canPick, props.canPreview, props.canApply = true, true, true
                    LrDialogs.message("Orange base estimate failed",
                        "The bundled helper could not estimate the film base.\n\nExpected executable:\n" ..
                        bundledHelperPath .. "\n\nCommand:\n" .. tostring(command) ..
                        "\n\nDetails:\n" .. tostring(rgb), "critical")
                end
            end)
        end

        local function scheduleSliderPreview()
            if sliderPreviewTaskRunning then return end
            sliderPreviewTaskRunning = true
            LrTasks.startAsyncTask(function()
                local observedValues = table.concat({
                    tostring(props.exposure), tostring(props.temperature),
                    tostring(props.whites), tostring(props.blacks),
                    tostring(props.filmStyle), tostring(props.styleStrength),
                }, ":")
                while not props.dialogFinished do
                    LrTasks.sleep(0.35)
                    local currentValues = table.concat({
                        tostring(props.exposure), tostring(props.temperature),
                        tostring(props.whites), tostring(props.blacks),
                        tostring(props.filmStyle), tostring(props.styleStrength),
                    }, ":")
                    if currentValues == observedValues and not props.busy then break end
                    observedValues = currentValues
                end

                sliderPreviewTaskRunning = false
                if props.dialogFinished then return end
                local red, green, blue = tonumber(props.red), tonumber(props.green), tonumber(props.blue)
                local exposure = tonumber(props.exposure)
                local temperature = tonumber(props.temperature)
                local whites, blacks = tonumber(props.whites), tonumber(props.blacks)
                if red and green and blue and exposure and red >= 1 and red <= 254 and
                    green >= 1 and green <= 254 and blue >= 1 and blue <= 254 and
                    exposure >= -5 and exposure <= 5 and temperature and
                    temperature >= -100 and temperature <= 100 and whites and blacks and
                    whites >= -100 and whites <= 100 and blacks >= -100 and blacks <= 100 then
                    renderPreview(red, green, blue, exposure, temperature, whites, blacks)
                end
            end)
        end

        props:addObserver("exposure", scheduleSliderPreview)
        props:addObserver("temperature", scheduleSliderPreview)
        props:addObserver("whites", scheduleSliderPreview)
        props:addObserver("blacks", scheduleSliderPreview)
        props:addObserver("filmStyle", function()
            props.styleStrength = 50
            scheduleSliderPreview()
        end)
        props:addObserver("styleStrength", scheduleSliderPreview)

        if previewPath and helperAvailable then estimateOrangeBase() end

        local result = LrDialogs.presentModalDialog {
            title = "Negative to Positive - film base",
            actionVerb = "Apply to selected photos",
            cancelVerb = "Cancel",
            actionBinding = { enabled = { bind_to_object = props, key = "canApply" } },
            contents = f:column {
                spacing = f:control_spacing(),
                bind_to_object = props,
                f:static_text {
                    title = "Enter clear film edge / orange base RGB values (0-255), or sample the preview.",
                    width = 500,
                },
                f:picture { value = LrView.bind "previewPath", width = 720, height = 480, frame_width = 1 },
                f:row {
                    f:push_button {
                    title = "Pick RGB from preview...",
                    enabled = LrView.bind "canPick",
                    action = function()
                        local samplePath = previewPath
                        if props.busy or not samplePath then return end
                        props.busy, props.canApply, props.canPick = true, false, false
                        props.status = "Choose a point in the picker window, or cancel it."
                        LrTasks.startAsyncTask(function()
                            local autoPreviewStarted = false
                            local resultPath = LrFileUtils.chooseUniqueFileName(LrPathUtils.child(
                                LrPathUtils.getStandardFilePath("temp"), "NegativeToPositiveRGB.txt"))
                            tempPaths[#tempPaths + 1] = resultPath
                            local command = helperCommand("pick",
                                quoteArgument(samplePath) .. " " .. quoteArgument(resultPath))
                            local ok, exitCode = LrTasks.pcall(function()
                                return LrTasks.execute(command)
                            end)
                            if ok and exitCode == 0 then
                                local red, green, blue = readRGB(resultPath)
                                if red and green and blue and red >= 1 and red <= 254 and
                                    green >= 1 and green <= 254 and blue >= 1 and blue <= 254 then
                                    props.red, props.green, props.blue = red, green, blue
                                    renderPreview(red, green, blue,
                                        tonumber(props.exposure) or 0, tonumber(props.temperature) or 0,
                                        tonumber(props.whites) or 0, tonumber(props.blacks) or 0)
                                    autoPreviewStarted = true
                                else
                                    props.status = "The picker did not return a color. You can try again."
                                end
                            elseif ok then
                                props.status = "Picker closed without a selection. Bundled helper: " .. bundledHelperPath
                            else
                                props.status = "Could not launch the bundled picker. See the error details."
                                LrDialogs.message("Pixel picker failed",
                                    "Could not launch the bundled helper.\n\nExpected executable:\n" ..
                                    bundledHelperPath .. "\n\nDetails:\n" .. tostring(exitCode), "critical")
                            end
                            LrFileUtils.delete(resultPath)
                            if not autoPreviewStarted then
                                props.busy, props.canApply, props.canPick = false, true, true
                            end
                        end)
                    end,
                    },
                    f:push_button {
                    title = "Estimate RGB from orange pixels",
                    enabled = LrView.bind "canPick",
                    action = function()
                        estimateOrangeBase()
                    end,
                    },
                },
                f:static_text { title = LrView.bind "status", width = 500 },
                f:row {
                    f:static_text { title = "Film style", width = 110 },
                    f:popup_menu {
                        value = LrView.bind "filmStyle",
                        items = {
                            { title = "Natural Portrait", value = "NaturalPortrait" },
                            { title = "Warm Consumer", value = "WarmConsumer" },
                            { title = "Vivid Color", value = "VividColor" },
                            { title = "Faded Vintage", value = "FadedVintage" },
                            { title = "Classic B&W", value = "ClassicBW" },
                            { title = "Sepia", value = "Sepia" },
                            { title = "Cross Process (E-6)", value = "CrossProcess" },
                            { title = "Kodachrome", value = "Kodachrome" },
                            { title = "Polaroid Instant", value = "Polaroid" },
                            { title = "Blue-Green Glow", value = "BlueGreenGlow" },
                            { title = "None", value = "Neutral" },
                        },
                    },
                    f:static_text { title = "Strength (B&W: contrast)", width = 135 },
                    f:slider { value = LrView.bind "styleStrength", min = 0, max = 100, width = 220 },
                    f:edit_field { value = LrView.bind "styleStrength", width_in_chars = 6 },
                },
                f:row {
                    f:static_text { title = "Red", width = 70 },
                    f:edit_field { value = LrView.bind "red", width_in_chars = 8 },
                    f:static_text { title = "Green", width = 70 },
                    f:edit_field { value = LrView.bind "green", width_in_chars = 8 },
                    f:static_text { title = "Blue", width = 70 },
                    f:edit_field { value = LrView.bind "blue", width_in_chars = 8 },
                    f:push_button {
                        title = "Apply conversion to preview",
                        enabled = LrView.bind "canPreview",
                        action = function()
                            if props.busy then return end
                            local red = tonumber(props.red)
                            local green = tonumber(props.green)
                            local blue = tonumber(props.blue)
                            local exposure = tonumber(props.exposure)
                            local temperature = tonumber(props.temperature)
                            local whites, blacks = tonumber(props.whites), tonumber(props.blacks)
                            if not red or not green or not blue or red < 1 or red > 254 or
                                green < 1 or green > 254 or blue < 1 or blue > 254 or
                                not exposure or exposure < -5 or exposure > 5 or
                                not temperature or temperature < -100 or temperature > 100 or
                                not whites or whites < -100 or whites > 100 or
                                not blacks or blacks < -100 or blacks > 100 then
                                props.status = "Check RGB, exposure, temperature, Whites, and Blacks values."
                                return
                            end
                            renderPreview(red, green, blue, exposure, temperature, whites, blacks)
                        end,
                    },
                },
                f:row {
                    f:static_text { title = "Exposure (stops; right = brighter)", width = 170 },
                    f:slider { value = LrView.bind "exposure", min = -5, max = 5, width = 250 },
                    f:edit_field { value = LrView.bind "exposure", width_in_chars = 7 },
                },
                f:row {
                    f:static_text { title = "Temperature (cooler / warmer)", width = 170 },
                    f:slider { value = LrView.bind "temperature", min = -100, max = 100, width = 250 },
                    f:edit_field { value = LrView.bind "temperature", width_in_chars = 7 },
                },
                f:row {
                    f:static_text { title = "Whites (right = brighter)", width = 170 },
                    f:slider { value = LrView.bind "whites", min = -100, max = 100, width = 250 },
                    f:edit_field { value = LrView.bind "whites", width_in_chars = 7 },
                },
                f:row {
                    f:static_text { title = "Blacks (right = lifted)", width = 170 },
                    f:slider { value = LrView.bind "blacks", min = -100, max = 100, width = 250 },
                    f:edit_field { value = LrView.bind "blacks", width_in_chars = 7 },
                },
                f:static_text {
                    title = "Preview updates do not change catalog photos. Use the dialog's Apply action to commit curves, or Cancel to discard.",
                    width = 500,
                },
            },
        }

        props.dialogFinished = true
        while props.busy or sliderPreviewTaskRunning do LrTasks.sleep(0.1) end
        if result == "ok" then
            answer = {
                red = tonumber(props.red),
                green = tonumber(props.green),
                blue = tonumber(props.blue),
                exposure = tonumber(props.exposure),
                temperature = tonumber(props.temperature),
                whites = tonumber(props.whites),
                blacks = tonumber(props.blacks),
                filmStyle = props.filmStyle,
                styleStrength = tonumber(props.styleStrength),
            }
        end
    end)

    if not answer then return nil end
    local r, g, b = answer.red, answer.green, answer.blue
    if not r or not g or not b or r < 1 or r > 254 or g < 1 or g > 254 or b < 1 or b > 254 then
        LrDialogs.message("Invalid RGB values", "Each value must be numeric and between 1 and 254.", "warning")
        return nil
    end
    local exposure = tonumber(answer.exposure)
    if not exposure or exposure < -5 or exposure > 5 then
        LrDialogs.message("Invalid exposure", "Exposure adjustment must be between -5 and +5 stops.", "warning")
        return nil
    end
    local temperature = tonumber(answer.temperature)
    if not temperature or temperature < -100 or temperature > 100 then
        LrDialogs.message("Invalid temperature", "Temperature adjustment must be between -100 and +100.", "warning")
        return nil
    end
    local whites, blacks = tonumber(answer.whites), tonumber(answer.blacks)
    if not whites or whites < -100 or whites > 100 or not blacks or blacks < -100 or blacks > 100 then
        LrDialogs.message("Invalid Whites/Blacks", "Whites and Blacks must each be between -100 and +100.", "warning")
        return nil
    end
    local styleStrength = tonumber(answer.styleStrength)
    if not styleStrength or styleStrength < 0 or styleStrength > 100 then
        LrDialogs.message("Invalid style strength", "Film style strength must be between 0 and 100.", "warning")
        return nil
    end
    return r, g, b, exposure, temperature, whites, blacks, answer.filmStyle, styleStrength
end

local function main()
    local catalog = LrApplication.activeCatalog()
    local photos = catalog:getTargetPhotos()
    if not photos or #photos == 0 then
        LrDialogs.message("Negative to Positive", "Select one or more photos in Library first.", "info")
        return
    end

    local previewPhoto = catalog:getTargetPhoto() or photos[1]
    local originalExposures = {}
    local originalTemperatures = {}
    local originalWhites, originalBlacks = {}, {}
    for index, photo in ipairs(photos) do
        local settings = photo:getDevelopSettings()
        if settings.Exposure2012 ~= nil then
            originalExposures[index] = { key = "Exposure2012", value = settings.Exposure2012 }
        else
            originalExposures[index] = { key = "Exposure", value = settings.Exposure or 0 }
        end
        originalTemperatures[index] = getTemperatureSetting(photo)
        originalWhites[index] = getToneSetting(photo, "Whites2012", "Whites")
        originalBlacks[index] = getToneSetting(photo, "Blacks2012", "Blacks")
    end
    local previewPath, previewError = createPreview(previewPhoto)
    local red, green, blue, exposureOffset, temperatureOffset, whitesOffset, blacksOffset, filmStyle, styleStrength =
        askBase(previewPath, previewError)
    if not red then return end

    local originalContrasts, originalSaturations = {}, {}
    local originalClarities, originalHighlights = {}, {}
    local originalSplitShadowHues, originalSplitShadowSaturations = {}, {}
    local originalSplitHighlightHues, originalSplitHighlightSaturations = {}, {}
    for index, photo in ipairs(photos) do
        originalContrasts[index] = getToneSetting(photo, "Contrast2012", "Contrast")
        originalSaturations[index] = getToneSetting(photo, "Saturation", "Saturation")
        originalClarities[index] = getToneSetting(photo, "Clarity2012", "Clarity")
        originalHighlights[index] = getToneSetting(photo, "Highlights2012", "Highlights")
        originalSplitShadowHues[index] = getToneSetting(photo, "SplitToningShadowHue", "SplitToningShadowHue")
        originalSplitShadowSaturations[index] = getToneSetting(photo, "SplitToningShadowSaturation", "SplitToningShadowSaturation")
        originalSplitHighlightHues[index] = getToneSetting(photo, "SplitToningHighlightHue", "SplitToningHighlightHue")
        originalSplitHighlightSaturations[index] = getToneSetting(photo, "SplitToningHighlightSaturation", "SplitToningHighlightSaturation")
    end

    local applied, err = applySettings(
        catalog, photos, makeCurveSettings(red, green, blue), originalExposures, exposureOffset,
        originalTemperatures, temperatureOffset, originalWhites, whitesOffset,
        originalBlacks, blacksOffset, filmStyle, styleStrength, originalContrasts, originalSaturations,
        originalSplitShadowHues, originalSplitShadowSaturations,
        originalSplitHighlightHues, originalSplitHighlightSaturations,
        originalClarities, originalHighlights)
    if not applied then
        LrDialogs.message("Conversion failed", "Lightroom could not apply the tone curves.\n\n" .. tostring(err), "critical")
        return
    end
end

LrTasks.startAsyncTask(main)
