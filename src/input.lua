-- Reads the keys, the mouse and the sticks. The same controls as the free camera of the Demon Haunt.
-- The game does not react meanwhile: its own controls are stopped, but the state of the keys can still be asked.
local call = unreal.object.call
local input = {}

local function down(player, ...)
    for _, key in ipairs { ... } do if call(player, "IsInputKeyDown", key) then return true end end
    return false
end
local function axis(player, plus, minus) return (plus and 1 or 0) - (minus and 1 or 0) end
local function stick(player, name) return tonumber((call(player, "GetInputAnalogKeyState", name))) or 0 end
local function limit(v) return math.max(-1, math.min(1, v)) end

-- The keys that do something else while the free camera is open. As the start key, one of them only starts it; Esc ends it then.
-- Others that are used here (the arrows, Shift, Esc) cannot be chosen in yayoi-mcm.
local OWN = { W = true, A = true, S = true, D = true, E = true, Q = true, I = true, J = true, K = true, L = true, Tab = true, SpaceBar = true }
local claimed, keyboard, pads = {}, {}, {}       -- the buttons of other mods (actions.lua): { [key] = true }, and as lists
function input.uses(key) return OWN[key] == true or claimed[key] == true end

-- What other mods may have: letters that are not used here, the numbers, and five buttons of the gamepad.
local FREE_PAD = { Gamepad_FaceButton_Bottom = true, Gamepad_FaceButton_Left = true, Gamepad_LeftShoulder = true, Gamepad_RightShoulder = true,
                   Gamepad_LeftThumbstick = true }
local NUMBERS = { Zero = true, One = true, Two = true, Three = true, Four = true, Five = true, Six = true, Seven = true, Eight = true, Nine = true }
function input.free(key, pad)
    if type(key) ~= "string" then return false end
    if pad then return FREE_PAD[key] == true end
    return not OWN[key] and (key:find("^%u$") ~= nil or NUMBERS[key] == true)
