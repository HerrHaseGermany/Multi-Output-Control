# Installed app signing verification

Verified 2026-11-27 after installing the launch-at-login update.

- Bundle: `/Users/christianraudzis/Applications/Multi Output Control.app`
- Identifier: `de.raudzis.multioutputcontrol`
- Signer: `Apple Development: christian@raudzis.de (MPQGS4RVM5)`
- Team ID / certificate OU: `FKDYCC3CL6`
- Leaf certificate SHA-1: `197B601E5A5CB1E65F647B44264257AD46D2AC42`
- Validity: 2026-03-06 11:48:45 UTC through 2027-03-06 11:48:44 UTC.

The certificate extracted from the installed app matches the valid code-signing identity reported by `security find-identity -v -p codesigning`. `codesign --verify --deep --strict --verbose=2` accepted the installed bundle. `security verify-cert` with the code-signing policy accepted its extracted leaf, intermediate and root certificate chain. The designated requirement pins the bundle identifier, Apple trust anchor and current development certificate subject. This is an Apple Development signature, not a notarized Developer ID distribution.

The build script selects an available Apple Development identity unless `MULTI_OUTPUT_SIGN_IDENTITY` is explicitly supplied. Only one valid identity was present at verification time. The installed app was launched from the verified path after the update.
