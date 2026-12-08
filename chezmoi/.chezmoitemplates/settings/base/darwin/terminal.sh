# New Alacritty window on every call: ask the running instance over its IPC
# socket, and only launch the app (open -a Alacritty) when none is running.
/Applications/Alacritty.app/Contents/MacOS/alacritty msg create-window 2>/dev/null || open -a Alacritty
