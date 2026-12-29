# IFFViewer (PixDeluxe Quick Look)

Native macOS Finder thumbnails and Spacebar Quick Look previews for Amiga IFF, ILBM, LBM, and PBM images.

[![Download Latest Release](https://img.shields.io/github/v/release/GINNOV/IFFViewer?label=Download%20Latest%20Release&style=for-the-badge&color=2ea043)](https://github.com/GINNOV/IFFViewer/releases/latest) [![Changelog](https://img.shields.io/badge/Changelog-What's%20New-0969da?style=for-the-badge)](CHANGELOG.md)

![IFFViewer Quick Look plugin](docs/screenshot.png)

## Install

Requires **macOS 14 or later**. Download the latest universal (Apple silicon & Intel) DMG from [Releases](https://github.com/GINNOV/IFFViewer/releases/latest), drag **IFFViewer.app** into **Applications**, and open it **once** to register the Quick Look extensions (you can quit it afterward). Select any `.iff`, `.ilbm`, `.lbm`, or `.pbm` file in Finder and press **Spacebar** to preview.

Because the app is not notarized with Apple, macOS may block the first launch — remove quarantine with `xattr -rc "/Applications/IFFViewer.app"` or drag it onto [Sentinel](https://github.com/alienator88/Sentinel) (**Unquarantine** only, not self-sign).

## Want to build or tweak the code yourself?

Give this to your coding agent to get IFFViewer built and running locally if you want to massage the code yourself:

```text
Clone https://github.com/GINNOV/IFFViewer, build IFFViewer.xcodeproj on macOS 14+ (it resolves swiftlibIFF via SwiftPM and builds both the Preview and Thumbnail Quick Look extensions), install IFFViewer.app to /Applications and launch it once to register the extensions, then let me know when it's ready to edit.
```

## Links & License

- [Amiga tools hub](https://ginnov.github.io/littlethings/amiga/index.html) · Powered by [swiftlibIFF](https://github.com/GINNOV/swiftlibIFF) · [CHANGELOG.md](CHANGELOG.md) · [Releases](https://github.com/GINNOV/IFFViewer/releases/latest) · [LICENSE](LICENSE)
