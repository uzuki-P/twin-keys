# Twin Keys

Twin Keys is a split on-screen keyboard for Windows handhelds such as the ROG Ally. Drag each half within thumb reach, keep the center of the screen clear, and type into the app that has focus.

![Twin Keys with sculpted 3D mechanical keycaps in Monochrome theme, showing separate left and right panels, each with a Raw toggle, drag grip and hide button](docs/twin-keys.png)

**[Download for Windows (x64)](https://github.com/uzuki-P/twin-keys/releases/latest/download/TwinKeys-Setup.exe)** · [All releases](https://github.com/uzuki-P/twin-keys/releases) · [SHA-256 checksums](https://github.com/uzuki-P/twin-keys/releases/latest/download/SHA256SUMS) · [CI builds](https://github.com/uzuki-P/twin-keys/actions/workflows/windows-exe.yml) · [Build from source](#build-on-windows)

## Install and start typing

Download the latest [Windows x64 installer (`TwinKeys-Setup.exe`)](https://github.com/uzuki-P/twin-keys/releases/latest/download/TwinKeys-Setup.exe) and its [SHA-256 checksum](https://github.com/uzuki-P/twin-keys/releases/latest/download/SHA256SUMS) from [GitHub Releases](https://github.com/uzuki-P/twin-keys/releases) (or grab a recent CI artifact from [GitHub Actions](https://github.com/uzuki-P/twin-keys/actions/workflows/windows-exe.yml)). The installer is unsigned.

1. Run the installer and open **Twin Keys** from the Start menu.
2. Click a text field in another app, then tap the on-screen keys. Drag the colored grip above either panel to move that half independently.
3. Press **Ctrl + Alt + Shift + K** or click the tray icon to hide or show both panels. The keyboard icon on either panel also hides them.
4. Open **Settings** on either half to adjust the keyboard. You can keep typing while you preview changes. Choose **Done** to return the panels to their saved positions.

To quit, choose **Exit Twin Keys** in Settings or the tray menu.

## Customize your layout

Open **Settings → Layouts**. Choose **New** to copy the current layout, or tap the pencil beside a saved layout to edit it. Changes stay in the editor until you choose **Save**. Use the back arrow to discard them.

| To do this | In the editor |
| --- | --- |
| Swap two keys | Drag one key onto another, even across panels. Their widths move with them. A red outline means the swap won't fit. |
| Change a key | Tap the key, choose **Replace**, then pick a new label. Candidates show **Duplicate** when already used elsewhere and **Missing** when absent from the layout. The slot keeps its width. |
| Add or remove a key | Tap a key and choose **Insert** to add one after it, or use the trash icon to remove it. |
| Resize a key | Tap it and drag the grip toward the center of the screen to widen it, or toward the outer edge to narrow it. You can also use **Width**. |
| Restore automatic sizing | Tap the reset arrow next to **Width**. Auto keys share the remaining space in proportion to their usual widths. |

![Layout editor with right Shift selected, its resize grip visible, and a replacement palette showing Duplicate and Missing indicators](docs/layout-editor.png)

### Resize several keys together

For example, to give both Shift keys the same width, turn on **Select**, then tap the left and right Shift keys. Drag either selected grip or move **Width** to **2.25U**. The preview updates on both sides. Tap **Clear** to deselect the keys or turn off **Select** to resume swapping and replacing keys.

![Both Shift keys highlighted across the split keyboard with Select enabled and Width set to 2.25U](docs/multi-select.png)

One unit (1U) equals the key height when **Keyboard width** is **Auto**, or the shared horizontal unit scale when a fixed width is set. Fixed widths range from **0.75U to 3U** in **0.25U** steps. The widest available setting depends on how much room is left in every selected row. Auto keys can be wider than 3U.

Each panel has five rows. Every row needs at least one key and holds up to seven on the left or nine on the right. Choose **Standard** to switch back to the built-in keyboard without deleting your custom layouts.

### Share a layout

In **Settings → Layouts**, select a layout and choose **Export**. The JSON file contains its name, key positions and widths. **Import** adds a separate copy. Your shortcut, startup and feedback preferences stay on your device.

## Typing and shortcuts

**Raw** beside Settings controls how both panels handle modifiers. Twin Keys remembers your choice. Beside **Raw**, quick-action buttons open Windows **Clipboard** (`Win + V`) and the Windows **Emoji** picker (`Win + .`) with a single tap.

- **Raw off (default)** lets you tap a modifier for the next key. For example, tap Ctrl and then C to copy. You can also hold a modifier while tapping another key. Tap Win twice to open Start.
- **Raw on** sends Ctrl, Shift, Alt and Win to Windows as soon as you touch them. Hold Ctrl while clicking files in another app to select multiple items. Lift your finger to release it.

Turning Raw off, hiding the keyboard or opening Settings releases held modifiers. **Fn** stays local to Twin Keys.

| Press | Result |
| --- | --- |
| Fn + 1 through 0 | F1 through F10 |
| Fn + minus or equals | F11 or F12 |
| Fn + ← or → | Home or End |
| Fn + ↑ or ↓ | Page Up or Page Down |
| Fn + Del or Backspace | Insert or Print Screen |
| Fn + V or . | Clipboard (`Win + V`) or Emoji (`Win + .`) |

Key labels follow a US layout. Windows uses your active input language. Elevated apps and games that require hardware input may ignore simulated keystrokes.

## Themes and key sounds

Choose from the default **Flat** theme (which follows Auto, Light, and Dark appearance) or five sculpted 3D mechanical keyboard themes in **Settings → Keyboard theme**: **Neon**, **Pastel**, **Retro**, **Monochrome**, and **Gaming**. Each 3D theme styles both keyboard decks and keycaps with its own materials, bevels, accents, and press feedback while keeping labels readable.

![Twin Keys 3D keyboard themes: Neon, Pastel, Retro, Monochrome, and Gaming](docs/themes.png)

When **Key sound** is enabled, choose from 12 smooth mechanical switch profiles (each with its sound characteristic shown in Settings): **Classic**, **Holy Panda**, **Ink Black**, **Alpaca**, **NK Cream**, **Topre**, **Leobog Reaper**, **Creamy**, **Cream Travel**, **Oreo**, **Pop**, and **Soft**. Switch sound samples are adapted from [thock-soundpacks](https://github.com/kamillobinski/thock-soundpacks), [MechSim](https://github.com/cjlangan/MechSim), and [Klicky](https://github.com/Muneer320/klicky) (MIT License). Selecting a profile plays an immediate preview, and the Windows audio engine mixes up to 8 overlapping voices with subtle per-press pitch and volume variation so fast typing never cuts off.

![Dark mode Settings scrolled to Sound profile showing all 12 selectable mechanical switch profiles, sound characteristic caption, and volume control](docs/settings-sound.png)

## Settings

![Dark mode showing Keyboard theme, opacity, key size, padding and maximum width controls above both 3D keyboard panels](docs/settings.png)

Settings are organized into grouped cards (**Appearance**, **Size & Typing**, **Feedback**, and **System**) with a collapsible **Fine-tune width, padding & repeat** drawer that shows a live summary when closed.

| Setting | What you can change |
| --- | --- |
| Appearance | Choose Auto, Light or Dark. Adjust opacity and turn off character popups for sensitive input. |
| Keyboard theme | Switch between the default **Flat** keyboard and five 3D keycap boards (**Neon**, **Pastel**, **Retro**, **Monochrome**, and **Gaming**). |
| Key size / Key height | Scale the whole keyboard when **Keyboard width** is **Auto**. Switches to **Key height** whenever a fixed Keyboard width is active. Use **Layouts** for individual key widths. |
| Keyboard width & 1U scale | Inside **Fine-tune width, padding & repeat**, set an exact **1U key width** in pixels (or leave **Auto** to match key height), adjust key padding, and set **Left** and **Right** panel widths independently via presets (**Auto**, or **360** to **600 px**) or by dragging the blue handle on either panel's inner edge while in Settings. Fixed-width keys (such as 1.25U) stay locked to the exact 1U pixel size on both sides, while Auto keys fill the remaining width of each panel. |
| Hold delay and repeat | Inside **Fine-tune width, padding & repeat**, set how long to hold a key before it repeats and the time between repeats. |
| Feedback | Toggle key popups, pick from 12 mechanical switch sound profiles (with sound characteristics and live preview), adjust key sound volume, and set vibration strength independently. Vibration uses the first XInput controller. |
| Show or hide | Choose a letter and two to four modifiers from Ctrl, Alt, Shift and Win, or disable the shortcut. If another app takes the shortcut, close it and choose **Retry**. |
| Startup | Enable **Start with Windows** to launch at sign-in. Enable **Start minimized to tray** to keep the keyboard hidden until you need it. |

Twin Keys adapts to changes in the primary display's work area and Windows scaling. Preferences are stored in `%LOCALAPPDATA%\TwinKeys`.

**At 0% opacity, the keys still accept taps.** The gap between the panels stays clickable. To restore visibility, right-click the tray icon, choose **Show settings** and raise **Opacity**.

## Build on Windows

Install Flutter 3.38.10, Visual Studio with the **Desktop development with C++** workload, and [just](https://github.com/casey/just). Install [NSIS 3](https://nsis.sourceforge.io/) to package the installer.

From the repository root, run these commands in PowerShell.

```powershell
flutter pub get --enforce-lockfile
just check
just dev
```

After closing the app, run `just build-exe` to create the Windows x64 installer in `_apk/`. For an unpackaged build, run `flutter build windows --release`.

## GitHub builds and releases

The [Windows workflow](.github/workflows/windows-exe.yml) runs analysis and tests, builds the app and packages the installer. It skips documentation-only pushes to `main` and documentation-only pull requests. You can also run it manually.

To publish a release, update the version in [pubspec.yaml](pubspec.yaml), commit it and push a matching tag without the build number. For example, `0.1.28+28` uses `v0.1.28`. A successful tag build publishes `TwinKeys-Setup.exe` and `SHA256SUMS` to GitHub Releases.

## License

[GNU General Public License v3.0](LICENSE) (GPL-3.0-only).

Mechanical switch sound samples are adapted from [thock-soundpacks](https://github.com/kamillobinski/thock-soundpacks), [MechSim](https://github.com/cjlangan/MechSim), and [Klicky](https://github.com/Muneer320/klicky) (all MIT License).
