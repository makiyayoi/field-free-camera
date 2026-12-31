-- One line of text near the bottom of the field screen, for a few seconds: why the free camera does not start, or why it ended.
-- It must never disturb the free camera itself, so nothing here can raise an error.
local notice = {}
local SECONDS = 5
local PLACE = { Anchors = { Minimum = { X = 0.5, Y = 0.5 }, Maximum = { X = 0.5, Y = 0.5 } }, Alignment = { X = 0.5, Y = 0.5 },
                Position = { X = 0, Y = 330 }, AutoSize = true, ZOrder = 95 }

local JAPANESE = {
    ["not on the field"] = "フィールドではありません", ["still going back"] = "まだ戻している途中です", ["the game shows a scene"] = "ゲームの場面が動いています",
    ["the controls are stopped"] = "いまは操作が止まっています", ["paused"] = "ゲームが止まっています", ["menu"] = "メニューが開いています",
    ["the map is stopped"] = "マップが止まっています", ["an event runs"] = "イベントの途中です", ["the buttons are not back yet"] = "ボタンがまだ戻っていません",
    ["not on the ground"] = "地面に立っているときに使えます", ["no hero"] = "主人公が見つかりません", ["error"] = "エラーが起きました (infinifusion.log に記録)",
    ["off after errors"] = "エラーが続いたため止めています (ゲームを起動し直してください)", ["the hero was moved"] = "主人公が動かされました",
    ["the hero changed"] = "主人公が変わりました", ["left the field"] = "フィールドを離れました", ["the game shows something else"] = "ゲームが別の画面を映しました",
    ["the map runs again"] = "マップが動き出しました", ["other controls"] = "操作する相手が変わりました",
}

-- By the language of the game, not by the font: Korean and Chinese texts have one that would do, too.
local function japanese()
    local ok, code = pcall(unreal.internationalization.GetCurrentLanguage)
    return ok and tostring(code):find("^ja") ~= nil
end

local widget, left

-- A font of the game that has more than Latin letters, borrowed from a Japanese, Korean or Chinese text on the screen. nil if there is none,
-- then the text is English. The names of demons in the texts of other mods need it as well.
-- Looking for it takes about 0.05 seconds, so it is kept.
local kept                          -- { object, face }, or false if there was none
local function find_font()
    for i, text in ipairs(unreal.object.find { class = "/Script/UMG.TextBlock" }) do
        if i > 300 then return end
        local ok, words = pcall(unreal.object.get, text, "Text")
        if ok and type(words) == "table" then words = words.value or words.source end
        if ok and type(words) == "string" and words:find("[\227-\237]") then
            local got, object = pcall(unreal.object.get, text, "Font.FontObject")
            local had, face = pcall(unreal.object.get, text, "Font.TypefaceFontName")
            if got and object then return object, had and face or nil end
        end
    end
end

function notice.font()
    if kept then
        local ok, there = pcall(unreal.system.IsValid, kept.object)
        if not ok or not there then kept = nil end          -- the game let it go
    end
    if kept == nil then
        local ok, object, face = pcall(find_font)
        kept = ok and object and { object = object, face = face } or false
    end
    if kept then return kept.object, kept.face end
end

-- Looks ahead of time. "None" does not count here: the texts may not be on the screen yet.
function notice.prepare()
    kept = kept or nil
    notice.font()
    kept = kept or nil
end

local function remove()
    if not widget then return true end
    if pcall(widget.remove, widget) then widget = nil end
    return widget == nil
end

function notice.show(start, why)
    local ok, message = pcall(function()
        remove()
        if widget then return end
        local object, face = notice.font()
        local set = { ["Font.Size"] = 22, ColorAndOpacity = { SpecifiedColor = { R = 1, G = 0.7, B = 0.1, A = 1 } } }
        if object then set["Font.FontObject"], set["Font.TypefaceFontName"] = object, face end
        if object and japanese() then
            set.Text = (start and "フリーカメラを始められません: " or "フリーカメラを終わりました: ") .. (JAPANESE[why] or why)
        else
            set.Text = (start and "Free camera not started: " or "Free camera ended: ") .. why
        end
        left = SECONDS
        widget = unreal.widget { class = "/Script/UMG.TextBlock", parent = { class = "/Game/Blueprints/UI/Map/WB_MapUI" }, set = set, slot = PLACE }
    end)
    if not ok then infinifusion.log("no text on the screen: " .. tostring(message)) end
end

function notice.tick(seconds)
    if not widget then return end
    left = left - seconds
    if left <= 0 and not remove() then left = 1 end         -- tried again
end

return notice
