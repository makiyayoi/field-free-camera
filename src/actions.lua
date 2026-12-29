-- Buttons that other mods add to the free camera. This file only knows keys, lines of the list of controls, and one line of text;
-- what the buttons do is up to the other mod. The messages go through yayoi-mcm, so neither mod needs the other one.
-- How to use it from another mod: docs/ACTIONS.md. Nothing here may disturb the free camera, so nothing raises an error.
local input = require "input"
local actions = {}

local CHANNEL = "makiyayoi.field-free-camera"
local MOST = 6                      -- lines of all mods together, so that the list stays on the screen
local menu = require("mcm").menu

local open = false
local lines = {}                    -- { from, text, keys = { { action, key, pad } } }, in the order they came
local texts = {}                    -- { { from, text } }
actions.version = 0                 -- another number whenever the lines changed

local function send(message)
    local ok, why = pcall(menu.send, CHANNEL, message)
    if not ok then infinifusion.log("no message to other mods: " .. tostring(why)) end
end

local function forget()
    lines, texts = {}, {}
    actions.version = actions.version + 1
    input.claim {}
end

local function short(text, most) return type(text) == "string" and text ~= "" and utf8.len(text) and utf8.len(text) <= most end

-- Takes the lines of one mod in place of those it had. A key that is taken already is left out, and a line without keys too.
local function take(from, wanted)
    local kept, used = {}, {}
    for _, line in ipairs(lines) do
        if line.from ~= from then
            kept[#kept + 1] = line
            for _, one in ipairs(line.keys) do used[one.key or ""], used[one.pad or ""] = true, true end
        end
    end
    for _, line in ipairs(type(wanted) == "table" and wanted or {}) do
        local keys = {}
        for _, one in ipairs(type(line) == "table" and type(line.keys) == "table" and line.keys or {}) do
            if type(one) == "table" and short(one.action, 40) then
                local key = input.free(one.key, false) and not used[one.key] and one.key or nil
                local pad = input.free(one.pad, true) and not used[one.pad] and one.pad or nil
                if one.key and not key or one.pad and not pad then
                    infinifusion.log(("%s: %s cannot have %s / %s"):format(from, one.action, tostring(one.key), tostring(one.pad)))
                end
                if key then used[key] = true end
                if pad then used[pad] = true end
                if key or pad then keys[#keys + 1] = { action = one.action, key = key, pad = pad } end
            end
        end
        if #keys > 0 and short(line.text, 20) and #kept < MOST then kept[#kept + 1] = { from = from, text = line.text, keys = keys } end
    end
    lines = kept
    actions.version = actions.version + 1
    local claimed = {}
    for _, line in ipairs(lines) do for _, one in ipairs(line.keys) do claimed[#claimed + 1] = one end end
    input.claim(claimed)
end

local function say(from, text)
    if text == "" then text = nil end
    if text and not short(text, 120) then return end
    for i, one in ipairs(texts) do
        if one.from == from then
            if text then one.text = text else table.remove(texts, i) end
            return
        end
    end
    if text then texts[#texts + 1] = { from = from, text = text } end
end

menu.message.on("post", function(call)
    local channel, message = table.unpack(call.arguments, 1, 2)
    if channel ~= CHANNEL or not open or type(message) ~= "table" or not short(message.from, 100) then return end
    local ok, why = pcall(function()
        if message.event == "actions" then take(message.from, message.lines)
        elseif message.event == "text" then say(message.from, message.text) end
    end)
    if not ok then infinifusion.log("message not understood: " .. tostring(why)) end
end)

function actions.open() forget(); open = true; send { event = "opened" } end
function actions.close()
    if not open then return end
    open = false
    forget()
    send { event = "closed" }
end

-- Tells the mods which of their buttons went down. To be called every frame while the free camera is open.
function actions.read(player)
    for _, line in ipairs(lines) do
        for _, one in ipairs(line.keys) do
            if input.pressed(player, one) then send { event = "pressed", to = line.from, action = one.action } end
        end
    end
end

-- The lines for the list of controls: { { keys, text } }. names: what the buttons are called
function actions.lines(pad, names)
    local out = {}
    for _, line in ipairs(lines) do
        local keys = {}
        for _, one in ipairs(line.keys) do
            local name = pad and one.pad and names[one.pad] or not pad and one.key and input.name(one.key)
            if name then keys[#keys + 1] = name end
        end
        if #keys > 0 then out[#out + 1] = { table.concat(keys, " / "), line.text } end
    end
    return out
end

function actions.text()
    if #texts == 0 then return "" end
    local out = {}
    for i, one in ipairs(texts) do out[i] = one.text end
    return table.concat(out, "\n")
end

return actions
