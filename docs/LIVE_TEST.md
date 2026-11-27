# User-created Multi-Output Device — live test

Date: 2026-11-27. User explicitly provided a newly created Multi-Output Device for testing.

## Discovery and correction

The new device is the current default output (temporary HAL ID 162), UID `~:AMS2_StackedOutput:0`, name `Multi-Output Device`. Its full UID list and active ID list both identify:

- Bose USB Audio (129)
- OpenRun Pro 2 by Shokz (149)
- Playstation Airplay (124)

Its real composition reports `stacked = 1`. The initial implementation used `stacked = 0` based on the installed SDK header, which caused a false negative. Corrected the interpretation to require an explicit true value, grounded in the actual device created by Audio MIDI Setup. Detection now reports `Multi-output: true`. Ordinary devices continue to report false. A regular user-created Aggregate Device has not been tested as a negative comparison.

The group itself exposes no scalar volume control, while all three members expose writable controls. This supports controlling the members individually without replacing routing; it does not establish audible attenuation by the virtual Playstation Airplay device.

## Reversible live writes

Ran `swift run AudioProbe --verify-member-volumes`. For each active member, lowered each writable channel by 0.01, read back the level, restored its saved value, and verified restoration. Values below are HAL scalar values, not measured acoustic loudness.

| Member / element | Before | Requested | Read back | Restored |
| --- | --- | --- | --- | --- |
| Shokz / 1 | 0.81102335 | 0.80102336 | 0.80102336 | 0.81102335 |
| Shokz / 2 | 0.8110236 | 0.8010236 | 0.8010236 | 0.8110236 |
| Bose / 0 | 0.44 | 0.43 | 0.43 | 0.44 |
| Playstation Airplay / 0 | 1.0 | 0.99 | 0.99 | 1.0 |

All three tests passed. Final readback confirmed all initially discovered device levels and mute states were restored, and default output plus full/active membership were unchanged. No output selection, routing, permission or aggregate configuration changes were made.

## Application validation

Release build passed. Initial strict signature verification passed, but a later check found File Provider had attached a disallowed `com.apple.FinderInfo` xattr to the Documents-based bundle. Updated the build script to produce the runnable bundle outside synced Documents at `~/Library/Developer/MultiOutputControl/Build/Multi Output Control.app`. Rebuilt, launched that exact bundle, confirmed its executable process path and passed strict signature verification again after launch. The earlier `dist/` bundle is superseded. Computer Use again failed with server timeout `-10005`, so the displayed popover and slider interaction have not been visually validated. The pre-existing running instance's response to the original device creation was not inspected before restarting.

The HAL writes were exercised through the dedicated diagnostic, not a UI slider. Actual audible playback, disconnect/reconnect, normal aggregate comparison, shared master levels, mute writes and physical media keys remain unverified. No master or keyboard control was added in this follow-up test.
