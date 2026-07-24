# SoundOrder Icon Design

## Concept

The SoundOrder icon uses a `Priority Routes` symbol: three ordered audio paths
converge into one output destination. The upper route is visually strongest,
the middle route is secondary, and the lower route is tertiary. Together they
communicate device ranking, automatic routing, and fallback behavior without
depending on text.

## Composition

The base is a macOS-style rounded square with a subtle dimensional highlight
and shadow. A teal-to-blue diagonal gradient provides the primary color field.

The foreground symbol uses white geometric strokes:

- Three route origins aligned vertically on the left.
- Progressively lighter or smaller route origins to imply priority.
- Curved paths that converge toward the right.
- A compact speaker/output destination with two restrained sound waves.

The symbol stays centered within a generous safe area so it remains legible at
16 and 32 points. Fine detail, numbers, labels, and thin lines are avoided.

## Palette

- Teal highlight: `#25D0C5`
- Mid blue: `#148FCB`
- Deep blue: `#1556A8`
- Foreground: white with slight transparency variation
- Shadow: deep navy with low opacity

## Deliverables

The repository will include:

- A maintainable vector source.
- A 1024-by-1024 master PNG.
- A complete macOS iconset at 16, 32, 128, 256, 512, and 1024 pixel variants.
- A compiled `SoundOrder.icns`.

The app bundle will declare the icon in `Info.plist`, and the build process will
copy it into `Contents/Resources`. The menu-bar symbol remains monochrome and
uses a simplified routing glyph suitable for template rendering.
