# Multi Output Control

A native SwiftUI menu bar utility for macOS Multi-Output Devices. It controls the existing member devices through Core Audio without replacing routing or installing a driver.

## Features

- Detect the active Multi-Output Device and its connected members by persistent UID.
- Use the supplied blue speaker app icon in the menu bar, rendered in its original colors at 18 points.
- Show the menu bar icon only while a Multi-Output Device is the default output; keep monitoring in the background and restore the icon automatically when needed.
- Individual output sliders and a shared master level.
- Preserve relative output levels and channel balance during master changes.
- Volume-up/down media keys, held-key repeat, and mute/restore.
- A compact fading volume HUD with speaker/mute symbol, percentage and level bar.
- Fall through to macOS for normal outputs, unavailable controls and failed writes.
- Persistent per-device exclusions from master, keyboard and mute operations.
- A launch-at-login checkbox in the popover and Settings, backed by `SMAppService.mainApp` and the actual system registration/approval state.
- Accessibility status, permission settings links and retry control.
- HAL device/default-output/restart notifications and refresh after wake, without periodic polling.

Only writable, included, active members participate. Unsupported HDMI outputs are labeled rather than given a nonfunctional slider. A virtual output's writable HAL property does not prove audible attenuation at its destination.

## Build and install

Requires Xcode, Swift 6 and macOS 14 or later. No external dependencies.

```sh
swift test
./scripts/build-app.sh
```

The build script writes `~/Library/Developer/MultiOutputControl/Build/Multi Output Control.app` outside synced Documents, which can attach metadata that invalidates strict signing. It uses the first available Apple Development identity, or falls back to ad-hoc signing. Set `MULTI_OUTPUT_SIGN_IDENTITY` to select a certificate explicitly. The development app is not notarized.

The current version is installed at:

```text
~/Applications/Multi Output Control.app
```

To install a later build, quit the running app, copy the generated bundle to that path and verify its signature before launching. Use the same bundle ID and signing identity to preserve the permission identity. Open `Package.swift` in Xcode to edit/debug.

## Enable volume keys

1. Open the installed app's menu bar popover.
2. Select **Enable Accessibility…** and allow **Multi Output Control** in System Settings → Privacy & Security → Accessibility.
3. Return to the app or select **Retry**. If tap creation still fails, check Input Monitoring through the provided link.
4. Use the speaker keys, usually F10/F11/F12. Hold Fn if the keyboard is configured to emit ordinary function keys.

The app handles media AUX events, not arbitrary app shortcuts or unmodified function-key events. Step size is 1/16 of the master range. Each down/repeat performs one change; releases never write. Held mute toggles once. Successfully handled media keys show a custom AppKit/SwiftUI volume HUD for 1.25 seconds, followed by a short fade. It appears at the top center of the display containing the mouse pointer, accepts no focus or clicks, and refreshes its timeout during repeat. Normal outputs retain the system HUD. No private OSD API is used.

Permissions must be granted by the user. `keyboard-status.txt` under `~/Library/Logs/MultiOutputControl/` reports the current permission/tap status and a count of successfully handled volume events; it does not log general keyboard input. The diagnostic argument `--request-keyboard-access` opens the permission flow from the app.

## Master model

The initial master is the largest included channel level. Each channel has a gain relative to that master. Group changes multiply those gains by the new master; saturation is bounded by master 0…1. Device readbacks within 0.51 percentage points of an expected level are treated as hardware rounding, retaining the original gains rather than accumulating rounding drift. Larger individual/external changes and membership changes rebase the model without writing levels.

Mute writes zero to the included channels and keeps their gains and last audible master in memory. Unmute restores that master. Normalized levels and mute recovery are session state; exclusions persist across launches by UID. A zero-level output newly joining an already muted group stays silent until individually adjusted. Starting a group from all-zero levels uses a conservative first step of 1/16.

Group writes revalidate current output and membership, resolve device UIDs and check writable properties. On a HAL error, original channel values are restored where possible and the key is passed through. Hardware writes cannot be atomic across devices; disconnects can prevent restoration and are reported. Individual sliders apply changes while dragging, remain enabled for excluded writable devices, and set a uniform level on that device's channels; group changes preserve existing channel balance.

## Diagnostics

```sh
swift run AudioProbe
swift run AudioProbe --media-keys
```

These modes are read-only. The optional media probe listens passively for 15 seconds and does not suppress or inject events. A successful passive tap creation does not prove physical key reception or active suppression.

The following opt-in modes briefly change live levels and attempt restoration; do not adjust levels concurrently:

```sh
swift run AudioProbe --verify-member-volumes
swift run AudioProbe --verify-group-volume
```

The group probe tests relative down, mute/restore and an excluded member, then verifies original levels, mute states, membership and default output. No probe installs a driver or changes output routing. Restoration can fail if devices disconnect or the process is interrupted.

## Validation and remaining work

See `docs/FEASIBILITY.md` for the initial assessment, `docs/LIVE_TEST.md` for individual hardware writes, and `docs/KEYBOARD_CONTROL.md` for the master/keyboard milestone. Physical keyboard acceptance requires the user-granted permission and a real key test; automated key-state tests do not establish live event delivery.

Configurable step size and an optional menu bar percentage remain future work.

## Launch at login

Enable **Launch at login** in the popover or Settings. Registration uses the installed app through `SMAppService.mainApp`; macOS persists the login item. If approval is required, use the displayed **Open Login Items…** button. Disabling the option unregisters future login launches without quitting the running app. Adding this option does not automatically change your current registration. If a normal output is selected at login, the app remains hidden in the menu bar until a Multi-Output Device becomes active.
