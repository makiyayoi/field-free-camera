-- The list of controls at the lower left while the free camera is open. Looks like the key hints of yayoi-mcm.
-- It must never disturb the free camera itself, so nothing here can raise an error.
local actions = require "actions"
local input = require "input"
local notice = require "notice"
local controls = {}

local WHITE, GOLD, KEY = { R = 0.85, G = 0.85, B = 0.85, A = 1 }, { R = 1, G = 0.7, B = 0.1, A = 1 }, { R = 0.8, G = 0.6, B = 0.25, A = 1 }
local BACK = { R = 0, G = 0, B = 0, A = 0.6 }
local MAP_UI = { class = "/Game/Blueprints/UI/Map/WB_MapUI" }
local CORNER = { Minimum = { X = 0, Y = 1 }, Maximum = { X = 0, Y = 1 } }       -- positions count from the lower left corner of the screen
local LEFT, BOTTOM, WIDTH, MARGIN, STEP, ACTION, SIZE = 24, 24, 364, 14, 22, 204, 12

-- { key, action }, in English in every language like the key hints of yayoi-mcm. No characters that the font of the English version lacks.
-- Both lists are equally long.
local KEYBOARD = { { "W A S D", "Move" }, { "E / Q", "Up / Down" }, { "Mouse", "Look" }, { "Right Click", "Fast" }, { "Left Shift", "Slow" },
                   { "Space", "Show / Hide Hero" }, { "Tab", "Show / Hide Help" }, { "{end}", "End" } }
local PAD = { { "Left Stick", "Move" }, { "D-pad Up / Down", "Up / Down" }, { "Right Stick", "Look" }, { "{rt}", "Fast" }, { "{lt}", "Slow" },
              { "{view}", "Show / Hide Hero" }, { "{y}", "Show / Hide Help" }, { "{b} / Hold Right Stick", "End" } }

-- What the buttons are called. y is the top one, b the right one, view the small one left of the middle.
local function named(y, b, rt, lt, a, x, lb, rb, ls, view)
    return { view = view, y = y, b = b, rt = rt, lt = lt, Gamepad_FaceButton_Bottom = a, Gamepad_FaceButton_Left = x, Gamepad_LeftShoulder = lb,
             Gamepad_RightShoulder = rb, Gamepad_LeftThumbstick = ls }
end
local XBOX = named("Y", "B", "RT", "LT", "A", "X", "LB", "RB", "LS", "View")
local PLAYSTATION = named("Triangle", "Circle", "R2", "L2", "Cross", "Square", "L1", "R1", "L3", "Share / Create")
local BUTTONS = { E_GAMEPAD_PS4 = PLAYSTATION, E_GAMEPAD_PS5 = PLAYSTATION, E_GAMEPAD_SWITCH = named("X", "A", "ZR", "ZL", "B", "Y", "L", "R", "LS", "-") }

local widgets = {}                  -- { [name] = widget }
local shown                         -- what is on the screen: "pad" or "keyboard", with the start key and the number of the lines of other mods. nil if nothing
local said = ""                     -- the text of other mods that is on the screen
local font                          -- { object, face }, looked for once each time the list opens

local function put(name, description)
    if widgets[name] then widgets[name]:replace(description) else widgets[name] = unreal.widget(description) end
end

local function slot(x, y, layer) return { Anchors = CORNER, Position = { X = LEFT + x, Y = y }, ZOrder = layer } end

local function write(name, x, y, text, color)
    local set = { Text = text, ["Font.Size"] = SIZE, ColorAndOpacity = { SpecifiedColor = color } }
    if font.object then set["Font.FontObject"], set["Font.TypefaceFontName"] = font.object, font.face end
    local place = slot(x, y, 91)
    place.AutoSize = true
    put(name, { class = "/Script/UMG.TextBlock", parent = MAP_UI, set = set, slot = place })
end

local function button_names(player)
    local ok, kind = pcall(unreal.object.call, player, "GetConnectedGamepadType_ForSteam")
    return ok and BUTTONS[tostring(kind)] or XBOX
end

-- Draws the list if it is not there yet, or for the other device if that one was used last. key: the start key, "" for none
function controls.show(player, pad, key)
    local now = (pad and "pad" or "keyboard " .. key) .. " " .. actions.version
    if shown == now then return end
    shown = now                     -- first, so that an error does not come back every frame
    local ok, message = pcall(function()
        if not font then
            local object, face = notice.font()
            font = { object = object, face = face }
        end
        local names = pad and button_names(player) or { ["end"] = (key == "" or input.uses(key)) and "Esc" or input.name(key) .. " / Esc" }
        local lines = { table.unpack(pad and PAD or KEYBOARD) }
        for i, line in ipairs(actions.lines(pad, names)) do table.insert(lines, #lines - 1, line) end      -- above the help and the end
        local height = 2 * MARGIN + 28 + #lines * STEP
        local top = -BOTTOM - height
        local back = slot(0, top, 90)
        back.Size = { X = WIDTH, Y = height }
        put("back", { class = "/Script/UMG.Image", parent = MAP_UI, set = { ColorAndOpacity = BACK }, slot = back })
        write("title", MARGIN, top + MARGIN - 4, "Free Camera", GOLD)
        for i, line in ipairs(lines) do
            local y = top + MARGIN + 24 + (i - 1) * STEP
            write("key" .. i, MARGIN, y, (line[1]:gsub("{(%w+)}", names)), KEY)
            write("action" .. i, MARGIN + ACTION, y, line[2], WHITE)
        end
        for name, widget in pairs(widgets) do               -- lines that are gone
            local i = tonumber(name:match("%d+$"))
            if i and i > #lines then widget:remove(); widgets[name] = nil end
        end
    end)
    if not ok then infinifusion.log("no list of controls: " .. tostring(message)) end
end

-- One line of other mods in the middle at the bottom, "" for none.
local TEXT = "text"
function controls.say(text)
    if said == text then return end
    said = text                     -- first, as above
    local ok, message = pcall(function()
        if text == "" then
            if widgets[TEXT] then widgets[TEXT]:remove(); widgets[TEXT] = nil end
            return
        end
        local object, face = notice.font()
        local set = { Text = text, ["Font.Size"] = 20, ColorAndOpacity = { SpecifiedColor = WHITE },
                      ShadowOffset = { X = 1.5, Y = 1.5 }, ShadowColorAndOpacity = { R = 0, G = 0, B = 0, A = 0.8 } }
        if object then set["Font.FontObject"], set["Font.TypefaceFontName"] = object, face end
        put(TEXT, { class = "/Script/UMG.TextBlock", parent = MAP_UI, set = set,
                    slot = { Anchors = { Minimum = { X = 0.5, Y = 1 }, Maximum = { X = 0.5, Y = 1 } }, Alignment = { X = 0.5, Y = 1 },
                             Position = { X = 0, Y = -48 }, AutoSize = true, ZOrder = 91 } })
    end)
    if not ok then infinifusion.log("no text of other mods: " .. tostring(message)) end
end

-- Takes it off. To be called every frame while it should be gone: what could not be taken off is tried again.
function controls.hide()
    shown, font, said = nil, nil, ""
    for name, widget in pairs(widgets) do
        if pcall(widget.remove, widget) then widgets[name] = nil end
    end
end

return controls
