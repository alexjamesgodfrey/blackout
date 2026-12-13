# Display compatibility and test guide

**Start in System Settings → Displays.** Each independently arranged display is one target. A black window covers the picture macOS sends to it. A splitter can send that picture to several panels. An ultrawide can show two computers side by side. The window follows the Mac's desktop in both cases. It cannot turn off the backlight, cover a monitor's own menus, or affect another computer's input.

**Testing status.** A single Dell U5226KW was detected on the development Mac. The original single-screen blackout was confirmed on that display. The following matrix gives expected behavior and checks for real hardware. The other physical setups have not been verified.

## Which screens can I control?

| Setup | What to expect and how to check |
| --- | --- |
| MacBook, iMac, or one external display | Try the restore controls before relying on them. In [closed-lid mode][clamshell], the internal panel can disappear entirely. Test opening the lid and closing it again with power and external input devices connected. |
| Extended desktop, TV or projector | Each independently arranged desktop should be selectable. With [a mirrored pair plus an extended display][mirror], the pair shares a cover. Verify the third screen stays usable. Switch to **Extended display** to control each separately. |
| HDMI splitter, daisy chain, MST hub, Thunderbolt dock or KVM | Count independent desktops again after switching inputs or reconnecting the dock. Some [MST setups][mst] duplicate a single signal. A clone made outside macOS may have no mirror indicator. If a screen is missing, [check the Mac's limits, cable and adapter, then connect directly][connection]. |
| Picture-by-picture, tiled panels or a display partitioned by software | If macOS sees two independent desktops, test both. A window manager that snaps apps to halves of one desktop still leaves one target. |
| [DisplayLink USB graphics][displaylink] | Establish a working extended desktop first. DisplayLink Manager may need Screen Recording permission to transmit the image over USB. Drawing a black window requires no such permission. Try unplugging the adapter mid-blackout. |
| [Sidecar][sidecar] and [Universal Control][universal] | Test the iPad in extended and mirrored Sidecar modes. The iPad's own sidebar and controls may remain visible. Universal Control shares input while each device shows its own apps, so it creates no extra Mac desktop. |
| [AirPlay][airplay] | Test **Extend** and **Mirror** separately, then disconnect. Sharing one window or streaming video has no independent desktop for the app to cover. |
| [Screen Sharing virtual displays][remote], virtual display drivers, headless Macs | Only desktops visible to the app's current macOS session are candidates. Keep a local recovery path when testing remotely. A cover on the virtual desktop might also obscure the remote view. |

## How display selection works

- **Position.** [AppKit's first screen][screens] is primary. [The screen with keyboard focus][focus] can be different. [Full screen frames][frame] include the menu bar and Dock. A display left of or below the primary can have a negative [coordinate][coordinates]. Scaled desktop sizes in points can differ from [backing pixels][scale].
- **Mirroring.** Quartz [identifies mirror groups][group] and [maps a follower to its source][source]. The source and independent displays both return zero from the latter query. Only the shared picture can be covered.
- **Identity.** A [numeric display ID][id] can change after restart, and [serial numbers][serial] may be missing. Saved sets use [ColorSync UUIDs][uuid]. Each saved target must match exactly one current, unmirrored display. Matching cannot guarantee physical identity through every dock or driver change. Check identical displays after swapping ports and recreate the set if necessary.
- **Reconfiguration.** [Display notifications][change] can also reflect [HDR headroom changes][hdr] with no new layout. The app compares display snapshots and clears covers when the layout changes. Recheck the menu after docking or changing modes.

## Configuration boundaries

| Configuration | What matters |
| --- | --- |
| Multiple GPUs or a Mac with a limited display count | The app cannot increase the number of supported displays. Start with a layout that already works in macOS. Docks, resolution, refresh rate and opening a laptop lid can affect it. |
| OLED, mini-LED, LCD, HDR, ProMotion or a color reference mode | A full cover draws black. Backlight glow, local dimming and physical power draw depend on the panel. A partial cover blends with content. Neither mode sets brightness, gamma or refresh rate. |
| Full-screen apps, Stage Manager, Spaces and a hidden menu bar | Covers request [participation in other apps’ Spaces](https://developer.apple.com/documentation/appkit/nswindow/collectionbehavior-swift.struct/canjoinallapplications). Test app switching and Mission Control. System interfaces, alerts, protected video and hardware controls can appear above or outside the panel. |
| A Mac with no logged-in GUI user or an incomplete display list | The app belongs to a user session. It cannot cover FileVault, the login screen or the lock screen. It offers no targets during an incomplete display snapshot. |
| An accessibility device, alternate keyboard layout or crowded menu bar | Try first-click restore, VoiceOver activation, reopening the app and a one-minute restore timer before covering everything. Shortcuts use physical key positions and may be reserved by other software. |

## Manual regression checks

1. Use two identical monitors. Put one left of the primary, then below it. Switch the main display, swap ports and relaunch. Check the menu targets, then try recalling a saved set with one screen removed. It must never substitute a same-name neighbor.
2. Mix Retina and 1× scaling. Rotate one panel to portrait, change resolution, and test an ultrawide. Use full opacity to inspect the outer edges, menu bar, Dock and camera housing area for gaps. Check the pointer on both covered and uncovered displays.
3. Start and stop HDR video on an uncovered display. Test variable refresh if available. Switch Spaces, use a full-screen app, then repeat with [separate Spaces][spaces] configured the other way. Watch for unexpected restores or a cover moving onto the wrong desktop.
4. Set a short restore timer and cover multiple displays. Clear one early and check the rest restore on schedule. Then unplug a covered display, change mirroring, sleep and wake, then reconnect. Reopen the menu after each change. Verify every remaining cover can be cleared and no new screen inherits a stale selection.
5. Record the macOS version, Mac model, connection path, display arrangement, scaling, mirror groups, action and observed result. Omit serial numbers and display UUIDs from public reports.

**Privacy.** A black window leaves the session unlocked. [ScreenCaptureKit][capture] can capture individual windows or exclude an app from a recording. Verify what an audience sees before presenting, and [lock the Mac with Control–Command–Q][lock] before leaving it unattended.

[clamshell]: https://developer.apple.com/documentation/coregraphics/cgdisplayisbuiltin(_:)
[mirror]: https://support.apple.com/guide/mac-help/extend-mirror-mac-desktop-multiple-displays-mchlb5f905a1/mac
[mst]: https://www.startech.com/en-us/pages/faq/mst-hubs-mac-osx-support
[connection]: https://support.apple.com/en-us/102501
[displaylink]: https://support.displaylink.com/knowledgebase/articles/2008685-macos-screen-recording-permission
[sidecar]: https://support.apple.com/en-us/102597
[universal]: https://support.apple.com/en-us/102459
[airplay]: https://support.apple.com/guide/mac-help/stream-video-and-audio-with-airplay-mchld7e543a0/mac
[remote]: https://support.apple.com/guide/mac-help/share-the-screen-of-another-mac-mh14066/mac
[screens]: https://developer.apple.com/documentation/appkit/nsscreen/screens
[focus]: https://developer.apple.com/documentation/appkit/nsscreen/main
[frame]: https://developer.apple.com/documentation/appkit/nsscreen/frame
[coordinates]: https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/CocoaDrawingGuide/Transforms/Transforms.html
[scale]: https://developer.apple.com/documentation/appkit/nsscreen/backingscalefactor
[group]: https://developer.apple.com/documentation/coregraphics/cgdisplayisinmirrorset(_:)
[source]: https://developer.apple.com/documentation/coregraphics/cgdisplaymirrorsdisplay(_:)
[id]: https://developer.apple.com/documentation/coregraphics/cgdirectdisplayid
[serial]: https://developer.apple.com/documentation/coregraphics/cgdisplayserialnumber(_:)
[uuid]: https://developer.apple.com/documentation/colorsync/cgdisplaycreateuuidfromdisplayid(_:)
[change]: https://developer.apple.com/documentation/appkit/nsapplication/didchangescreenparametersnotification
[hdr]: https://developer.apple.com/documentation/appkit/nsscreen/maximumextendeddynamicrangecolorcomponentvalue
[spaces]: https://developer.apple.com/documentation/appkit/nsscreen/screenshaveseparatespaces
[capture]: https://developer.apple.com/documentation/screencapturekit/capturing-screen-content-in-macos
[lock]: https://support.apple.com/en-us/102650
