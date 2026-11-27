#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
swift build -c release
bin_path="$(swift build -c release --show-bin-path)"
# Build the runnable bundle outside synced Documents to avoid File Provider
# attaching FinderInfo after signing. Override only with a non-synced directory.
app_dir="${MULTI_OUTPUT_APP_DIR:-$HOME/Library/Developer/MultiOutputControl/Build}"
app_path="$app_dir/Multi Output Control.app"
mkdir -p "$app_path/Contents/MacOS" "$app_path/Contents/Resources"
cp "$bin_path/MultiOutputControl" "$app_path/Contents/MacOS/MultiOutputControl"
cp Resources/Info.plist "$app_path/Contents/Info.plist"
cp Resources/AppIcon.icns "$app_path/Contents/Resources/AppIcon.icns"
# Strip metadata only from this generated bundle before local signing.
xattr -cr "$app_path"
sign_identity="${MULTI_OUTPUT_SIGN_IDENTITY:-}"
if [[ -z "$sign_identity" ]]; then
    sign_identity="$(security find-identity -v -p codesigning | sed -n 's/.*"\(Apple Development:.*\)"/\1/p' | head -n 1)"
fi
codesign --force --sign "${sign_identity:--}" "$app_path"
codesign --verify --strict --verbose=2 "$app_path"
print -r -- "$app_path"
