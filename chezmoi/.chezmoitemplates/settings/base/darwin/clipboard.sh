# ClipBook: trigger its "Show History" shortcut (Cmd+Opt+Ctrl+C).
# Synthesized keystrokes bypass Karabiner, so this still reaches ClipBook
# even though Hyper+C is remapped to the IDE submap there.
osascript -e 'tell application "System Events" to keystroke "c" using {command down, option down, control down}'
