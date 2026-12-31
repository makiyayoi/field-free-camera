-- Everything of the game that the free camera changes, and how each part is put back.
-- Each part remembers by itself whether it was changed. restore() tries every part, also when another one fails.
local figures = require "figures"
local call, get = unreal.object.call, unreal.object.get
local world = unreal.gameplay_statics
local log = infinifusion.log
local TAG, CURSOR = "FieldFreeCamera", "FieldFreeCamera"
local SETTINGS, TABLE = "/Script/Engine.Default__InputSettings", "ActionMappings"

local scene = {}
local camera, mark                  -- the camera actor, and the definition that marks it
local buttons                       -- { size = rows before, mark = the definition that empties the table }
local cursor, kept, paused = false, false, false    -- what was changed
local bare = false                  -- whether the HUD of the map was closed without stopping the map
local stopped                       -- whose controls are stopped
local REASON = "MapGimmick"         -- why, for the game. It keeps each reason apart, so taking this one back leaves those of a scene or a battle alone
local hud = {}                      -- the windows on the screen that were made invisible: { window =, before = how solid it was, root = its outermost container, was = visibility of that }
local parts                         -- what is inside the window of the map: hidden one by one, because the list of controls is in there too
local told = false                  -- whether the log already says that somebody could not be hidden
local left                          -- what is still to do or to check after restoring

local function try(what, ...)
    local ok, message = pcall(...)
    if not ok then log(what .. ": " .. tostring(message)) end
    return ok
end

-- Stopping the map already takes most of the HUD away. This makes invisible what is left (the moon, the button help and others).
-- The windows themselves are left to the game, which goes on opening and closing them. Not the ones that black out the screen.
-- Two things for each: how solid it is, and its outermost container is hidden. The first alone is not enough: the parts made with
-- SpriteStudio (SsPlayerWidget: the band behind the place name, the gauge, the info window and others) ignore it (seen in the game).
-- FAINT cannot be seen, and still tells after a reload of the mod (F6) which ones were made invisible here, and how solid they were.
local FAINT, LIMIT = 0.001, 0.002

