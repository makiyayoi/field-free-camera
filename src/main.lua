-- Field Free Camera {VERSION}
-- F7 (or the key in the settings), or the right stick held down, on the field: the camera leaves the hero and flies freely.
-- The same again, or Esc or B: back. Tab or Y: the next of the steps in STEPS, which hide the list of controls, the hero and the navigator.
local actions = require "actions"
local controls = require "controls"
local flight = require "flight"
local input = require "input"
local notice = require "notice"
local scene = require "scene"
local settings = require "settings"
local call = unreal.object.call
local log = infinifusion.log

local NORMAL, FAST, SLOW = 700, 2500, 100       -- cm per second at 100%, as in the Demon Haunt
local LOWEST, HIGHEST = -60, 70                 -- degrees, as in the Demon Haunt

-- Ends that need no words, because the game itself shows what happens. A battle first stops the map, and cannot be told from a scene yet.
local PLAIN = { key = true, ["the map is stopped"] = true, ["left the field"] = true, ["an event runs"] = true, ["the game shows something else"] = true }

-- What Tab or Y goes through, and then from the start again. The last two only make a difference with a navigator, and are left out without one.
local STEPS = { { help = true, hide = {} }, { hide = {} }, { hide = { hero = true, navigator = true } }, { hide = { hero = true } }, { hide = { navigator = true } } }
local WITHOUT_NAVIGATOR = 3

local open                          -- { opening = seconds since F7, until the camera is there }, then { player, pawn, home = where the hero stands, at, yaw, pitch, speed, trace, closing = seconds since the key to end it, step = which of STEPS, pad = whether a gamepad was used last }
local errors, rest = 0, 0           -- unexpected failures, and seconds until the next try after one
local started, ready = false, false
local asked                         -- chosen in the radial menu: { pad = with a gamepad }, or nil
local typed = 0                     -- seconds in which on_press still means the key itself, which is read here

local function close(why, gone)
    local was = open
    open = nil
    log("closed: " .. why)
    actions.close()
    controls.hide()
    scene.restore(was.player, was.pawn, gone)
    if not PLAIN[why] and not gone then notice.show(false, why) end
end

local function refuse(why)
    log("not opened: " .. why)
    if why ~= "the controls are stopped" then notice.show(true, why) end        -- a menu or a talk is open, a text there would be in the way
end

local function begin(player, pad)
    local pawn = call(player, "K2_GetPawn")
    if not pawn then refuse("no hero"); return end
    local why = scene.busy(player, pawn)
    if why then refuse(why); return end
    open = { player = player, pawn = pawn, speed = { X = 0, Y = 0, Z = 0 }, opening = 0, sweep = 0, step = 1, pad = pad }     -- first, so that an error below is taken back too
    scene.prepare()
end

-- The camera is marked about 0.1 seconds after it was made. Without the mark it begins anyway, a bit later.
local function finish_opening(player, seconds)
    open.opening = open.opening + seconds
    if not scene.marked() and open.opening < 0.5 then return end
    local pawn = open.pawn
    local why = call(player, "K2_GetPawn") ~= pawn and "the hero changed" or scene.busy(player, pawn)
    if why then close(why); return end
    open.opening = nil
    input.forget_back()
    local at, look = scene.begin(player, pawn, settings.stop)
    open.at, open.yaw, open.pitch = at, look.Yaw, (look.Pitch + 180) % 360 - 180
    open.home, open.trace = call(pawn, "K2_GetActorLocation"), scene.trace(pawn)
    actions.open()
    pcall(controls.show, player, open.pad, settings.key)
    log(("opened at %.0f %.0f %.0f"):format(at.X, at.Y, at.Z))
end

