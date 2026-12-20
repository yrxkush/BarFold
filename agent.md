# Working on BarFold

Read the [README](README.md) for the user experience and [to-do.md](to-do.md) for the eight planned features. Treat planned work as future scope. Implement the specific task the owner requests.

## Product context

BarFold 1.0 is a local SwiftUI prototype for Apple silicon and macOS Golden Gate 27.3.x. It started with Raycast and Wispr Flow users who wanted to keep their existing permissions while removing a persistent white menu bar icon.

Keep three cases distinct in both code and copy.

| Case | Owner of the setting |
| --- | --- |
| Numbered Live Activity | macOS per-app Live Activity controls. BarFold 1.0 leaves them alone. |
| White fallback icon | A single shared system item. This is the only target of 1.0. |
| An app’s own status item | macOS Menu Bar Controls or the app itself. Management is planned separately. |

The shared icon can indicate elevated access by multiple apps. Explain that consequence before a change. Preserve the user’s ability to review permissions and restore the prior state.

## Start here

1. Check `git status --short --branch` and read the current diff. Preserve unrelated work.
2. Follow the operation from `Control.run` in [Panel.swift](Sources/Panel.swift) to `Visibility` in [Visibility.swift](Sources/Visibility.swift), then the `SettingsIO` and `UndoStore` implementations in [Store.swift](Sources/Store.swift).
3. Review [BarFold.swift](Sources/BarFold.swift) before changing window, quit, login or wake behaviour. Closing the only window currently quits the app. A delayed wake callback can race with Restore.
4. Reproduce the issue with synthetic data. Keep changes small and add a regression check alongside the fix.

## Safety and data integrity

- Opening the app, previewing, cancelling or rejecting a folder must leave live preferences untouched. Only change the user-selected state. Keep automatic behaviour optional and clearly visible.
- Preserve the version check for writes. It currently blocks Restore after an OS upgrade, which is the first roadmap item. A recovery path must validate the layout independently. Never remove the check just to make an unsupported OS pass.
- Reject invalid folder selections, symbolic-link file substitutions, unsupported types and ambiguous target records. A denied read cannot be interpreted as an empty menu bar.
- Preserve the difference between an absent setting, an explicit true value and an explicit false value. Keep unknown fields and unrelated entries, including their order.
- Save and verify the first undo snapshot before any change. Reapply must never replace it. Preserve compatibility with `original-v1.json` and test migration before changing its schema.
- Read the latest list before editing. Abort on a concurrent change. Preserve later user edits during restore. A read-compare-write sequence can still race, so avoid claims of atomicity.
- Verify each write. On failure, attempt rollback and keep a recoverable backup if rollback or restore fails. Remove the backup only after the corresponding recovery is verified.
- Treat the preview, stored preference and real on-screen visibility as separate facts. Show uncertainty when the result cannot be observed.
- Never run Hide, Reapply or Restore on someone’s actual desktop as part of an automated test. Use an authorised test Mac or disposable account for manual validation.

## Security and privacy

- Keep the current operation scoped to the selected Control Center preferences folder and the intended visibility settings. Preserve the folder picker and cancellation path. Avoid broad access requests or persistent access beyond the user’s choice.
- Do not disable Gatekeeper, System Integrity Protection or privacy controls. Do not request administrator credentials, Full Disk Access, Accessibility access or screen capture to work around a failed test or picker.
- Never change app authorisations, microphone or camera indicators, screen recording indicators, or unrelated system services. Do not terminate macOS processes to refresh the UI.
- Keep normal use local. Do not collect keystrokes, screenshots, installed-app inventories or raw preference dumps. Use fabricated examples for issues, test fixtures and documentation.
- Never commit personal backups, real preference files, signing identities, API tokens, notarization credentials, keychains or update keys. Prefer a Keychain reference or a protected CI secret for release signing.
- Review new dependencies, helper processes and network requests before adding them. Document the purpose, permissions, shutdown behaviour and failure handling. An updater must verify authenticity before installing anything.

## Build and test

Run from the repository root on a Mac with a compatible SDK.

```sh
./test.sh
./build.sh
codesign --verify --strict --verbose=2 build/BarFold.app
git diff --check
```

[Checks.swift](Tests/Checks.swift) uses an in-memory settings adapter. [Preferences.swift](Tests/Preferences.swift) exercises a disposable preferences domain. Keep both independent of the production adapter. If a sandbox blocks the temporary domain, report the blocked test and use an authorised local macOS environment. Never point the test at real settings.

For changes to the app’s behaviour, test cancel, denied access, malformed data, repeated Hide, concurrent changes, restore after relaunch, and failed restore followed by retry. For lifecycle work, also check sleep and wake, unlock, restart and multiple displays. Verify that other icons and Live Activities, keyboard shortcuts and dictation still work.

## Handoff and release

Keep the README aligned with observed behaviour. Update the relevant roadmap item only when its acceptance checks pass. Report the OS, SDK and tests used, manual checks still needed and any new access requested.

The local build uses ad hoc signing. A clean local signature check does not establish notarization. Keep release signing separate from local builds. Do not publish a release, change repository visibility, upload credentials or contact testers without explicit owner approval.
