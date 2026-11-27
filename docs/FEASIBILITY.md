# Feasibility — 2026-11-27

## Verified environment

- Apple Silicon arm64; macOS 27.2.1, build 26B131.
- Xcode at `/Applications/Xcode.app/Contents/Developer`.
- Apple Swift 6.4.2; macOS SDK 27.2.
- No external dependencies or custom audio driver required for the initial HAL controls.

## Local read-only hardware probe

| Output | Scalar level at probe | HAL says writable | HAL mute control |
| --- | --- | --- | --- |
| LU28R55 (HDMI) | unavailable | No | No |
| OpenRun Pro 2 by Shokz (default) | 81.1% | Yes, channels 1 and 2 | Yes |
| Bose USB Audio | 44% | Yes, main element | Yes |
| MacBook Air Speakers | 25% | Yes, main element | Yes |
| BoomAudio | 100% | Yes, channels 1 and 2 | Yes |
| MJAudioRecorder | 100% | Yes, main element | Yes |
| Playstation Airplay | 100% | Yes, main element | Yes |

These are capability queries and snapshots, not audible playback or successful write tests. Virtual devices may expose a writable property without controlling the actual listening endpoint. The probe performed no volume writes and no routing changes.

During the initial probe, no aggregate/Multi-Output Device was present. At that initial stage, member discovery, nested aggregate behavior, device changes and group volume were unverified; the later member discovery and individual-write results are recorded in `LIVE_TEST.md`. No temporary Multi-Output Device was created and the default output was left unchanged.

## Public API and SDK findings

- `kAudioHardwarePropertyDevices` and `kAudioHardwarePropertyDefaultOutputDevice` supply inventory and current default output.
- Device UID, rather than temporary object ID, identifies a device across connections.
- `kAudioAggregateDevicePropertyComposition` and `kAudioAggregateDeviceIsStackedKey` distinguish mirrored output from stacked channels. The installed `AudioHardware.h` explicitly defines `stacked = 0` as feeding all output streams the same data. The initial implementation followed this header and required an explicit false value. The subsequent real-device test disproved that interpretation: Audio MIDI Setup produces `stacked = 1` for Multi-Output Devices on this Mac. The corrected implementation requires an explicit true value; see `LIVE_TEST.md`.
- Full subdevice lists contain UIDs; active subdevice lists contain AudioObjectIDs. Both are queried. The initial UI shows currently discoverable output members from the full list; disconnected UIDs are counted. Active membership must gate future master writes.
- Scalar volume and mute support must be tested per element, including main and channel elements. HDMI lacks those controls on this hardware; adding a slider cannot create device-level attenuation. No driver fallback is implemented.
- HAL service restart, device changes and wake are handled with refreshes, but real disconnect/wake/coreaudiod restart acceptance remains pending. No service was restarted during development.

## Media keys

The diagnostic uses public `CGEvent.tapCreate` in listen-only mode and bridges the public `NSEvent.EventType.systemDefined` event type. The AUX subtype (8) and volume key codes (0, 1, 7) match the installed IOKit `IOLLEvent.h` and `ev_keymap.h` headers. It does not use private OSD or media-control frameworks.

Local preflight returned false for both Input Monitoring and Accessibility. A passive session tap nevertheless returned a port. During the 15-second probe, no matching hardware key events were observed. Therefore **actual key reception, repeat behavior and suppression are not established**. Tap creation alone is insufficient evidence. No permissions were requested or system settings modified.

A future active tap needs a user-driven physical-key test from a consistently signed app, with permissions enabled as needed. It must consume both down/repeat and corresponding up only when the active output and included member capabilities permit handling, fall through on failures and normal outputs, and recover from disabled taps or revoked consent. F10/F11/F12 configured as ordinary function keys may not produce media AUX events. Other audio utilities may also intercept those events; coexistence remains to be tested.

## Volume display

No supported public API for displaying the native system volume HUD was established in this phase. No private API is used and no HUD is shipped. A custom compact SwiftUI/AppKit HUD can be considered later.

## Validation still needed

1. Completed for the user-created three-member Multi-Output Device; see `LIVE_TEST.md`.
2. Move each controllable slider during playback, verify the listening level and compare HAL readback; check HDMI is labeled unsupported.
3. Switch default output, reconnect Bluetooth/USB, change aggregate composition, sleep/wake and verify updates without automatic writes.
4. Test physical media key down/up, repeat and permissions in the future keyboard milestone.
5. Validate master/clipping/mute/exclusion/reconnect behavior before enabling shared writes.

## Primary references

- [Apple: Active subdevice list](https://developer.apple.com/documentation/coreaudio/kaudioaggregatedevicepropertyactivesubdevicelist)
- [Apple: Aggregate composition key](https://developer.apple.com/documentation/coreaudio/kaudioaggregatedeviceisstackedkey)
- [Apple: CGEvent tap creation](https://developer.apple.com/documentation/coregraphics/cgevent/tapcreate(tap:place:options:eventsofinterest:callback:userinfo:))
- [Apple: Input Monitoring preflight](https://developer.apple.com/documentation/coregraphics/cgpreflightlisteneventaccess())
- Installed SDK: `CoreAudio.framework/Headers/AudioHardware.h`; `IOKit.framework/Headers/hidsystem/{IOLLEvent.h,ev_keymap.h}`.

## Build and launch results

- Phase 1: `swift run AudioProbe --media-keys` built and completed successfully, with the read-only observations above.
- Phase 2: `swift build` and `./scripts/build-app.sh` completed successfully for arm64.
- `plutil -lint Resources/Info.plist` and `git diff --check` passed.
- `codesign --verify --strict --verbose=2` accepted the generated app; signing is ad hoc, not Developer ID/notarized.
- Launched the exact `dist/Multi Output Control.app` bundle and confirmed its executable process path.
- Two attempts to inspect the running app through Computer Use failed with server timeout `-10005`. Visual layout, popover opening and slider interaction are therefore not validated. Process launch is not UI acceptance.
- During this initial milestone no live volume writes, routing changes, permission changes or audio service restarts were performed. A later reversible write test is recorded in `LIVE_TEST.md`. No idle CPU/RAM benchmark was taken.
