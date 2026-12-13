# Dell Shade

Black out or dim any combination of Mac displays from the menu bar. Keep the desktop extended, the windows in place, and the other screens usable. Despite the original name, Dell Shade works with the desktops macOS exposes to apps, regardless of monitor brand.

**To get the picture back**, click a covered screen to restore it. When all screens are covered, press **Escape** while Dell Shade has focus. **Control–Shift–Command–R** restores all from another app when the shortcut is available. Reopening Dell Shade from Finder also clears all covers.

## Choose your setup

Open the moon in the menu bar. If several displays have the same name, choose **Identify Displays** to show matching numbers for three seconds.

| What you want | What to choose |
| --- | --- |
| Leave a single monitor connected and dark | **Black Out** next to its name |
| Work on two monitors and darken the laptop | Select the built-in screen. Leave the external screens uncovered. |
| Work on the laptop alone | **Black Out External Displays** on an extended desktop |
| Watch a film on one display | **Keep Only** and choose that display |
| Darken the entire desk | **Black Out All** |
| Reuse a selection | Cover the desired displays, leave one visible, then choose **Saved Sets → Save Current Selection…** |
| Present on a projector | Use an extended desktop for independent control. A mirrored projector shows the same cover as its source. |

Individual actions affect one logical desktop. **Keep Only**, **Black Out External Displays** and recalled sets replace the selection. Extra desktops remain visible when recalling a set. A set is unavailable if any target is missing, mirrored or has an ambiguous identifier. Check the numbers again after swapping ports, especially with identical monitors.

## Options

- **Darkness** defaults to 100% black. Choose 90%, 75%, 50% or 25% for a translucent cover. Even a dim cover consumes the first click to restore it.
- **Auto-Restore** defaults to off. Choose 1, 5, 15, 30, 60 or 120 minutes. The countdown starts with the first cover. Adding screens keeps the same deadline. Selecting a duration again restarts the timer.
- **Toggle Display Under Pointer** optionally registers **Control–Shift–Command–B**. Point at a screen and press it to cover or restore that screen. This option starts off.
- **Keep Displays Awake This Session** optionally prevents idle display and system sleep while any cover is up. It uses more power and resets after the last cover is removed. Normal macOS sleep behavior is the default.
- **Copy Display Report** copies software versions and desktop geometry for troubleshooting. It omits display names, serial numbers and UUIDs. Review it before sharing.

Shortcuts use the physical US keyboard positions. Another app may reserve a shortcut. The restore shortcut is requested only during a cover session. If it is unavailable, use the mouse, the menu, or reopen the app.

## What happens when the setup changes?

Dell Shade starts with every screen visible. It clears covers on a layout change, sleep, wake or switching away from your user session. An HDR brightness notification with an unchanged layout leaves the selection alone. Set names, display UUIDs for saved sets, and options stay in local preferences. Sets only apply on request.

A cover changes the displayed image. It leaves the monitor's hardware brightness, power state and connection alone. A backlight may still glow. The Mac stays unlocked, and screen sharing can capture a window behind the cover. Lock the Mac for security.

- [Display compatibility and manual tests](docs/displays.md) covers mixed scaling, portrait screens, docks, clamshell mode, KVMs, Sidecar, DisplayLink, AirPlay, virtual displays and more.
- [Research and design decisions](docs/research.md) compares five utilities and links to primary documentation.

## Build and install

The deployment target is macOS 13. Build locally with Xcode Command Line Tools and Swift 5.9 or newer. Quit an older copy before replacing it.

```sh
git clone https://github.com/alexjamesgodfrey/dell-shade.git
cd dell-shade
./build.sh
mkdir -p ~/Applications
ditto "build/Dell Shade.app" "$HOME/Applications/Dell Shade.app"
open "$HOME/Applications/Dell Shade.app"
```

The script builds for the current Mac and signs the bundle locally. Use `./build.sh --universal` to include Apple silicon and Intel when your SDK supports both. These are local ad-hoc builds. There is no notarized installer.

### Launch at login

Run `./enable-login.sh` after installing in `~/Applications`. This registers a per-user LaunchAgent that opens the menu bar app with all displays visible. Existing installations keep the same app path and bundle identifier. Use a single login mechanism to avoid duplicate starts.

To disable the LaunchAgent, run

```sh
launchctl bootout "gui/$(id -u)/local.alex.DellShade.login"
rm "$HOME/Library/LaunchAgents/local.alex.DellShade.login.plist"
```

### Development

Run `swift test` with Xcode installed. Tests exercise simulated layouts, stale menu commands, saved sets, timers, the active desktop snapshot, and offscreen AppKit controls. They do not change display settings or darken your desktop. The macOS workflow also builds and verifies both CPU architectures.

For hardware reports, include the connection path, expected and observed behavior, and the display report. The [manual checklist](docs/displays.md#manual-regression-checks) describes cases that require physical or remote devices.
