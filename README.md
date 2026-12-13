# Dell Shade

A macOS menu bar app that covers a Dell U5226KW with a black window while keeping the display connected and the desktop layout intact. The backlight may still glow.

Click the moon in the menu bar and choose **Black Out Dell**. Press **Escape** to restore the picture. Switching apps or changing the display configuration also dismisses the cover.

## Build and install

On macOS with Xcode Command Line Tools installed, run these commands from the repository root.

```sh
./build.sh
mkdir -p ~/Applications
ditto "build/Dell Shade.app" "$HOME/Applications/Dell Shade.app"
open "$HOME/Applications/Dell Shade.app"
```

The build uses Swift and AppKit and signs the app locally.

## Launch at login

Run `./enable-login.sh` to install a per-user LaunchAgent. It opens the menu bar app at login and leaves the screen visible until you choose to black it out.

To disable automatic launch, run

```sh
launchctl bootout "gui/$(id -u)/local.alex.DellShade.login"
rm "$HOME/Library/LaunchAgents/local.alex.DellShade.login.plist"
```
