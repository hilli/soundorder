# SoundOrder

SoundOrder is a native macOS menu-bar app that automatically selects sound
input and output devices from independent priority lists.

## Features

- Separate priorities for input and output devices.
- Automatic switching when devices connect or disconnect.
- Temporary manual overrides from the menu bar.
- Disabled devices hidden from normal selection.
- Disconnected devices retained in settings.
- Built-in devices used as the final fallback.
- Preferred volume saved and restored per output device.
- Fixed-volume outputs identified without non-functional sliders.
- Normal output and system-sounds output kept in sync.
- Optional Launch at Login support.

Per-application volume is not part of this MVP. It is documented as a future
Core Audio process-tap phase in
[`docs/plans/2026-07-24-soundorder-design.md`](docs/plans/2026-07-24-soundorder-design.md).

## Requirements

- macOS 26
- Xcode 26 or a compatible Swift 6.3 toolchain

## Build and run

```sh
make run
```

This creates an ad-hoc signed app at `build/SoundOrder.app` and opens it.
To install it for the current user:

```sh
make install
```

The installed app is placed in `~/Applications`.

## Use

1. Open Settings from the menu-bar panel.
2. Drag input and output devices into priority order.
3. Disable devices that should never be selected automatically.
4. Select a device in the menu for a temporary override.
5. Choose Resume Automatic Selection to return to priority-based switching.

The first launch records currently visible devices. Devices discovered later
are added above the built-in fallback.

## Development

```sh
make lint
make build
make test
make diagnose
make icon
```

`make diagnose` prints the Core Audio devices and current defaults without
changing them.

`make icon` regenerates the complete macOS iconset and `SoundOrder.icns` from
`Resources/AppIcon.svg`.
