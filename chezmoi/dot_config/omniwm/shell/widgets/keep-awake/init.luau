-- Keep-awake toggle: an Amphetamine-style switch on top of OmniWM's own sleep
-- prevention (the IOPM "OmniWM prevents sleep" assertion; idle display sleep
-- is blocked, manual sleep and closing the lid still work).
--
-- Click toggles indefinitely on / off; right-click opens a duration menu.
-- From outside (Karabiner, Leader Key, scripts):
--   omniwmctl shell trigger keep-awake <toggle|on|off|MINUTES>
-- The bar shows a muted cup while off, and an accent chip with the time left
-- (or ∞) while on.
--
-- Commands (found by probing; omniwm.d.luau does not document them):
--   session awake on | off | <minutes>
-- State: ctx.data.awake = { on: boolean, until: epoch seconds? }

local look = require("../lib/look") -- resolves to OmniWM's built-in shell lib

local DURATIONS = {
    { label = "15 minutes", minutes = 15 },
    { label = "30 minutes", minutes = 30 },
    { label = "1 hour", minutes = 60 },
    { label = "2 hours", minutes = 120 },
    { label = "4 hours", minutes = 240 },
    { label = "8 hours", minutes = 480 },
}
local WIDTH = 240

local function state(ctx)
    local awake = ctx.data.awake
    local _ = ctx.data.clock -- re-render every minute so the countdown ticks
    if not awake or not awake.on then
        return { on = false }
    end
    local left = awake["until"] and math.max(0, awake["until"] - os.time()) or nil
    return { on = true, left = left }
end

local function remaining(left: number?): string
    if left == nil then
        return "∞"
    end
    local minutes = math.ceil(left / 60)
    if minutes < 60 then
        return minutes .. "m"
    end
    local hours, rest = math.floor(minutes / 60), minutes % 60
    return if rest == 0 then hours .. "h" else string.format("%dh %02dm", hours, rest)
end

local function help(s): string
    if not s.on then
        return "Keep awake: off · click: on · right-click: durations"
    end
    local span = if s.left then "for " .. remaining(s.left) else "indefinitely"
    return "Keep awake: on " .. span .. " · click: off · right-click: durations"
end

function render(ctx)
    local s = state(ctx)
    local vertical = ctx.data.bar.style.vertical
    local scale = look.scale(ctx)
    local props = {
        onClick = if s.on then "session awake off" else "session awake on",
        onRightClick = ui.popout,
        help = help(s),
        look.barGlyph(ctx, {
            name = if s.on then "cup.and.heat.waves.fill" else "cup.and.saucer",
            color = if s.on then "accent" else "secondaryForeground",
        }),
    }
    if s.on then
        props.fill = "accent/0.18"
        if not vertical then
            props[2] = look.text{ text = remaining(s.left), size = 13 * scale, weight = "semibold",
                color = "accent", reserve = if s.left then "8h 00m" else nil }
        end
    end
    return look.bar(ctx, props)
end

local function option(label: string, command: string, selected: boolean, symbol: string)
    return ui.row{ w = WIDTH - 24, gap = 10, pad = 6, radius = look.radius(7), hover = look.hover,
        onClick = command,
        look.glyph{ name = symbol, size = 14, color = if selected then "accent" else "secondaryForeground" },
        look.text{ text = label, size = 13, grow = 1, weight = if selected then "medium" else nil },
        look.glyph{ name = "checkmark", w = 12, h = 12, color = "accent", opacity = if selected then 1 else 0 } }
end

function popout(ctx)
    local s = state(ctx)
    local status = if not s.on then "Off"
        elseif s.left then "On · " .. remaining(s.left) .. " left"
        else "On · indefinitely"
    local timed = { gap = 2 }
    for _, d in DURATIONS do
        timed[#timed + 1] = option(d.label, "session awake " .. d.minutes, false, "timer")
    end
    return look.panel(ctx, { w = WIDTH,
        ui.row{ w = WIDTH - 28, gap = 8,
            look.text{ text = "Keep Awake", size = 14, weight = "semibold", grow = 1 },
            look.text{ text = status, size = 12, color = if s.on then "accent" else "secondaryForeground" } },
        look.group(timed),
        look.group{ gap = 2,
            option("Indefinitely", "session awake on", s.on and s.left == nil, "infinity"),
            option("Off", "session awake off", not s.on, "moon.zzz") } })
end

function trigger(ctx, event)
    local name = if type(event) == "table" then event.name else tostring(event)
    if name == "toggle" then
        name = if state(ctx).on then "off" else "on"
    end
    if name == "on" or name == "off" then
        omniwm.run("session awake " .. name)
    elseif tonumber(name) and tonumber(name) > 0 then
        omniwm.run("session awake " .. math.floor(tonumber(name)))
    end
end
