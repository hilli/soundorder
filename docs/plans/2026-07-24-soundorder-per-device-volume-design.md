# SoundOrder Per-Device Volume Design

## Goal

Add persistent output volume preferences for each Core Audio device and ensure
the Settings window opens in front of other applications.

## Settings Activation

The menu-bar Settings action will open the SwiftUI Settings scene and then
activate the accessory application on the next main-queue turn. This keeps the
app menu-bar-only while bringing the Settings window above applications such as
Safari.

## Volume Capability

`CoreAudioDeviceService` will query
`kAudioHardwareServiceDeviceProperty_VirtualMainVolume` for each output device.
The device model will report:

- The current scalar volume when readable.
- Whether the property is writable.

Devices without a writable volume property are fixed-volume devices. The app
will not present a non-functional slider for them.

## Persistence and Application

Preferred output levels are stored by stable Core Audio device UID as scalar
values between `0.0` and `1.0`. Existing preferences migrate with an empty
volume map. When a writable device is first observed, its current hardware
level becomes the initial preference.

The saved level is applied when an output device becomes active:

- On app startup.
- After automatic device selection.
- After a manual output override.

Changing the saved level for a connected device writes it to Core Audio
immediately. Changing it for a disconnected device only updates persistence and
is applied after reconnection.

## User Interface

The Output priority list in Settings shows a slider and percentage for each
volume-capable device. Disconnected devices retain their saved slider value.
Fixed-volume devices show a `Fixed volume` label.

The menu-bar Output section shows the same slider for the active output device.
It updates the saved per-device level and hardware together. A fixed-volume
active device shows a concise fixed-volume label instead.

## Errors

Unsupported devices are represented as fixed-volume rather than errors.
Failures while writing a supported device are shown through the existing inline
error state and logged. A failed write does not claim success.

## Testing

Tests cover:

- Decoding preferences created before volume support.
- Seeding a new device preference from its current hardware volume.
- Applying the saved level when an output becomes active.
- Updating connected and disconnected device preferences.
- Unsupported devices.
- Failed volume writes.
