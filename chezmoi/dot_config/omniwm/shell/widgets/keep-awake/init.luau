-- Keep-awake toggle: an Amphetamine-style switch on top of OmniWM's own sleep
-- prevention (the IOPM "OmniWM prevents sleep" assertion; idle display sleep
-- is blocked, manual sleep and closing the lid still work).
--
-- Click toggles indefinitely on / off; right-click opens a panel with a power
-- button, duration presets (15m-8h) and "Indefinitely".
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
    { short = "15m", label = "15 minutes", minutes = 15 },
    { short = "30m", label = "30 minutes", minutes = 30 },
    { short = "1h", label = "1 hour", minutes = 60 },
    { short = "2h", label = "2 hours", minutes = 120 },
    { short = "4h", label = "4 hours", minutes = 240 },
    { short = "8h", label = "8 hours", minutes = 480 },
}
-- Panel geometry, as in OmniWM's own popouts: the panel pads 14, a group pads
-- 12, so rows inside a group are CONTENT - 24 wide.
local CONTENT = 264
local INNER = CONTENT - 24
local GAP = 8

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
                color = "accent" }
        end
    end
    return look.bar(ctx, props)
end

local function chip(ctx, d, active: boolean)
    local w = (INNER - 2 * GAP) / 3
    return ui.stack{ w = w, h = 30, radius = look.radius(8), hover = look.hover,
        fill = if active then "accent/0.22" else "foreground/0.06",
        onClick = "session awake " .. d.minutes, help = "Keep awake for " .. d.label,
        look.text{ text = d.short, size = 13, weight = "medium",
            color = if active then "accent" else "foreground" } }
end

-- The chip whose duration is the closest one at or above the time left, so a
-- running timer lights up the preset it most likely came from.
local function activePreset(s): number?
    if not s.on or not s.left then
        return nil
    end
    for i, d in DURATIONS do
        if s.left <= d.minutes * 60 then
            return i
        end
    end
    return nil
end

function popout(ctx)
    local s = state(ctx)
    local status = if not s.on then "Off · display may sleep"
        elseif s.left then remaining(s.left) .. " left"
        else "On · until turned off"

    local header = look.group{ w = CONTENT,
        ui.row{ w = INNER, gap = 10,
            ui.stack{ w = 34, h = 34, radius = look.radius(17),
                fill = if s.on then "accent/0.22" else "foreground/0.08",
                look.glyph{ name = if s.on then "cup.and.heat.waves.fill" else "cup.and.saucer", size = 16,
                    color = if s.on then "accent" else "secondaryForeground" } },
            ui.column{ gap = 1, center = false, grow = 1,
                look.text{ text = "Keep Awake", size = 13, weight = "semibold" },
                look.text{ text = status, size = 11, color = if s.on then "accent" else "secondaryForeground" } },
            look.button("power", if s.on then "session awake off" else "session awake on",
                { primary = true, active = s.on, fill = if s.on then "accent/0.22" else nil, help = if s.on then "Turn off" else "Keep awake indefinitely" }) } }

    local preset = activePreset(s)
    local grid = { w = CONTENT, gap = GAP,
        ui.row{ w = INNER, look.text{ text = "Duration", size = 11, weight = "medium", color = "secondaryForeground" } } }
    for row = 0, 1 do
        local cells = { w = INNER, gap = GAP }
        for col = 1, 3 do
            local i = row * 3 + col
            cells[#cells + 1] = chip(ctx, DURATIONS[i], preset == i)
        end
        grid[#grid + 1] = ui.row(cells)
    end

    local forever = s.on and s.left == nil
    local indefinitely = look.group{ w = CONTENT, hover = look.hover, onClick = "session awake on",
        ui.row{ w = INNER, gap = 10,
            look.glyph{ name = "infinity", w = 18, h = 14, color = if forever then "accent" else "secondaryForeground" },
            look.text{ text = "Indefinitely", size = 13, grow = 1, weight = if forever then "medium" else nil },
            look.glyph{ name = "checkmark", w = 12, h = 12, color = "accent", opacity = if forever then 1 else 0 } } }

    return look.panel(ctx, { w = CONTENT + 28, gap = 8, header, look.group(grid), indefinitely })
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
