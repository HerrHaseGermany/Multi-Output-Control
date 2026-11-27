# Application icon

Created and edited using the built-in Imagegen tool on 2026-11-27. The user approved the final scattered composition.

The final design shows exactly three side-view operating-system volume speaker glyphs with sound waves. They have different sizes, loose spacing and slight rotations, forming an asymmetric cluster on a dark petrol-blue tile.

- Source: `Resources/AppIcon-source.png`, preserving alpha.
- macOS sizes: `Resources/AppIcon.iconset/` (16 through 1024 pixels).
- Bundle asset: `Resources/AppIcon.icns`.
- `CFBundleIconFile` points to `AppIcon`; the build script copies the ICNS before signing.
- Mechanical resizing uses macOS `sips`; packaging uses `iconutil`.

## Final edit prompt

Edit this macOS app icon. Keep the petrol-blue rounded square, transparent outside margin, flat white OS volume-speaker glyph design with sound waves, and exactly THREE different-sized symbols. The user explicitly rejects a row, a line, and a diagonal. RECOMPOSE INTO A PLAYFUL SCATTERED ASYMMETRIC CLUSTER. Three glyphs casually tossed onto the tile, at visibly different angles and heights, with no aligned centers or baselines and no regular spacing. One medium speaker in the upper-left quadrant, rotated about 18 degrees counterclockwise; one small speaker near the upper-right, rotated about 23 degrees clockwise; one larger speaker below them, slightly right of center, rotated about 12 degrees clockwise. Arrange like three loosely scattered objects, NOT a neat geometric diagram, NOT an orderly triangle, NOT an ascending progression. Give the composition lively visual tension while remaining balanced. The symbols should collectively fill the central 75 percent of the tile with clear space between them, each complete glyph including sound waves clearly visible. Distinct sizes roughly 0.5 : 0.75 : 1.0. Each speaker retains the familiar side-view sound horn and TWO sound-wave arcs, not physical cabinets. Clean bold white glyphs, minimal native utility icon aesthetic, no extra objects, no slider, no text, no shadows, no mockup. Preserve actual transparent outer area.

## Integration verification

The 64-pixel rendition was visually inspected. Release build and strict signature verification passed. The installed bundle at `~/Applications/Multi Output Control.app` contains an ICNS matching the project asset's SHA-256 hash, and the installed executable is running. Bundle ID and development signing identity were retained. Actual Finder icon display was not inspected through UI automation.
