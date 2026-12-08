-- Submap indicator: mirrors Hyprland submaps driven by Karabiner.
-- Karabiner runs `omniwmctl shell set submap <name>` on entry and
-- `omniwmctl shell unset submap` on exit; this widget renders a chip while
-- ctx.data.vars.submap is set and nothing otherwise.
-- Styling follows OmniWM's built-in lib/keyboard-mode.luau chip.

local SUBMAPS = {
    ide = { label = "IDE", help = "IDE submap: 1 Zed · 2 PyCharm · Esc cancels" },
}

function render(ctx: Context)
    local name = ctx.data.vars and ctx.data.vars.submap
    if name == nil or name == "" then
        return ui.box{ w = 0, h = 0 }
    end

    local info = SUBMAPS[name] or { label = string.upper(name), help = "Submap: " .. name }
    local style = ctx.data.bar.style
    local size = style.height - 4
    local pad = math.floor(size * 0.25)
    local glyph = math.floor(size * 0.55)

    return ui.row{ h = size, pad = pad, gap = 4, center = true, radius = size / 2,
        fill = "accent/0.18", help = info.help,
        ui.symbol{ name = "keyboard", size = glyph, color = "accent" },
        if style.vertical then nil
            else ui.text{ text = info.label, size = math.floor(size * 0.5), weight = "semibold", color = "accent" } }
end
