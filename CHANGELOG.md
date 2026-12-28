# PixDeluxe Quick Look Changelog

## 1.1 (41) - 2026-12-28

- Migrated both Quick Look Preview and Thumbnail extensions to the shared `swiftlibIFF` 1.0.0 SwiftPM package, removing duplicate C decoder copies.
- Fixed per-scanline HAM hold reset, premultiplied transparent pixel RGB zeroing, CMAP-less grayscale IFF/PBM support, and odd-width PBM even-byte row padding via `swiftlibIFF` 1.0.0.
- Fixed documentation link and metadata text in `AboutView`.
- Updated Sparkle `UpdaterController` to `@MainActor` with live `canCheckForUpdates` state.
- Removed `agvtool` Launch PostActions from Xcode schemes and modernized universal (`arm64` + `x86_64`) packaging checks.

## 1.0 (40) - 2026-07-28

- Added Finder thumbnails for IFF, ILBM, LBM, and PBM images.
- Added macOS Sonoma 14 compatibility.
- Hardened IFF parsing against truncated files, oversized chunks, invalid palettes, and malformed ByteRun1 data.
- Added support for ILBM mask planes, HAM, EHB, transparency, and pixel-aspect scaling in the shared decoder.
- Restored the Sparkle package dependency so the host app builds again.
- Corrected the exported IFF file type and Quick Look extension registration metadata.
- Added sanitizer-backed decoder regression tests.
