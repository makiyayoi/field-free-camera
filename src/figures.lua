-- Hides the hero and the demon navigator while the free camera is open, and shows them again.
-- Not the actors but each of their parts is hidden, by its own switch: the game hides and shows the actors itself (scenes, a navigator in
-- the way of the camera), so taking this back never shows somebody the game wants hidden, and parts that were hidden before stay hidden.
local call, get = unreal.object.call, unreal.object.get
local figures = {}

local KINDS = { "/Script/Engine.PrimitiveComponent", "/Script/Engine.LightComponentBase" }      -- what can be seen: meshes, effects, lights
local MOST = 40                     -- actors, in case they hang on each other in a circle
local hidden = {}                   -- parts hidden here: { { part =, name =, again = whether the game showed it meanwhile, tries = }, ... }

function figures.any() return #hidden > 0 end

-- The actors and all that hang on them, such as a weapon.
local function with_attached(actors)
    local list = { table.unpack(actors) }
    local i = 1
    while list[i] and #list < MOST do
        for _, other in ipairs(call(list[i], "GetAttachedActors", true) or {}) do
            local known
            for _, one in ipairs(list) do if one == other then known = true end end
            if not known then list[#list + 1] = other end
        end
        i = i + 1
    end
    return list
end

local function each_part(actors, action)
    for _, actor in ipairs(with_attached(actors)) do
        for _, kind in ipairs(KINDS) do
            for _, part in ipairs(call(actor, "K2_GetComponentsByClass", kind) or {}) do action(part) end
        end
    end
end

-- The name of a part within the map, in lower case because the game does not keep the case of a tag.
local function name_of(part)
    local path = tostring(unreal.system.GetPathName(part))
    return (path:match("PersistentLevel%.(.+)$") or path):lower()
end

-- To be called again and again, for parts that came up since. true if there were new ones.
function figures.hide(actors)
    local new = false
    each_part(actors, function(part)
        if get(part, "bHiddenInGame") then return end
        local known
        for _, one in ipairs(hidden) do if one.part == part then known = one end end
        if known then
            if not known.again then infinifusion.log("the game shows this again: " .. known.name) end
            known.again = true
        else
            hidden[#hidden + 1] = { part = part, name = name_of(part), tries = 0 }      -- first, so that an error below is taken back too
            new = true
        end
        call(part, "SetHiddenInGame", true, false)
    end)
    return new
end

-- To be called every frame: parts that the game showed again once are looked after without a pause.
function figures.keep()
    for _, one in ipairs(hidden) do
        if one.again then pcall(function() if not get(one.part, "bHiddenInGame") then call(one.part, "SetHiddenInGame", true, false) end end) end
    end
end

-- One that is gone cannot be shown again and is let go after some tries, without holding up the rest.
function figures.show()
    for i = #hidden, 1, -1 do
        local one = hidden[i]
        one.tries = one.tries + 1
        if pcall(call, one.part, "SetHiddenInGame", false, false) or one.tries > 8 then table.remove(hidden, i) end
    end
    if #hidden > 0 then error(#hidden .. " parts are not back yet") end
end

-- The names of the hidden parts, and hidden parts from such names: for a reload of the mod (F6), which forgets everything.
function figures.names()
    local out = {}
    for i, one in ipairs(hidden) do out[i] = one.name end
    return out
end
function figures.recover(names, actors)
    local wanted = {}
    for _, name in ipairs(names) do wanted[tostring(name):lower()] = true end
    each_part(actors, function(part)
        local name = name_of(part)
        if wanted[name] then hidden[#hidden + 1] = { part = part, name = name, tries = 0 } end
    end)
end

return figures
