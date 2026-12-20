<p align="center">
  <img src="docs/BarFold.png" alt="BarFold app icon" width="96" height="96">
</p>

<h1 align="center">BarFold</h1>

<p align="center">
  Hide the white System &amp; App Protection Override icon on macOS.<br>
  <strong>Prototype 1.0 · Apple silicon · macOS Golden Gate 27.3.x</strong>
</p>

<p align="center">
  <a href="#build-and-run">Build and run</a> ·
  <a href="#first-use">First use</a> ·
  <a href="#restore-and-uninstall">Restore</a> ·
  <a href="to-do.md">Roadmap</a> ·
  <a href="agent.md">Agent guide</a>
</p>

## Why we built it

We use Raycast and Wispr Flow throughout the day. On macOS 27.3, the menu bar kept showing a numbered Live Activity for apps we had already approved. Turning off Live Activity for each app removed the count but left a white icon behind.

We wanted to keep our shortcuts and dictation working, leave other Live Activities alone and have a way to undo the change. BarFold is a small SwiftUI app for that last white icon.

> [!WARNING]
> **The icon is shared.** Hiding it removes a visual reminder for every app that uses this indicator. Review [which apps have access to your Mac](https://support.apple.com/en-us/149699) before continuing. BarFold leaves their permissions in place.
>
> **Restore before upgrading macOS or deleting BarFold.** This prototype uses undocumented preferences. Its 27.3.x version check also applies to Restore.

## Which icon do you see?

| What you see | What to do |
| --- | --- |
| A dark pill with a blue symbol and a number | Use the per-app **Live Activity** switch in System Settings. A new app can trigger the pill again. |
| A white stack with a pointer after the pill disappears | This is the icon BarFold targets. Try the built-in Menu Bar Controls first if your Mac lists it there. |
| An app’s own icon, such as the Wispr Flow waveform | Go to **System Settings → Menu Bar → Menu Bar Controls** and turn off that app’s entry. You can leave ChatGPT and other entries enabled. |

BarFold 1.0 does not manage ordinary app icons, microphone or camera indicators, or screen recording notices.

## Build and run

Use an Apple silicon Mac running **macOS 27.3.x**. You need Git and Apple's Command Line Tools or Xcode with the macOS 27.3 SDK. The prototype was built with Swift 6.4.4 in Swift 5 language mode. It has no third-party package dependencies.

If the command line tools are missing, run `xcode-select --install` and finish the installation. Check the selected toolchain with `xcrun swiftc --version` and `xcrun --sdk macosx --show-sdk-version`.

```sh
git clone https://github.com/yrxkush/BarFold.git
cd BarFold
./test.sh
./build.sh
open build/BarFold.app
```

If you already have a checkout, start with `./test.sh` in the repository root. If an extracted archive loses executable permissions, use `zsh test.sh` and `zsh build.sh`.

The build script generates the icon, compiles the app, applies an ad hoc signature and verifies the bundle. This is a local development build. It has no Developer ID signature or Apple notarization. Keep macOS security protections enabled.

## First use

1. In **System Settings → Privacy & Security → System & App Protection Override**, click **ⓘ** beside each trusted app whose alert you want to quiet. Turn off **Live Activity** only. Leave the main permission switch as you intended. You can skip this if the white icon is already visible.
2. Open BarFold. **With icon** and **Without icon** change an illustration. Opening the window or switching previews leaves your settings unchanged.
3. Choose **Hide icon**. In the folder picker, select Control Center’s **Preferences** folder. If needed, press **Shift–Command–G** and paste the path below.
4. Click **Allow and Hide**. macOS may ask about access to data from other apps. You can cancel. BarFold uses the folder to update the menu bar list.
5. Check the real menu bar. If the icon returns, choose **Reapply**. The optional **Reapply after wake while BarFold is open** setting lasts for the current session. Closing the window quits BarFold.

```text
~/Library/Group Containers/group.com.apple.controlcenter/Library/Preferences
```

The picker grants access to the folder. BarFold uses the Control Center preferences inside it. BarFold does not require Full Disk Access, Accessibility permission, administrator privileges or a password of its own.

## Restore and uninstall

1. Open BarFold and click **Restore**. If prompted, choose the same Preferences folder and **Allow and Restore**.
2. Wait for confirmation. Restore returns the icon to its original visibility preferences. macOS determines when it appears. Any Live Activity switches you changed manually stay as you set them.
3. To bring the numbered pill back, re-enable **Live Activity** for the apps you choose in System Settings.
4. After a successful restore, quit BarFold and remove the app bundle if desired. Quitting or deleting the bundle alone does not undo the change.

Keep this local undo file until Restore succeeds. A successful restore removes it automatically.

```text
~/Library/Application Support/BarFold/original-v1.json
```

## How it works

1. **Validate.** BarFold checks the OS version, the selected folder, the preferences file and the format of the menu bar list before applying changes.
2. **Save the original.** On the first hide, BarFold records the current user’s two visibility flags, the target entry’s original state and whether the list existed. Reapply retains that first snapshot.
3. **Change one item.** BarFold uses `CFPreferences` to update the account and current-host visibility preferences for `com.apple.accessibility.AXVisualSupportAgent`. It edits that item’s `isAllowed` value within Control Center’s `trackedApplications` list, preserving other entries. It checks for an intervening list edit before writing.
4. **Verify and recover.** BarFold reads the preferences back. If a hide fails, it attempts to roll back. Restore merges the saved values into the latest list so later changes to other icons can survive.

A successful readback confirms the settings were saved. BarFold cannot yet verify what macOS actually drew on screen. It runs locally, makes no network requests, installs no login helper and captures no keystrokes, audio or screen content.

## Troubleshooting

| Symptom | Next step |
| --- | --- |
| The blue pill returns | Check which app triggered it. Review that app before changing its Live Activity switch. |
| The icon returns after sleep or restart | Reopen BarFold and choose **Reapply**. Automatic reapplication after a restart is still planned. |
| The wake option is unavailable | Reapply once to select the folder in this session, then enable the wake option. |
| Folder access failed | Retry with the exact folder above. Do not grant broad disk access to work around a folder error. |
| The layout changed during a write | Finish rearranging the menu bar, then retry. If BarFold asks you to restore, do that first. |
| Restore fails or the OS is unsupported | Preserve the undo file. On 27.3.x, retry with folder access. On a newer system, stop and report the OS build and error. Avoid editing the preferences or bypassing the version check. |

## Development

Run `./test.sh` from the repository root. The 13 checks use simulated layouts and a disposable macOS preferences domain. They cover failed writes, concurrent edits, repeated hiding, malformed data and restore after relaunch. They leave live Control Center settings alone. A restrictive sandbox can block the disposable preferences test.

| File | Responsibility |
| --- | --- |
| [Sources/BarFold.swift](Sources/BarFold.swift) | App lifecycle, window and wake handling |
| [Sources/Panel.swift](Sources/Panel.swift) | SwiftUI controls, folder picker and status messages |
| [Sources/Visibility.swift](Sources/Visibility.swift) | Menu list parsing, scoped edits, verification and undo |
| [Sources/Store.swift](Sources/Store.swift) | Local backup, version checks and macOS preferences |
| [Tests/Checks.swift](Tests/Checks.swift) and [Tests/Preferences.swift](Tests/Preferences.swift) | Behaviour checks and temporary preference tests |
| [Tools/Icon.swift](Tools/Icon.swift) | App icon generation |
| [build.sh](build.sh) and [test.sh](test.sh) | Local build and test entry points |

For planned features, see [to-do.md](to-do.md). For safety rules and contributor context, see [agent.md](agent.md). If reporting a bug, include your macOS build, which icon you saw, and when it returned. Leave out personal screenshots, raw preference files and signing credentials.

## Background and acknowledgements

Apple explains the purpose of the indicator in its [developer announcement](https://developer.apple.com/news/?id=oqng0zjk). [9to5Mac](https://9to5mac.com/2026/12/19/hide-macos-27-3-menu-bar-indicator-disbar/) describes the difference between the Live Activity and the remaining icon. We cross-checked the preference format and its limitations against [Disbar](https://github.com/stuible/disbar). BarFold builds and runs independently.
