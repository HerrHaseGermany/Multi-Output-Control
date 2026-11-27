# Master volume and media keys

Date: 2026-11-27.

## Implementation

- `AudioHardware/GroupVolumeModel.swift`: multiplicative per-channel gains, master 0…1, zero/mute recovery, external/membership rebasing and tolerance for rounded hardware readback.
- `AudioHardware/CoreAudioService.swift`: group write capability/membership/default-output checks and best-effort rollback after failures.
- `MultiOutputControl/AudioDeviceManager.swift`: fresh HAL inventory before every keyboard operation; active, included, writable members only; UID exclusions in UserDefaults.
- `MultiOutputControl/MediaKeyController.swift`: public session event tap, active filtering, explicit Accessibility trust gate, disabled-tap recovery and permission flow. The run-loop source is attached only to the main loop, matching actor-isolated application state.
- `MultiOutputControl/MediaKeySequence.swift`: volume down/up pair tracking, repeat, one mute action per held press, and fallthrough after failed handling.
- SwiftUI master slider, mute button, per-device inclusion toggles, status and permission links.

Ordinary F-key events are not intercepted. Speaker media events are required, possibly by holding Fn. The active tap never handles unrelated keys. Volume writes are synchronous in the callback so a failed operation can fall through; the successful live three-member write took approximately 44 ms. This is a single local measurement, not a worst-case Bluetooth latency guarantee. Tap timeouts cause asynchronous recovery. If a device write stalls, the OS may temporarily disable the tap.

## Local hardware validation

Active group: Bose USB Audio, OpenRun Pro 2 by Shokz, Playstation Airplay.

The first strict readback check exposed hardware quantization: Bose rounded requested 0.4125 to 0.41. Initial levels were restored even after that check failed. The model and tests now tolerate hardware rounding up to 0.0051 scalar units without rebasing gains on every change.

The final `swift run AudioProbe --verify-group-volume` completed successfully:

- Relative master-down and channel ratios verified within hardware resolution.
- All included channel levels reached zero for mute.
- Unmute restored the prior relative levels within device resolution.
- Excluded Playstation Airplay remained at 1.0 while the other outputs changed.
- Original levels restored and verified within 0.0001: Shokz channels 0.5784342289, Bose 0.44, Playstation Airplay 1.0.
- All other discovered output levels and mute states were unchanged; default output and full/active membership were unchanged.

These are HAL observations, not measured acoustic levels. The diagnostic exercises the same master model and group HAL writer but does not inject a keyboard event or click a UI slider.

## Signing, installation and permissions

Installed path: `/Users/christianraudzis/Applications/Multi Output Control.app`.

Bundle ID remains `de.raudzis.multioutputcontrol`. The app is now signed with the locally available Apple Development identity rather than ad hoc; identity and strict validity were checked on the installed bundle. The build script reuses an available development certificate by default. The earlier build-path instance was stopped before launching the installed one.

Opened the permission flow from the installed app with `--request-keyboard-access`. Its first runtime report showed Accessibility false, Input Monitoring false, tap inactive and zero handled events. The user must approve Accessibility in System Settings. No permission database was edited, and no authorization was granted programmatically.

After the final installed-app launch, its runtime report confirmed Accessibility true, Input Monitoring true and tap running true. At that check, zero volume events had been handled. A physical speaker-key test was requested from the user; delivery, suppression, held-key repeat and normal-output coexistence still need that evidence. The application provides a retry control and restarts the tap when it becomes active or wakes. Its runtime report is `~/Library/Logs/MultiOutputControl/keyboard-status.txt`.

## Tests and pending acceptance

All eight automated tests passed (five volume-model tests and three media-key-sequence tests); Debug/Release builds and strict installed-bundle signature verification passed. Automated tests cover relative gains/channel balance, zero/mute/unmute, membership/external edits, rounded readback drift, membership changes while muted, down/up deduplication, repeat, held mute, unrelated keys, normal-output fallthrough and failure fallthrough. Build/test outcomes do not replace the physical keyboard test.

User acceptance: allow Accessibility, select the existing Multi-Output Device, press volume down/up and mute, hold volume down, then select a normal output and confirm native handling. Observe excluded outputs remain unchanged. No output switch was made automatically for this test.

## Public references