end
function input.claim(list)
    claimed, keyboard, pads = {}, {}, {}
    for _, one in ipairs(list) do
        if one.key then claimed[one.key] = true; keyboard[#keyboard + 1] = one.key end
        if one.pad then pads[#pads + 1] = one.pad end
    end
end
function input.pressed(player, one)
    return one.key and call(player, "WasInputKeyJustPressed", one.key) or one.pad and call(player, "WasInputKeyJustPressed", one.pad) or false
end

-- What a key is called on the screen, as in yayoi-mcm.
local NAMES = { Add = "Num +", Subtract = "Num -", Multiply = "Num *", Divide = "Num /", Decimal = "Num .", Semicolon = ";", Equals = "=",
                Comma = ",", Hyphen = "-", Period = ".", Slash = "/", Tilde = "`", LeftBracket = "[", RightBracket = "]", Backslash = "\\",
                Apostrophe = "'", SpaceBar = "Space", PageUp = "Page Up", PageDown = "Page Down" }
for i, name in ipairs { "Zero", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine" } do
    NAMES[name], NAMES["NumPad" .. name] = tostring(i - 1), "Num " .. i - 1
end
function input.name(key) return NAMES[key] or key end

-- Whether the list of controls is switched on or off.
function input.helped(player)
    return call(player, "WasInputKeyJustPressed", "Tab") or call(player, "WasInputKeyJustPressed", "Gamepad_FaceButton_Top")
end

-- Whether the hero and the navigator are hidden or shown.
function input.hid(player)
    return call(player, "WasInputKeyJustPressed", "SpaceBar") or call(player, "WasInputKeyJustPressed", "Gamepad_Special_Left")
end

-- key: from the settings, "" for none
function input.toggled(player, key) return key ~= "" and call(player, "WasInputKeyJustPressed", key) end

-- The gamepad. Holding the right stick down starts and ends: a short press still resets the view, as the game does on the field.
local HOLD = "Gamepad_RightThumbstick"
local BACK = { "Gamepad_FaceButton_Right", "Escape" }     -- end it. The first: B on Xbox, circle on PlayStation, as in yayoi-mcm
local SECONDS = 0.5
local long                          -- how long HOLD has been down. nil if it is up, or already counted
local back                          -- which of BACK went down while the free camera was open

-- true once per press, when it has been held long enough. A new one counts only after letting go. To be called every frame.
function input.held(player, seconds, open)
    if call(player, "WasInputKeyJustPressed", HOLD) then long = 0
    elseif long and call(player, "IsInputKeyDown", HOLD) then long = long + seconds
    else long = nil end
    if long and not open and call(player, "IsProjectActionInputIgnored") then long = nil end        -- pressed in a menu, a talk and so on
    if not long or long < SECONDS then return false end
    long = nil
    return true
end

-- true when one of BACK is let go, not when it goes down: otherwise the game would get its buttons back with it still down, and act on it (jump or talk, or open the menu).
function input.backed(player)
    for _, key in ipairs(BACK) do if call(player, "WasInputKeyJustPressed", key) then back = key end end
    if not back or call(player, "IsInputKeyDown", back) then return false end
    back = nil
    return true
end
function input.forget_back() back = nil end

-- "pad" or "keyboard" if one of them is used in this frame, otherwise nil. Small movements of a stick or the mouse do not count.
local PAD = { "Gamepad_DPad_Up", "Gamepad_DPad_Down", "Gamepad_DPad_Left", "Gamepad_DPad_Right", "Gamepad_RightTrigger", "Gamepad_LeftTrigger",
              "Gamepad_RightThumbstick", "Gamepad_FaceButton_Top", "Gamepad_Special_Left" }
local STICKS = { "Gamepad_LeftX", "Gamepad_LeftY", "Gamepad_RightX", "Gamepad_RightY" }
local KEYBOARD = { "W", "A", "S", "D", "E", "Q", "I", "J", "K", "L", "Up", "Down", "Left", "Right", "LeftShift", "RightMouseButton", "Tab", "SpaceBar" }
function input.device(player)
    if down(player, table.unpack(PAD)) or down(player, table.unpack(pads)) then return "pad" end
    for _, name in ipairs(STICKS) do if math.abs(stick(player, name)) > 0.3 then return "pad" end end
    if down(player, table.unpack(KEYBOARD)) or down(player, table.unpack(keyboard)) then return "keyboard" end
    local x, y = call(player, "GetInputMouseDelta")
    if math.abs(tonumber(x) or 0) + math.abs(tonumber(y) or 0) > 0.5 then return "keyboard" end
end

-- ahead, right, up: -1 to 1. yaw, pitch: degrees for this frame.
function input.read(player, seconds)
    local out = {}
    out.ahead = limit(axis(player, down(player, "W", "Up"), down(player, "S", "Down")) + stick(player, "Gamepad_LeftY"))
    out.right = limit(axis(player, down(player, "D", "Right", "Gamepad_DPad_Right"), down(player, "A", "Left", "Gamepad_DPad_Left")) + stick(player, "Gamepad_LeftX"))
    out.up = axis(player, down(player, "E", "Gamepad_DPad_Up"), down(player, "Q", "Gamepad_DPad_Down"))
    out.fast = down(player, "RightMouseButton", "Gamepad_RightTrigger")
    out.slow = down(player, "LeftShift", "Gamepad_LeftTrigger")
    local turn = 110 * seconds
    local x, y = call(player, "GetInputMouseDelta")
    x, y = tonumber(x) or 0, tonumber(y) or 0
    out.yaw = (axis(player, down(player, "L"), down(player, "J")) + stick(player, "Gamepad_RightX")) * turn + x * 2
    -- the height of the right stick counts down in this game, that of the left one up
    out.pitch = (axis(player, down(player, "I"), down(player, "K")) - stick(player, "Gamepad_RightY")) * turn + y * 2
    return out
end

return input
