# Twin Keys

A split touchscreen keyboard for Windows handhelds like the ROG Ally. Move each half within thumb reach and keep the middle of your screen free. Tapping a key sends input to the app you’re using.

**[Download Twin Keys for Windows x64](https://github.com/uzuki-P/twin-keys/releases/latest/download/TwinKeys-Setup.exe)** · [Releases and checksums](https://github.com/uzuki-P/twin-keys/releases) · [Windows builds](https://github.com/uzuki-P/twin-keys/actions/workflows/windows-exe.yml)

The installer link becomes available with the first GitHub release.

![Twin Keys on Windows 11 with the two keyboard halves in the lower corners](docs/twin-keys.png)

## Get started

1. Run `TwinKeys-Setup.exe`, then launch Twin Keys from the Start menu. The installer is unsigned.
2. Focus a text field in another app and tap the keys. Drag the colored grip above each half to reposition it.
3. Press **Ctrl + Alt + Shift + K** or click the tray icon to hide or show the keyboard.
4. Open **Settings** on either half. The panels dock below the settings window so you can type while adjusting them. Select **Done** to save and restore their positions. To quit, choose **Exit Twin Keys** in Settings or the tray menu.

## Make it fit your handheld

| Setting | What you can change |
| --- | --- |
| Layout | Adjust key size and padding. Set individual key widths in **Layouts**. |
| Appearance | Choose Light, Dark, or Auto. Preview opacity over the desktop and turn off character popups for sensitive input. |
| Key repeat | Set how long to hold a key before it repeats and the interval between repeats. |
| Feedback | Adjust key sound volume and vibration strength independently. Vibration uses the first XInput controller. |
| Show or hide | Pick a letter and two to four modifiers from Ctrl, Alt, Shift, and Win. You can also disable the shortcut. |
| Startup | Enable **Start with Windows** to launch at sign-in. Enable **Start minimized to tray** to keep the keyboard hidden until you need it. |

![Dark theme with live key size, padding, opacity, and repeat controls above the keyboard](docs/settings.png)

Twin Keys fits the primary display’s work area and adapts when Windows scaling changes. At **0% opacity**, both panels still accept taps. The gap between them stays clickable. Use the shortcut or right-click the tray icon and choose **Show settings** to raise the opacity.

## Modifier keys

Tap **Raw** beside Settings on either panel. The toggle controls both halves and remembers your choice.

- **Off (default)** keeps the usual behavior. Tap a modifier for the next key or hold it while tapping another key on the keyboard.
- **On** sends Ctrl, Shift, Alt and Win to Windows as soon as you press them and releases them when you lift your finger. You can hold Ctrl while clicking in another app without pressing a letter.

Turning Raw off, hiding the keyboard or opening Settings releases held modifiers. Fn stays local to Twin Keys.

## Custom layouts

1. Open **Settings → Layouts** and choose **New** to copy the selected layout.
2. Drag a key onto another key to swap their positions and widths, even across panels. A red outline means the widths won’t fit.
3. Tap a key and drag its grip toward the center of the screen to widen it, or adjust **Width** in 0.25U steps from 0.75U up to 3U, depending on space in the row. One unit equals the key height. Keys set to **Auto** share the remaining space in proportion to their usual widths, keeping the arrow cluster aligned when space permits.
4. To resize several keys, turn on **Select** and tap keys on either panel. Drag any selected grip or use **Width** to apply one size to the group. Turn off **Select** to edit one key again.
5. Choose a replacement, select **Insert** to add a key after it, or tap the trash icon to remove it.
6. Select **Save** to use the new layout. Pick **Standard** at any time to return to the built-in keyboard.

Each half has five rows. Each row needs at least one key and can hold up to seven keys on the left or nine on the right. Custom keys use the available letters, digits, symbols, modifiers, navigation keys and F1 through F12.

**Export** saves the selected layout as a JSON file. **Import** adds a separate copy and leaves existing layouts intact. Files contain the layout name, key rows and widths. Your Windows startup, shortcut and feedback settings stay on your device.

## Typing tips

- With Raw off, tap Win twice to open Start.
- Use **Fn** for F1 through F12, Home, End, Page Up, Page Down, Insert, and Print Screen.
- If another app takes your shortcut, close that app and choose **Retry**, or select another combination. Your saved shortcut survives the conflict.

Key labels follow a US layout. Windows uses your active input language. Elevated apps and games that require raw hardware input may ignore simulated keystrokes. Preferences are stored in `%LOCALAPPDATA%\TwinKeys`.

## Build on Windows

Use Flutter 3.38.10 with Visual Studio’s **Desktop development with C++** workload. Install [just](https://github.com/casey/just) and [NSIS 3](https://nsis.sourceforge.io/) to use the packaging recipe.

```powershell
flutter pub get --enforce-lockfile
just check
just dev
```

After closing the app, run `just build-exe` to create the Windows x64 installer in `_apk/`. For an unpackaged build, run `flutter build windows --release`.

## GitHub builds and releases

The [Windows workflow](.github/workflows/windows-exe.yml) runs analysis and tests, builds the app, and packages the installer. Pull requests and pushes to `main` skip documentation-only changes. You can also run the workflow manually. Build artifacts are retained for seven days.

The Linux `just build-exe` helper increments the version in [pubspec.yaml](pubspec.yaml) automatically. For a Windows-only release, update it manually. Commit the resulting version and push a matching tag without the build number. For example, `0.1.17+17` uses `v0.1.17`. A successful tag build publishes `TwinKeys-Setup.exe` and `SHA256SUMS` to GitHub Releases.

## License

Twin Keys is licensed under the [GNU General Public License v3.0](LICENSE) (GPL-3.0-only).