- [Apple: Creating an event tap](https://developer.apple.com/documentation/coregraphics/cgevent/tapcreate(tap:place:options:eventsofinterest:callback:userinfo:))
- [Apple: Accessibility trust and prompt](https://developer.apple.com/documentation/applicationservices/1459186-axisprocesstrustedwithoptions)
- [Apple: Disabled event tap](https://developer.apple.com/documentation/coregraphics/cgeventtype/tapdisabledbytimeout)

## Physical keyboard acceptance

The user tested volume down, volume up and mute/restore with the active Multi-Output Device and explicitly confirmed: "Ja, alles funktioniert". This establishes real keyboard operation for the current installed app and three-member setup. Held-key repeat and switching to a normal output were not separately confirmed by that test.

## Custom volume HUD

Added `VolumeHUDController.swift`: a reusable borderless nonactivating NSPanel hosting a SwiftUI speaker/mute symbol, percentage and 16-segment bar over an NSVisualEffectView HUD material. The panel cannot become key or main and ignores mouse input. It joins Spaces as a fullscreen auxiliary panel, choosing the display under the pointer and positioning near its bottom center. Actual fullscreen/multiple-display presentation needs separate acceptance.

Only successfully handled volume media-key operations schedule presentation; failures and ordinary macOS outputs do not show a custom HUD. Rendering is deferred until the tap callback returns. A new press updates the existing panel and restarts the 1.25-second interval; a 180-ms fade follows. A new press replaces an in-flight fade. No private native-OSD framework or API is used.

Debug/Release compilation and all eight existing audio/key-sequence regression tests passed. The updated bundle was installed at `~/Applications/Multi Output Control.app`, strict signature verification passed, and that exact installed executable was launched. Requested a physical-key visual check from the user; visual acceptance was pending at this point. These regression tests do not verify HUD layout or Space behavior.

Primary APIs: [Apple NSPanel](https://developer.apple.com/documentation/appkit/nspanel), [nonactivating panel](https://developer.apple.com/documentation/appkit/nswindow/stylemask-swift.struct/nonactivatingpanel), [mouse transparency](https://developer.apple.com/documentation/appkit/nswindow/ignoresmouseevents).

The user confirmed the HUD is visible and requested top-center placement. Updated its origin to 24 points below the visible screen top (beneath the menu bar), horizontally centered on the pointer display. This replaces the initial bottom-center placement.

## Independent individual controls

The user clarified that excluded outputs must remain manually adjustable. Individual HAL writes already resolve the requested UID independently of exclusions; the UI now also leaves device controls at full opacity, subdues only the unchecked master-inclusion label, and names the section "Outputs". Individual sliders now write through their value binding while dragged (also covering direct value changes), rather than waiting for an editing-ended callback. Only missing writable HAL volume capability disables an individual slider. Group selection and UID exclusions are unchanged.

Debug and Release builds passed and strict verification accepted the updated app installed in `~/Applications`; the installed executable was restarted. This change has not yet been verified through a physical excluded-device slider interaction.

## Automatic menu bar visibility

The MenuBarExtra now binds `isInserted` to whether the current default output is identified as a Multi-Output Device. The condition does not depend on writable members or exclusions: a selected Multi-Output Device remains accessible even when all members are excluded. Ordinary outputs or no known output hide the item. The app-level AudioDeviceManager remains alive to observe HAL default-output changes and reinsert the item automatically; normal-output key fallthrough is unchanged. There is no stored visibility toggle.

Release build, installed-bundle strict signature verification and installed executable launch passed. A real switch from multi-output to normal output and back remains to be confirmed visually.

Reference: [Apple MenuBarExtra insertion binding](https://developer.apple.com/documentation/swiftui/menubarextra/init(isinserted:content:label:)).

## Menu bar artwork

The menu bar label now loads the bundled `AppIcon.icns` at 18×18 points, with original-color rendering rather than template tinting. This reuses the user's blue three-speaker app icon. The automatic visibility condition is unchanged. Release build and strict installed-bundle signature verification passed; the updated app was launched from `~/Applications`. Actual menu bar legibility has not been visually inspected through tooling.

## Settings window activation

The user reported settings opening behind other applications. Replaced the gear SettingsLink with the public `openSettings` environment action, explicitly activating the app first. Added an NSViewRepresentable confined to the settings content; after its window attaches, it activates the app and calls `makeKeyAndOrderFront` on that exact window. Existing settings windows are brought forward by `openSettings()`. No always-on-top window level is applied, and HUD/menu window focus behavior is unchanged.

Release compilation and strict signature verification passed. Updated and launched the installed `~/Applications` bundle. Computer Use could not inspect the exact installed app due to server timeout `-10005`; requested user confirmation of the real gear action. Visual acceptance is pending.

References: [Apple OpenSettingsAction](https://developer.apple.com/documentation/swiftui/opensettingsaction) and [Apple callAsFunction](https://developer.apple.com/documentation/swiftui/opensettingsaction/callasfunction()).

The user subsequently confirmed activation improved normal window ordering but reported the still-open menu bar window overlapping settings. The gear action now first closes the exact window hosting MenuBarView, captured by a weak NSViewRepresentable reference, then activates the app and opens settings. This avoids promoting settings to an always-on-top level and does not rely on the global key window. Release build and strict installed-bundle verification passed; installed app restarted. Overlap acceptance is pending a user test.

## Launch at login

Added a checkbox in the menu bar popover and settings through `LaunchAtLoginView` and `LaunchAtLoginService`. Uses `SMAppService.mainApp.register()`/`unregister()`, reads the actual system status after each operation, and refreshes on view appearance and application activation. `requiresApproval` remains selected but displays an approval explanation and a link to the Login Items pane. Errors are shown inline; no saved boolean is substituted for system status. The option's addition does not change registration automatically.

Release build and installed-bundle strict verification passed. The app was updated in `~/Applications` and restarted. Certificate chain, identity match and validity were separately verified; see `SIGNING.md`. Login-item enable/disable interaction and an actual logout/login launch have not yet been tested. The checkbox is available in the menu when a Multi-Output Device is selected and in the existing settings window.

Reference: [Apple SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice).
