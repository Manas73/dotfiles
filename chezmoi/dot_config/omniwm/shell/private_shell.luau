return {
    profiles = {
        default = {
            center = {
                "workspaces",
                "submap",
                "system-stats",
                "keep-awake",
            },
            hiddenBar = {
                enabled = false,
            },
            leading = {},
            scheme = "tonalSpot",
            theme = "wallpaper",
            trailing = {},
            widgets = {
                ["battery-details"] = {
                    percent = "inside",
                },
                clock = {
                    icon = true,
                },
                omniwm = {
                    iconColor = "#ffffffff",
                },
                volume = {
                    step = 2.0,
                },
                workspaces = {
                    compact = false,
                    indicator = "pills",
                    occupiedBackground = false,
                },
            },
            workspaceBar = {
                autoHide = false,
                deduplicateAppIcons = false,
                fullWidth = false,
                fullWidthNotchMode = "splitAroundNotch",
                hideInNativeFullscreen = true,
                notchActiveZoneWidth = 190.0,
                notchMode = "moveBelowMenuBar",
                notificationBadges = "off",
                position = "overlappingMenuBar",
                reserveLayoutSpace = true,
                showFloatingWindows = true,
                showItemBackgrounds = true,
                showLabels = true,
                solidBlackBackground = false,
                systemStatsButton = true,
                transparentBackground = true,
                windowLevel = "status",
                xOffset = 0.0,
                yOffset = 0.0,
            },
        },
    },
    weather = {
        city = "abu dhabi",
        refresh = 15.0,
        units = "celsius",
    },
}