-- What the outermost container of the window of the map holds (the minimap and others, and what other mods put there).
-- Looked up only once each time, before the list of controls comes. If it cannot be, the window itself: no list then, but no HUD either.
local function parts_of(window)
    local ok, list = pcall(function()
        local root, out = get(get(window, "WidgetTree"), "RootWidget"), {}
        for i = 0, call(root, "GetChildrenCount") - 1 do out[#out + 1] = call(root, "GetChildAt", i) end
        return out
    end)
    if ok and #list > 0 then return list end
    log("the window of the map is hidden as a whole: " .. tostring(list))
    return { window }
end

-- all: the window of the map itself too, in case it was hidden as a whole.
local function windows(all)
    local out = {}
    for _, window in ipairs(unreal.widget.GetAllWidgetsOfClass("/Script/UMG.UserWidget", true) or {}) do
        local name = tostring(window)
        if name:find("WB_MapUI") then
            parts = parts or parts_of(window)
            for _, part in ipairs(parts) do out[#out + 1] = part end
            if all and parts[1] ~= window then out[#out + 1] = window end
        elseif not name:find("Transition") and not name:find("Fade") and not name:find("Loading") then out[#out + 1] = window end
    end
    return out
end

-- The container of a window. A single widget (a text, a picture) has none and is hidden itself.
local function root_of(window)
    local ok, root = pcall(function() return get(get(window, "WidgetTree"), "RootWidget") end)
    return ok and root or window
end
local function visibility(root) return tostring(call(root, "GetVisibility")):match("%a+$") end

-- Also called again and again while it is open: for windows that came up since, and those whose container the game showed again.
function scene.hide_hud()
    for _, window in ipairs(windows()) do
        local known
        for _, one in ipairs(hud) do if one.window == window then known = one end end
        local ok, solid = pcall(call, window, "GetRenderOpacity")
        if ok and solid and (known or solid > LIMIT) then
            if not known then
                known = { window = window, before = solid }         -- first, so that an error below is taken back too
                hud[#hud + 1] = known
            end
            if solid > LIMIT then
                known.before = solid
                pcall(call, window, "SetRenderOpacity", solid * FAINT)
            end
            pcall(function()
                local root = known.root or root_of(window)
                local now = root and visibility(root)
                if now and now ~= "Hidden" and now ~= "Collapsed" then
                    known.root, known.was = root, now
                    call(root, "SetVisibility", "Hidden")
                end
            end)
        end
    end
end

-- One that is gone cannot be put back and is let go after some tries, without holding up the rest.
local function show_hud(list)
    for i = #list, 1, -1 do
        local one = list[i]
        one.tries = (one.tries or 0) + 1
        local ok = pcall(function()
            if one.root and visibility(one.root) == "Hidden" then call(one.root, "SetVisibility", one.was) end      -- not if the game changed it
            if call(one.window, "GetRenderOpacity") <= LIMIT then call(one.window, "SetRenderOpacity", one.before) end
        end)
        if ok or one.tries > 8 then table.remove(list, i) end
    end
    if #list > 0 then error(#list .. " windows are not back yet") end
end

local function map() return smtvv.common.GetMapCommon() end
local function map_ui() return smtvv.common.GetMapUICtrl() end
local function manager() return world.GetPlayerCameraManager(0) end
local function map_paused() return (call(map(), "BPI_CheckMapPause")) end
local function event_runs() return (call(map(), "BPI_IsEventPlay")) end

local function rows()
    local ok, list = pcall(get, SETTINGS, TABLE)
    return ok and type(list) == "table" and #list or nil
end

local function reload_buttons(why)
    log("buttons: " .. why .. ", taking them from the options")
    try("buttons", smtvv.key_config.LoadActionAxisMapping, false)
end

-- What moves the hero. The hero is not a Character of the engine, so there is no CharacterMovement; the part is the game's own.
local function legs(pawn)
    local ok, part = pcall(get, pawn, "PlayerMovement")
    if ok and part then return part end
    return call(pawn, "GetComponentByClass", "/Script/Engine.MovementComponent") or error("nothing moves the hero")
end

function scene.on_field()
    local at = smtvv.map_data.GetMapID()
    return at >= 60 and at <= 64 and not smtvv.external_reference.BPL_IsBattleExcuting()
end

-- nil if the free camera can begin, otherwise the reason. Anything that cannot be asked is a reason too.
function scene.busy(player, pawn)
    if not scene.on_field() then return "not on the field" end
    if left then return "still going back" end
    if call(player, "GetViewTarget") ~= pawn then return "the game shows a scene" end
    if call(player, "IsProjectActionInputIgnored") or call(player, "IsProjectMoveInputIgnored") then return "the controls are stopped" end
    if world.IsGamePaused() then return "paused" end
    if smtvv.camp.IsCampOpen() then return "menu" end
    if map_paused() then return "the map is stopped" end
    if event_runs() then return "an event runs" end
    if (rows() or 0) == 0 then return "the buttons are not back yet" end
    if not call(legs(pawn), "IsMovingOnGround") then return "not on the ground" end
end

-- Only the free camera listens while it is open. Three things together, the first two the same way as yayoi-mcm:
-- the table of the buttons is empty (begin), and walking, looking and the other buttons are off here, for the keyboard and the gamepad.
-- Stopping the map does the second one too, but the game may take that back. The menu of yayoi-mcm and the keys it hands
-- to other mods ask IsProjectActionInputIgnored, so they do not open or react either.
function scene.stop_controls(player)
    if stopped and call(player, "IsProjectActionInputIgnored") and call(player, "IsProjectMoveInputIgnored") and call(player, "IsProjectLookInputIgnored") then return end
    stopped = player                -- first, so that an error below is taken back too
    call(player, "SetProjectIgnoreAllInput", true, REASON)
end

-- The mark also says what is hidden of the hero and the navigator, for a reload of the mod (F6).
local function marking()
    return { object = camera, persistent = true, restore = false, set = { Tags = { TAG, table.unpack(figures.names()) } } }
end

-- Makes the camera, and marks it. The mark takes a moment to arrive. Demon Followers looks for it to keep its demons visible.
function scene.prepare()
    local place = { Translation = call(manager(), "GetCameraLocation"), Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Scale3D = { X = 1, Y = 1, Z = 1 } }
    camera = world.BeginDeferredActorSpawnFromClass("/Script/Engine.CameraActor", place, "AlwaysSpawn", nil)
    if not camera then error("no camera") end
    world.FinishSpawningActor(camera, place)
    mark = unreal.object(marking())
end

-- The hero and the demon navigator, whichever demon that is. Those that follow with Demon Followers stay.
local function people(pawn)
    local ok, navigator = pcall(function() return (call(map(), "BPI_GetNaviDevilPawn")) end)
    return { hero = pawn, navigator = ok and navigator or nil }
end
function scene.has_navigator(pawn) return people(pawn).navigator ~= nil end

-- Hides those in wanted ({ hero = true, navigator = true }) and shows the others. Also called again and again while it is open:
-- for parts that came up since, and what did not work at once.
function scene.hide_people(pawn, wanted)
    if not next(wanted) and not figures.any() then return end
    local ok, why = pcall(function() if figures.hide(people(pawn), wanted) then mark:replace(marking()) end end)
    if not ok and not told then told = true; log("hero and navigator: " .. tostring(why)) end
end
scene.keep_people = figures.keep

function scene.marked()
    local ok, yes = pcall(call, camera, "ActorHasTag", TAG)
    return ok and yes == true
end

-- The way the game itself does it for the free camera of the Demon Haunt. An error leaves the rest undone; restore() then takes back what was done.
-- stop: the enemies and the moon stop too.
function scene.begin(player, pawn, stop)
    local at, look, fov = call(manager(), "GetCameraLocation"), call(manager(), "GetCameraRotation"), call(manager(), "GetFOVAngle")
    local size = rows()
    parts, told = nil, false
    buttons = { size = size }
    scene.stop_controls(player)
    buttons.mark = unreal.object { object = SETTINGS, set = { [TABLE] = {} } }      -- saving, the map and others look here by themselves

    -- "try" is for what the free camera can do without
    try("standing still", function() call(legs(pawn), "StopMovementImmediately") end)
    if stop then
        paused = true
        -- move, camera, hero visible, moon, enemies, stop all, hide all, camera from above
        call(map(), "BPI_MapPause", false, false, true, false, false, false, false, false)
        if not map_paused() then error("the map did not stop") end
    else
        bare = true
        try("map UI", function() call(map_ui(), "BPI_HideMapUI") end)       -- stopping the map does this by itself
    end
    kept = true
    try("meshes", function() call(manager(), "SetForceKeepMeshesVisible", true) end)
    cursor = true
    try("cursor", smtvv.show_mouse_cursor.PushShowMouseCursor, CURSOR, false)

    try("lens", function()
        local lens, own = get(camera, "CameraComponent"), call(pawn, "GetComponentByClass", "/Script/Engine.CameraComponent")
        call(lens, "SetFieldOfView", fov)
        call(lens, "SetConstraintAspectRatio", get(own, "bConstrainAspectRatio") and true or false)
    end)
    scene.place(at, look.Yaw, look.Pitch)
    call(player, "SetViewTargetWithBlend", camera, 0, "VTBlend_Linear", 0, false)
    if call(player, "GetViewTarget") ~= camera then error("the view did not change") end
    try("HUD", scene.hide_hud)
    return at, look
end

function scene.place(at, yaw, pitch)
    call(camera, "K2_SetActorLocationAndRotation", at, { Pitch = pitch, Yaw = yaw, Roll = 0 }, false, true)
end

function scene.trace(pawn)
    return function(a, b, radius)
        local met, hit = unreal.system.SphereTraceSingle(a, b, radius, "TraceTypeQuery2", false, { pawn, camera }, "None", true, {}, {}, 0)
        return met and hit or nil
    end
end

-- nil while all is as it was made, otherwise the reason to end.
function scene.lost(player, pawn)
    if call(player, "K2_GetPawn") ~= pawn then return "the hero changed" end
    if not scene.on_field() then return "left the field" end
    if call(player, "GetViewTarget") ~= camera then return "the game shows something else" end
    if smtvv.camp.IsCampOpen() then return "menu" end
    if world.IsGamePaused() then return "paused" end
    if paused then
        if not map_paused() then return "the map runs again" end
    elseif map_paused() then return "the map is stopped"            -- a scene or something else begins
    elseif event_runs() then return "an event runs" end
end

local function start_map()
    try("map", function() call(map(), "BPI_MapStart", false, false, false, false) end)      -- the enemies, the moon and the controls
end

-- Does one part of going back. If it fails, check() tries it again.
local function undo(what, action)
    if not try(what, action) then left.undo[#left.undo + 1] = { what, action, tries = 0 } end
end

-- The game draws the button help at the bottom of the screen while the map starts, with the table of the buttons as it is then.
-- If that is still empty, every button is wrong there until the game draws it again. So the table goes back first, while the
-- free camera is still open, and buttons_back() tells when it is there (a few frames later).
function scene.give_buttons()
    if buttons and buttons.mark and try("buttons", buttons.mark.remove, buttons.mark) then buttons.mark = nil end
end
function scene.buttons_back() return not buttons or (rows() or 0) >= (buttons.size or 1) end

-- Puts everything back. gone: the map this belonged to is no longer there (loading), so only what is not part of it.
function scene.restore(player, pawn, gone)
    local mine, tag, empty, size = camera, mark, buttons and buttons.mark, buttons and (buttons.size or 1)
    local had = { kept = kept, paused = paused, cursor = cursor, bare = bare }
    local windows_before, whose = hud, stopped
    camera, mark, buttons, cursor, kept, paused, hud, stopped, bare = nil, nil, nil, false, false, false, {}, nil, false
    left = { player = player, pawn = pawn, undo = {}, time = 0, tries = 0, age = 0, wait = 0, size = size }
    left.help = not gone and size ~= nil and (rows() or 0) < size       -- ended at once (a menu, an error and so on): the button help may be drawn with the empty table
    if not gone then
        local shown = true
        if mine then
            undo("view", function()
                local view = call(player, "GetViewTarget")
                shown = view == nil or view == mine or view == pawn         -- otherwise the game shows a scene of its own
                if shown then call(player, "SetViewTargetWithBlend", pawn, 0, "VTBlend_Linear", 0, false) end
            end)
        end
        if had.kept then undo("meshes", function() call(manager(), "SetForceKeepMeshesVisible", false) end) end
        local asked, stopped = pcall(map_paused)
        if had.paused and (stopped or not asked) then
            left.map = true
            -- when the game shows a scene, that one starts the map again. check() looks after it
            if shown and scene.quiet() then start_map() end
        end
        if had.bare then
            undo("map UI", function()           -- after a battle or a scene the game shows it by itself
                if shown and scene.quiet() and not map_paused() then call(map_ui(), "BPI_ShowMapUI", false) end
            end)
        end
        if mine then undo("camera", function() call(mine, "K2_DestroyActor") end) end
    end
    if whose then
        undo("controls", function()
            local now = world.GetPlayerController(0) or error("nobody to give them back to yet")        -- after loading it may be another one
            call(now, "SetProjectIgnoreAllInput", false, REASON)
        end)
    end
    if #windows_before > 0 then undo("HUD", function() show_hud(windows_before) end) end
    if figures.any() then undo("hero and navigator", figures.show) end
    if tag then undo("mark", function() tag:remove() end) end
    if had.cursor then undo("cursor", function() smtvv.show_mouse_cursor.PopShowMouseCursor(CURSOR) end) end
    if empty then undo("buttons", function() empty:remove() end) end
end

-- true if no battle and no event runs. If it cannot be asked, true: better to start the map once too often than never.
function scene.quiet()
    local ok, yes = pcall(function() return scene.on_field() and not event_runs() end)
    return not ok or yes
end

-- After restoring, looks whether all of it really came back, and does it again if not. true while something is open.
function scene.check(seconds)
    if not left then return false end
    if #left.undo > 0 then
        left.wait = left.wait + seconds
        if left.wait >= 0.5 then
            left.wait = 0
            local again = left.undo
            left.undo = {}
            for _, one in ipairs(again) do
                one.tries = one.tries + 1
                if not pcall(one[2]) then
                    if one.tries < 60 then left.undo[#left.undo + 1] = one else log(one[1] .. ": given up") end
                end
            end
        end
    end
    if left.size then
        left.age = left.age + seconds
        if (rows() or 0) >= left.size then left.size = nil
        elseif left.age >= 1 then
            left.age = 0
            reload_buttons("they did not come back")
            if (rows() or 0) > 0 then left.size = nil end
        end
    end
    if left.help and not left.size then
        left.help = nil
        -- the game's own: draws it only if the options say so. If the map is still stopped, starting it draws it
        undo("button help", function() if scene.quiet() and not map_paused() then call(map(), "CheckShowButtonHelp") end end)
    end
    if left.map then
        local player = world.GetPlayerController(0)
        if not player or call(player, "K2_GetPawn") ~= left.pawn then scene.forget()       -- another map, nothing of the old one is left
        elseif not map_paused() then left.map = nil
        elseif scene.quiet() and call(player, "GetViewTarget") == left.pawn and not smtvv.camp.IsCampOpen() then
            left.time = left.time + seconds
            if left.time >= 2 then
                left.time, left.tries = 0, left.tries + 1
                if left.tries <= 30 then log("the map is still stopped, starting it again"); start_map()
                else log("the map stays stopped"); left.map = nil end
            end
        else left.time = 0 end
    end
    if not left.size and not left.map and #left.undo == 0 then left = nil end
    return left ~= nil
end

function scene.forget() if left then left.map = nil end end

-- When the mod was read again (F6) with the free camera open: its camera is still there, but this script knows nothing of it.
function scene.recover(player, pawn)
    local old = world.GetAllActorsWithTag(TAG) or {}
    if #old == 0 then return false end
    log("left open before, going back")
    try("view", call, player, "SetViewTargetWithBlend", pawn, 0, "VTBlend_Linear", 0, false)
    camera, cursor, kept, paused, stopped = old[1], true, true, true, player
    local asked, still = pcall(map_paused)
    bare = asked and not still
    try("HUD", function()
        parts = nil
        for _, window in ipairs(windows(true)) do
            local solid = call(window, "GetRenderOpacity")
            if solid > 0 and solid <= LIMIT then hud[#hud + 1] = { window = window, before = solid / FAINT, root = root_of(window), was = "SelfHitTestInvisible" } end
        end
    end)
    try("hero and navigator", function() figures.recover(get(old[1], "Tags") or {}, people(pawn)) end)
    scene.restore(player, pawn, false)
    for i = 2, #old do try("camera", call, old[i], "K2_DestroyActor") end
    if rows() == 0 then reload_buttons("the table was empty") end
    return true
end

return scene
