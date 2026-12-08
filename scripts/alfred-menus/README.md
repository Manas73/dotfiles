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
| Menus: Bluetooth | `bt` | `dotfiles.menus.bluetooth` | `bluetooth_menu.sh` | `system_profiler` (list), `blueutil` (scan, actions) |
| Menus: Wi-Fi | `wifi` | `dotfiles.menus.wifi` | `wifi_menu.sh` | `WiFiMenuHelper.app` (CoreWLAN), `networksetup` |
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
re-opens the main list. To give another menu a second stage, add a `"stage"`
entry for it in `EXTRAS` in `generate.py` (trigger name, script file, title,
JavaScript).

### Bluetooth: paired devices and scan

- **Main page:** power, connected devices, then paired devices, plus "Scan
  for devices" at the bottom. Unlike Wi-Fi, this can't filter to "known and
  in range": paired devices don't advertise themselves, so a scan can't tell
  whether a disconnected one is nearby.
- **Scan page** (`scan` stage): `blueutil --inquiry 8` lists discoverable
  devices that aren't paired. A device only shows up while it's in pairing
  mode. Enter pairs (`blueutil --pair`) and then connects, and reports the
  result as a notification. There's no PIN prompt: devices that need a legacy
  PIN fail with a notification, while modern devices pair without one. The
  page also has ‹ Back and Rescan rows. If Alfred has no Bluetooth access,
  the page offers to open the privacy settings instead.

### Wi-Fi: known networks and scan

- **Main page:** power, the connected network, and saved networks that are
  currently in range (saved networks come from
  `networksetup -listpreferredwirelessnetworks`, the in-range list from the
  system's cached scan). Enter joins one. The last row, "Scan for networks",
  opens the `scan` stage.
- **Scan page:** a fresh scan, which takes a few seconds, listing nearby
  networks that aren't saved, with security and signal strength. Enter on a
  secured network asks for its password in a dialog with hidden input, then
  joins with `networksetup -setairportnetwork`. Join errors are shown as a
  notification, because `networksetup` prints them but exits with 0. The page
  also has ‹ Back and Rescan rows.

macOS redacts Wi-Fi network names for any process without Location Services
access, and only an app bundle with a location usage string can be granted
that. So the workflow bundles `WiFiMenuHelper.app`, built from
[`wifi-helper/`](wifi-helper/). It's a background app, with no Dock icon,
that asks for Location once and prints the current network and scan results
(cached or fresh) as JSON. It's launched with `open -W -g -n` so that macOS
treats it, not Alfred, as the app asking for permission. The generator only
rebuilds it when `main.swift` or `Info.plist` change (`helper.sha256`). The
build is ad-hoc signed, and a new signature can make macOS ask for Location
again. Building needs `swiftc` (Xcode Command Line Tools).

Restart and shut down go through System Events, so apps with unsaved work
can cancel them. Logout uses the `aevtrlgo` ("really log out") event, which
skips the system's own confirmation dialog, because the menu has already
asked.

## Layout

```
scripts/alfred-menus/
├── generate.py           # workflow definitions: scripts, icons, info.plist
├── render_symbols.swift  # SF Symbol -> 128px PNG renderer
└── wifi-helper/          # WiFiMenuHelper.app source (main.swift, Info.plist)

chezmoi/Library/Application Support/Alfred/Alfred.alfredpreferences/workflows/
└── user.workflow.<uuid>/          # one per menu, generated
    ├── info.plist                 # external trigger -> script filter -> run script
    ├── filter.js                  # Script Filter (JXA): builds the item list
    ├── confirm.js / scan.js       # optional second-stage Script Filter (Power / Wi-Fi)
    ├── WiFiMenuHelper.app, helper.sha256   # Wi-Fi only: built helper + source hash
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
- **Wi-Fi:** the first time it runs, `WiFiMenuHelper` asks for Location
  access. If access is denied, the menus show an "Allow Location access" row
  that opens the settings page. Disconnect has no unprivileged CLI, so that
  quickshell item is missing.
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
