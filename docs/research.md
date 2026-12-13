# Designing a reversible display blackout

The core use case is leaving a display in the desktop layout while showing black on it. An opaque window can do that without changing cabling, color settings or monitor controls. Apps can still place windows behind the cover. Restore the display to get those windows back.

The comparisons below come from vendor documentation. Treat the acceptance checks as a test plan. Individual Mac and display combinations need hardware verification.

## What other tools solve

| Product | Documented behavior | Design implication |
| --- | --- | --- |
| [Lunar BlackOut](https://lunar.fyi/#blackout) | A shortcut targets the screen under the pointer. It also offers an all-except-one workflow and automatic built-in screen handling. Its [implementation varies by Mac](https://lunar.fyi/faq#blackout) and can disconnect a display. | Offer an explicit choice of the one screen to keep visible. A command invoked from a menu bar can otherwise target the screen hosting the menu by accident. |
| BetterDisplay | [Brightness controls](https://betterdisplay.pro/guide/interface-reference/app-menu/device-menu/sliders/) can combine hardware and software changes. [Connection management](https://betterdisplay.pro/guide/interface-reference/settings/displays/overview/connections/) separately covers standby, soft disconnection, wake behavior and recovery if no usable display remains. | Keep blackout independent from the monitor's brightness and connection. Always provide a way back when the last screen goes dark. |
| [MonitorControl](https://github.com/MonitorControl/MonitorControl) | Uses DDC for supported external controls, Apple protocols for some displays, gamma adjustments and overlay dimming. It documents overlays for AirPlay, Sidecar and DisplayLink. | Target the logical desktop macOS exposes. A working hardware control channel shouldn't be a prerequisite. Test each transport before claiming compatibility. |
| [ScreenFocus](https://www.apptorium.com/screenfocus) | Follows the cursor, with dim level, delay, fade and display exclusions. | Pointer movement alone can reveal content while crossing a dark screen. Keep deliberate blackout separate from any future automatic dimming mode. |
| [HazeOver](https://hazeover.com/help.html) | Can dim screens without keyboard focus or highlight the front window on each screen. | A user watching video on one screen while typing on another may want both visible. Let the user choose the group instead of inferring it from keyboard focus. |

## How the findings shape Dell Shade

| Decision | Reason |
| --- | --- |
| Cover a logical desktop with an AppKit panel | Disconnection moves windows and may free a display slot. A black overlay keeps the original desktop. Hardware-specific DDC, panel standby and color table changes would have different recovery requirements. |
| Show numbers and names together | Identical screens and a menu bar on the wrong display make targeting by model or focus unreliable. An optional keyboard action uses the pointer position at the time of the command. |
| Request individual keyboard shortcuts | The app registers hot keys with HIToolbox instead of watching all input. Restore is scoped to a session. The pointer shortcut is opt-in. Local click and Escape paths remain available if registration fails. |
| Compare snapshots on a display notification | [EDR headroom](https://developer.apple.com/documentation/appkit/nsscreen/maximumextendeddynamicrangecolorcomponentvalue) can trigger the notification while a movie plays. A changed identity, scale, rotation, frame or mirror state clears the session. |
| Treat current selections and stored sets differently | Launch, docking and wake never apply a saved selection. A manually chosen set must resolve every target before changing the desktop. |
| Respect idle sleep by default | The optional awake mode uses a [process activity](https://developer.apple.com/documentation/foundation/processinfo/activityoptions/idledisplaysleepdisabled) during one session. Restore releases it. A closed lid or deliberate sleep can still put the Mac to sleep. |

## Priorities and acceptance checks

### 1. Make recovery independent of the menu

- **Only display or all displays dark.** Provide a visible explanation before activation, a keyboard action and a pointer action. The first click on an inactive cover should restore it and consume the click. Test with a clickable control immediately behind it. See AppKit's [first-click behavior](https://developer.apple.com/documentation/appkit/nsview/acceptsfirstmouse(for:)).
- **Another app has focus.** Keep the cover in place while the user types on a visible screen. Escape in that app belongs to that app. Avoid monitoring every key event. Apple's [global event monitor](https://developer.apple.com/documentation/appkit/nsevent/addglobalmonitorforevents(matching:handler:)) requires accessibility trust for key events and misses events sent to the monitoring app itself. Test any dedicated shortcut for conflicts and retain a fallback.
- **The menu icon disappears.** [A status item can report itself visible even when the menu bar runs out of space](https://developer.apple.com/documentation/appkit/nsstatusitem/isvisible). Handling [reopen events](https://developer.apple.com/documentation/appkit/nsapplicationdelegate/applicationshouldhandlereopen(_:hasvisiblewindows:)) provides another recovery path for an already-running app.
- **VoiceOver or keyboard-only operation.** Use native menu commands, label the icon and distinguish duplicate models with text. Verify that the user can hear the target, its state and the restore action without seeing the icon. Check with Full Keyboard Access and VoiceOver separately. See Apple's [accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility), [menu](https://developer.apple.com/design/human-interface-guidelines/menus) and [keyboard](https://developer.apple.com/design/human-interface-guidelines/keyboards) guidance.

### 2. Keep a predictable desktop

- **Launch, docking and wake.** Start with the desktop visible. Clear covers if [display parameters change materially](https://developer.apple.com/documentation/appkit/nsapplication/didchangescreenparametersnotification), including changes while a menu is open. Use the [workspace notification center](https://developer.apple.com/documentation/appkit/nsworkspace/notificationcenter) for [screen sleep](https://developer.apple.com/documentation/appkit/nsworkspace/screensdidsleepnotification), [wake](https://developer.apple.com/documentation/appkit/nsworkspace/screensdidwakenotification) and [user switching](https://developer.apple.com/documentation/appkit/nsworkspace/sessiondidresignactivenotification). Test unplugging the only uncovered display.
- **Multiple screens.** Identify screens before applying a group action. Test covering two matching displays, restoring just one, keeping a chosen display visible and restoring everything. Verify full-screen video and switching Spaces with AppKit's [all-Spaces](https://developer.apple.com/documentation/appkit/nswindow/collectionbehavior-swift.struct/canjoinallspaces) and [full-screen auxiliary](https://developer.apple.com/documentation/appkit/nswindow/collectionbehavior-swift.struct/fullscreenauxiliary) behavior. These flags alone don't prove that a window covers every system interface.
- **Power and privacy.** Black pixels can leave a backlight glowing. Avoid promises about energy savings, panel standby or freed display capacity. Respect the user's sleep policy. Apple's [idle display sleep override](https://developer.apple.com/documentation/foundation/processinfo/activityoptions/idledisplaysleepdisabled) would deliberately keep a screen powered. A sharing app can [capture an individual window](https://developer.apple.com/documentation/screencapturekit/sccontentfilter/init(desktopindependentwindow:)) separately from the cover. Stop sharing sensitive content and lock the Mac when leaving it unattended.

### 3. Make installation and upgrades predictable

- **Login.** For macOS 13 and later, [SMAppService.mainApp](https://developer.apple.com/documentation/servicemanagement/smappservice/mainapp) supports registration from the app. Handle [approval required](https://developer.apple.com/documentation/servicemanagement/smappservice/status-swift.enum/requiresapproval) explicitly. If migrating a per-user LaunchAgent, preserve the user's choice, avoid registering two starters and verify login with all screens visible.
- **Public builds.** Distinguish a local ad-hoc build from a downloadable release. For direct distribution, follow Apple's [packaging](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution) and [Developer ID notarization](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) guidance. Verify the downloaded archive on a clean Mac. A [universal binary](https://developer.apple.com/documentation/apple-silicon/building-a-universal-macos-binary) can contain Intel and Apple silicon slices. Test each architecture and the minimum supported macOS version before advertising support.
