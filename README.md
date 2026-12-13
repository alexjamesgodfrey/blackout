# Dell Shade

A macOS menu bar app that covers one display at a time with a black window while keeping the desktop layout intact. It supports built-in screens and external monitors of any brand. The backlight may still glow.

Click the moon in the menu bar and choose **Black Out** for the display you want. The list refreshes each time you open the menu. Displays with identical names get numbers. Mirrored screens share the same picture and black out together.

Press **Escape** while the cover has focus to restore the picture. You can keep working on another display and then click the black screen or choose **Restore Display** from the moon menu. Changing the display configuration also dismisses the cover.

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
