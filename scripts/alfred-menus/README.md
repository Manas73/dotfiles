# Alfred menus

macOS counterparts of the Hyprland quickshell picker menus
([`chezmoi/dot_config/quickshell/picker/menus`](../../chezmoi/dot_config/quickshell/picker/menus)),
built as Alfred workflows. This directory holds the generator; the generated
workflows live in the chezmoi source under
`chezmoi/Library/Application Support/Alfred/Alfred.alfredpreferences/workflows/`.

## Menus

| Workflow | Keyword | Bundle ID | Settings script | Backend |
|---|---|---|---|---|
| Menus: Audio | `audio` | `dotfiles.menus.audio` | `audio_menu.sh` | `SwitchAudioSource`, AppleScript volume |
| Menus: Microphone | `mic` | `dotfiles.menus.microphone` | `microphone_menu.sh` | `SwitchAudioSource`, AppleScript input volume |
| Menus: Bluetooth | `bt` | `dotfiles.menus.bluetooth` | `bluetooth_menu.sh` | `system_profiler` (list), `blueutil` (actions) |
| Menus: Wi-Fi | `wifi` | `dotfiles.menus.wifi` | `wifi_menu.sh` | `networksetup`, `ipconfig` |
| Menus: VPN | `vpn` | `dotfiles.menus.vpn` | `vpn_menu.sh` | Shimo (AppleScript) |
| Menus: Power | `power` | `dotfiles.menus.power` | `powermenu.sh` | System Events / loginwindow (AppleScript) |

Each menu opens through its external trigger `show`. The darwin
`~/.config/.settings/*_menu.sh` scripts (from
`chezmoi/.chezmoitemplates/settings/base/darwin/`) run it like this:

```sh
osascript -e 'tell application id "com.runningwithcrayons.Alfred" to run trigger "show" in workflow "dotfiles.menus.audio"'
```

Leader Key (`Cmd+Opt+Space`, i.e. Hyper + Option + Space) binds A/M/B/W/V
to those scripts, matching Hyprland's `menus` submap. The clipboard entry (C)
goes to ClipBook instead. Power is bound to Hyper+Delete in Karabiner,
matching Hyprland's `mainMod + Delete`.

### Confirm stage (Power)

The Power menu follows quickshell's `PowerMenu.qml`, plus a Sleep entry
(`pmset sleepnow`). Lock and Sleep run immediately.
Logout, Reboot and Shutdown first ask "Are you sure?". The action script
re-opens the workflow through a second external trigger, `confirm`, passing
the pending action as the argument. That trigger feeds a second script filter
(`confirm.js`, with Alfred's own filtering off), which lists Yes and No. No
re-opens the main list. To give another menu a confirm stage, add a
`"confirm"` entry for it in `EXTRAS` in `generate.py`.

Restart and shut down go through System Events, so apps with unsaved work
can cancel them. Logout uses the `aevtrlgo` ("really log out") event, which
skips the system's own confirmation dialog, because the menu has already
asked.

## Layout

```
scripts/alfred-menus/
├── generate.py           # workflow definitions: scripts, icons, info.plist
└── render_symbols.swift  # SF Symbol -> 128px PNG renderer

chezmoi/Library/Application Support/Alfred/Alfred.alfredpreferences/workflows/
└── user.workflow.<uuid>/          # one per menu, generated
    ├── info.plist                 # external trigger -> script filter -> run script
    ├── filter.js                  # Script Filter (JXA): builds the item list
    ├── confirm.js                 # optional confirm-stage Script Filter (Power)
    ├── executable_action.sh       # Run Script: performs the chosen item ("kind:value" arg)
    ├── icon.png                   # workflow icon
    └── icons/*.png                # per-item icons
```

## Regenerating

Edit `generate.py`. Don't edit the generated files, because the next run
overwrites them. Then:

```sh
mise run alfred-menus
chezmoi apply "$HOME/Library/Application Support/Alfred/Alfred.alfredpreferences/workflows"
```

Alfred picks up the changes without a restart. The `icons/` directories are
rebuilt from scratch on each run, so icons that are no longer referenced are
removed.

### Icons

Icons are SF Symbols rendered white (`#FFFFFF`) to suit the dark Alfred
theme. The current or connected item uses a `-current` variant tinted with
the theme's selection colour (`#1B9BBC`). Both colours are in `generate.py`
(`WHITE`, `ACCENT`). Audio and Bluetooth items pick an icon by device kind:
headphones, display, laptop, virtual, mouse, keyboard, and so on. Use
outline symbols rather than multi-part `.fill` ones. With a single palette
colour, a fill symbol's inner detail disappears (`plus.circle.fill` renders as
a plain disc).

## Requirements and caveats

- `blueutil` and `switchaudio-osx` (Homebrew) are in the Ansible package
  catalog under the `omniwm` profile.
- **Bluetooth:** macOS aborts `blueutil` (exit 134) when Alfred has no
  Bluetooth access, and Alfred never prompts for it because its app bundle
  doesn't declare Bluetooth usage. Add Alfred in *System Settings → Privacy &
  Security → Bluetooth*. The action opens that page when it hits this error.
  Listing uses `system_profiler`, which needs no permission.
- **Wi-Fi:** macOS redacts the connected SSID unless
  `sudo ipconfig setverbose 1` has been run once. Without it, the "connected"
  row is left out. Disconnect and rescan have no unprivileged CLI, so those
  quickshell items are missing.
- **VPN:** the first action asks for Automation access so Alfred can control
  Shimo.
- **VPN groups:** Shimo's AppleScript lists groups as ordinary accounts and
  doesn't expose which accounts belong to a group. The filter reads that from
  Shimo's Core Data store (`Shimo4Profiles.sqlite`, opened read-only via
  `sqlite3 -json`). The menu navigates the hierarchy the way Alfred's file
  browser does, using `autocomplete`:
  - **Top level:** groups, collapsed, plus ungrouped VPNs. Enter on a group
    connects every member that isn't connected yet, or disconnects them all
    if they're already all connected. **Tab** opens the group (`vpn NAFIS › `).
  - **Inside a group:** "‹ Back", the group row, then its VPNs. Typing after
    `›` filters the members. Enter on a VPN toggles it.
  - **Any other text:** searches groups and the VPNs inside them.

  This is the only menu with the `"query"` option in `EXTRAS`: Alfred passes
  the query to the filter and its own matching is off. If Shimo's store can't
  be read (for example after a schema change), the menu falls back to a flat
  list.
- **Power:** the first action asks for Automation access so Alfred can
  control System Events, and Logout also needs it for loginwindow.
- Alfred rewrites `info.plist` if a workflow is edited in its GUI. Regenerate
  instead, to keep the chezmoi source authoritative.
