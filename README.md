<div align="center">
  <img src="docs/logo.png" alt="DropBar logo" width="80">
  <h1>DropBar</h1>
  <p>A lightweight native macOS menu bar utility inspired by ShareX, supporting <code>.sxcu</code> custom uploader/URL-shortener configurations (such as <a href="https://zipline.diced.sh/">Zipline</a>), optional <a href="https://github.com/lucko/paste">lucko/paste</a> code uploads, screenshots, screen recordings, GIFs, and color picking.</p>
</div>

## Features

- Screenshots (area, window, full screen) and recordings (area, window, full screen) as MP4 or GIF
- System audio recording and optional microphone recording/mixing (macOS 15+)
- File uploads and URL shortening with `.sxcu` configs
- Optional code file uploads to a [pastes.dev](https://github.com/lucko/paste)-compatible instance
- Color picker that copies `#RRGGBB`
- Language options: English or Dutch

## Build

Requires macOS 14+ and a Swift 6 toolchain.

```bash
bash Scripts/bundle.sh
open dist/DropBar.app
```

Set `CODESIGN_IDENTITY` to keep permissions across rebuilds.

## Usage

Import your .sxcu files via Settings, then pick an uploader and shortener in the menu. You can also optionally configure a [pastes.dev](https://github.com/lucko/paste) destination in Settings for uploading code files.
Capturing requires Screen Recording permission.

## Limitations

- MaMain display only; microphone recording requires macOS 15+
- GIFs are limited to 60 seconds
- Uploads use `MultipartFormData`, shortening uses `JSON`; only part of the `.sxcu` syntax is supported
- Configs, including tokens, are stored as plain text in `~/Library/Application Support/DropBar`
- System dialogs and system error text follow the macOS language

## AI Disclosure

This project is being built with AI assistance for architecture planning, code generation, and debugging. All code and configurations should be reviewed and tested by you before use in your own environment.

## License

MIT
