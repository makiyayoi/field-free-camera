-- Where the camera may go: slides along walls and stays within a distance of the hero. Knows nothing about the game but the trace.
local flight = {}
flight.RADIUS = 25                  -- distance kept from walls (cm). The camera of the hero keeps 30, so it starts free

local function plus(a, b, k) k = k or 1; return { X = a.X + b.X * k, Y = a.Y + b.Y * k, Z = a.Z + b.Z * k } end
local function dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
local function size(v) return math.sqrt(dot(v, v)) end
flight.plus, flight.size = plus, size

function flight.distance(a, b) return size(plus(a, b, -1)) end

-- The nearest point that is not further than limit from center.
function flight.within(at, center, limit)
    local away = plus(at, center, -1)
    local far = size(away)
    return far > limit and plus(center, away, limit / far) or at
end

-- Forward, right (level) for a direction in degrees.
function flight.axes(yaw, pitch)
    local y, p = math.rad(yaw), math.rad(pitch)
    return { X = math.cos(p) * math.cos(y), Y = math.cos(p) * math.sin(y), Z = math.sin(p) }, { X = -math.sin(y), Y = math.cos(y), Z = 0 }
end

-- One step from at by step. trace(a, b, radius) gives nil or the hit { Location, Normal, bStartPenetrating, PenetrationDepth }.
function flight.move(at, step, center, limit, trace)
    for _ = 1, 3 do
        local goal = flight.within(plus(at, step), center, limit)
        step = plus(goal, at, -1)
        if size(step) < 0.01 then return at end
        local hit = trace(at, goal, flight.RADIUS)
        if not hit then return goal end
        local normal = hit.Normal
        if not normal or size(normal) < 0.5 then return at end
        if hit.bStartPenetrating then       -- already touching: out of the wall little by little, never through it
            local out = plus(at, normal, math.min(10, (hit.PenetrationDepth or 0) + 1))
            if trace(at, out, 1) then return at end
            at = out
        else
            local before = at
            at = plus(hit.Location, normal, 0.5)
            step = plus(step, plus(at, before, -1), -1)
        end
        local into = dot(step, normal)
        if into < 0 then step = plus(step, normal, -into) end       -- the rest of the way goes along the wall
    end
    return at
end

return flight
