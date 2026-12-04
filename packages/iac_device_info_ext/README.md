# Device Info Extension for In-App Console

A Flutter plugin that adds device information display to the [in_app_console](https://pub.dev/packages/in_app_console) package. View hardware and system specs directly in your in-app console.

## What does it do?

This extension displays real-time device information including platform, OS version, device model, manufacturer, CPU architecture, and total RAM. Supports Android and iOS.

## Screenshot

<img src="https://raw.githubusercontent.com/mduccc/in_app_console/fd305f4687f6ca2033e940e2359556061eaed384/packages/iac_device_info_ext/screenshot/screenshot.png" width=35%> 

## Register the extension

```dart
InAppConsole.instance.registerExtension(
  IacDeviceInfoExtension(),
);
```

## Shared data

Implements `captureData()`, so other extensions (e.g. [iac_snapshot_ext](https://pub.dev/packages/iac_snapshot_ext)) can read:

| Key | Description |
| --- | --- |
| `platform`, `os_version`, `model`, `manufacturer`, `architecture`, `total_ram`, `additional_info` | Device information shown in the extension |
| `screen_resolution`, `pixel_ratio` | Screen resolution (physical and logical) and pixel ratio |
