# Pill Player

A very small audio player for the Mac that plays MP3, WAV and MIDI. The app is
called Mini Player.

## Features

- A small floating window that stays on top, and shrinks to a pill
- Waveform that also seeks
- Previous, next, repeat and volume
- Playback speed: 0.5x, 1x, 1.5x and 2x, without changing the pitch
- Choose the instrument for MIDI files
- Six themes

## Build

You need macOS 14 or later and Swift (the Xcode Command Line Tools are enough).

```sh
sh build.sh
open build/MiniPlayer.app
```

The app is signed for local use only.

To run the tests:

```sh
swift run PlayerCoreTests
```

## License

[MIT](LICENSE)
