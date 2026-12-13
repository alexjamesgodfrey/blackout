#!/bin/sh
set -eu
app="$HOME/Applications/Dell Shade.app"
test -x "$app/Contents/MacOS/DellShade" || { echo "Install Dell Shade in ~/Applications first." >&2; exit 1; }
label=local.alex.DellShade.login
domain="gui/$(id -u)"
mkdir -p "$HOME/Library/LaunchAgents"
file="$HOME/Library/LaunchAgents/$label.plist"
plutil -create xml1 "$file"
plutil -insert Label -string "$label" "$file"
plutil -insert RunAtLoad -bool YES "$file"
plutil -insert ProgramArguments -json '["/usr/bin/open","-g"]' "$file"
plutil -insert ProgramArguments.2 -string "$app" "$file"
launchctl bootout "$domain/$label" 2>/dev/null || true
launchctl bootstrap "$domain" "$file"