local function fly(player, seconds)
    local why = scene.lost(player, open.pawn)
    if not why and flight.distance(call(open.pawn, "K2_GetActorLocation"), open.home) > 300 then why = "the hero was moved" end
    if why then close(why); return end
    scene.stop_controls(player)             -- again if the game gave them back
    open.sweep = open.sweep + seconds
    if input.stepped(player) then
        open.step = open.step % #STEPS + 1
        if open.step > WITHOUT_NAVIGATOR and not scene.has_navigator(open.pawn) then open.step = 1 end
        scene.hide_people(open.pawn, STEPS[open.step].hide)
    end
    if open.sweep >= 0.25 then              -- windows and parts that came up since
        open.sweep = 0
        pcall(scene.hide_hud)
        scene.hide_people(open.pawn, STEPS[open.step].hide)
    end
    scene.keep_people()
    local used = input.device(player)
    if used then open.pad = used == "pad" end
    if STEPS[open.step].help then controls.show(player, open.pad, settings.key); controls.say(actions.text()) else controls.hide() end
    actions.read(player)
    local want = input.read(player, seconds)
    open.yaw = (open.yaw + want.yaw + 180) % 360 - 180
    open.pitch = math.max(LOWEST, math.min(HIGHEST, open.pitch + want.pitch))
    local ahead, right = flight.axes(open.yaw, open.pitch)
    local way = { X = ahead.X * want.ahead + right.X * want.right, Y = ahead.Y * want.ahead + right.Y * want.right, Z = ahead.Z * want.ahead + want.up }
    local long = math.max(1, flight.size(way))
    local pace = (want.fast and FAST or want.slow and SLOW or NORMAL) * settings.speed / 100 / long
    local soft = 1 - math.exp(-12 * seconds)                -- starts and stops softly
    for axis, now in pairs(open.speed) do open.speed[axis] = now + (way[axis] * pace - now) * soft end
    open.at = flight.move(open.at, flight.plus({ X = 0, Y = 0, Z = 0 }, open.speed, seconds), open.home, settings.distance * 100, open.trace)
    scene.place(open.at, open.yaw, open.pitch)
end

-- Ended with a key: stands still until the buttons are back, and only then goes back to the hero (see scene.give_buttons).
local function finish_closing(player, seconds)
    local why = scene.lost(player, open.pawn)
    if why then close(why); return end
    open.closing = open.closing + seconds
    if scene.buttons_back() or open.closing >= 0.5 then close("key"); return end
    scene.stop_controls(player)
    scene.keep_people()
end

local function step(player, seconds)
    if not started then
        local pawn = call(player, "K2_GetPawn")
        if not pawn then return end
        started = true
        scene.recover(player, pawn)
    end
    local key, round = input.toggled(player, settings.key), asked
    asked, typed = nil, key and 0.3 or math.max(0, typed - seconds)
    if not ready then ready = true; notice.prepare() end        -- right after loading, and not when the free camera starts
    local held = input.held(player, seconds, open)
    if open then
        if player ~= open.player then close("other controls"); return end
        if open.opening then finish_opening(player, seconds)
        elseif open.closing then finish_closing(player, seconds)
        elseif not input.uses(settings.key) and key or held or input.backed(player) then open.closing = 0; scene.give_buttons()
        else fly(player, seconds) end
        return
    end
    if rest > 0 then rest = rest - seconds; return end
    controls.hide()                 -- nothing to do unless some of it could not be taken off
    if scene.check(seconds) then return end
    if key or held or round then
        if errors < 3 then begin(player, held or round ~= nil and round.pad) else refuse("off after errors") end
    end
end

function settings.on_press(pad) if typed <= 0 and not open then asked = { pad = pad } end end

infinifusion.tick.on(function(frame)
    notice.tick(frame.seconds)
    local ok, why = pcall(function()
        local player = unreal.gameplay_statics.GetPlayerController(0)
        if not player then
            if open then close("no player", true) end
            return
        end
        step(player, math.min(frame.seconds, 0.1))
    end)
    if ok then return end
    errors, rest = errors + 1, 1    -- after three, stays off until the game or the mod is started again
    if errors <= 10 then log(("error %d: %s"):format(errors, tostring(why))) end
    if open then
        local back, message = pcall(close, "error")
        if not back then log("going back: " .. tostring(message)) end
    elseif errors <= 3 then refuse("error")
    end
end)

infinifusion.save.loaded.on(function()
    if open then close("a save was loaded", true) end
    ready = false
    scene.forget()
end)
