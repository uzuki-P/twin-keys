# Twin Keys

Twin Keys is a Windows touchscreen keyboard for handheld PCs. Launch it, focus a text field, and tap the keys. Drag each colored grip to move that panel. The gap between panels stays available to other apps.

- Press **Ctrl + Alt + Shift + K** to hide or show the keyboard. In Settings, open **Show or hide**. Select at least two of Ctrl, Alt, Shift and Win, then tap a letter. You can also turn the shortcut off. The shortcut works while Twin Keys runs.
- Click the tray icon to toggle the keyboard. At 0% opacity, use the shortcut or right-click the tray icon and choose **Show settings** to restore visibility. At 0%, Windows passes taps through to the app underneath.
- Tap Shift, Ctrl, Alt, or Win before another key, or hold the modifier while tapping. Tap Win twice to open Start. Fn changes the number row to F1 through F12. Fn also exposes Home, End, Page Up, Page Down, Insert and Print Screen.
- The legends assume a US keyboard. Windows uses the active input language. Apps that require raw hardware input or run at higher privileges may ignore simulated keystrokes.
- Open either sliders button to adjust the key size, padding, uniform widths, feedback and repeat. Key size is capped to fit the primary work area. Vibration targets XInput controller 1.
- While Settings is open, the two panels dock below it. You can type to try changes. The keys preview opacity over the desktop while Settings stays opaque. Done restores your saved panel positions.
- Auto follows the Windows app theme. Choose Light or Dark to override it. Turn off Key popups to hide enlarged characters while typing sensitive text.
- Enable Key sound to adjust Volume. The slider controls Twin Keys only.
- Enable Controller vibration to reveal Strength. Releasing the slider plays a sample pulse.
- Select Done to save preferences under `%LOCALAPPDATA%\TwinKeys`. Exit from Settings or the tray menu.

## Development

Use Flutter with Dart 3.10.9 or later and the Windows desktop toolchain. Run `flutter pub get`, then `just check` for analysis and tests. Launch with `just dev` on Windows. Use `flutter build windows` for the release directory. The optional Linux recipe `just build-exe` uses a locally configured Windows KVM helper to bump the version and package an unsigned installer.
