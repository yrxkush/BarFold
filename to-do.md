# BarFold roadmap

These eight items are planned work. The [README](README.md) describes what version 1.0 can do today. Keep each box open until its acceptance checks pass and the documentation matches the behaviour.

## Critical for distribution

- [ ] **1. Reliable restoration after macOS updates**

  **Current gap.** The 27.3.x guard blocks both Hide and Restore after a macOS upgrade.

  **Work.** Separate the compatibility checks for new edits and recovery. Keep versioned backups readable across app updates. Validate the new layout before restoring any value. Provide clear recovery instructions when the app cannot safely continue.

  **Acceptance.** Restore a 1.0 backup on each supported upgrade path. Preserve unrelated edits made after Hide. Simulate an unfamiliar layout, missing access and an interrupted write. On failure the original backup must remain available for retry.

- [ ] **2. Keep the icon hidden after restart, sleep and unlock**

  **Current gap.** Wake handling only works while the app is open and the folder was selected during that session.

  **Work.** Make reapplication an explicit user choice. Reconcile the saved preference on supported lifecycle events, use bounded retries and cancel pending work on Restore or opt-out. Coordinate restart handling with item 6.

  **Acceptance.** Test sleep, unlock, reboot and display changes with automatic behaviour both on and off. Check that the icon stays restored after undo, other menu items keep their state and a failed attempt never causes a retry loop.

- [ ] **3. Developer ID signing and notarization**

  **Current gap.** The build script signs locally with an ad hoc identity.

  **Work.** Keep the local build usable without a certificate. Add a separate release workflow with a stable bundle identifier, Developer ID Application signing, hardened runtime, secure timestamps, [Apple notarization](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) and ticket stapling. Keep credentials outside the repository.

  **Acceptance.** Verify the final bundle, ticket and Gatekeeper assessment. Test installation, first launch, upgrade and removal from a freshly downloaded package on a separate Mac. Require no security overrides.

## High priority for usability

- [ ] **4. Simplify first-time setup**

  **Work.** Start by identifying the numbered pill, shared white icon or ordinary app icon. Explain the shared warning and point users to the relevant built-in control first. Explain folder access before the picker opens and provide useful Cancel, Retry and Restore paths.

  **Acceptance.** A first-time user can identify the right icon, complete setup and reverse it without Terminal. Cancelling or selecting the wrong folder leaves the menu bar unchanged. Test keyboard navigation, VoiceOver and both appearance modes.

- [ ] **5. Detect actual icon visibility**

  **Current gap.** The preview is illustrative. Reading back a preference cannot confirm what the menu bar displays.

  **Work.** Separate saved preference, observed visibility and unknown status. Investigate a reliable, permission-minimising way to observe the result. When an observation is unavailable, explain how to check manually.

  **Acceptance.** Verify visible, hidden, unknown and preference-mismatch cases. Test multiple displays, full screen and an automatically hidden menu bar. A missing signal must never appear as confirmed success.

- [ ] **6. Optional launch at login**

  **Work.** Use a user-controlled macOS login item, disabled by default. Explain how launch at login interacts with reapplication and quitting. Honour changes made in System Settings.

  **Acceptance.** A fresh install registers nothing. Enabling works on the next login, disabling persists, and uninstall instructions cover removal. Launching must not silently enable automatic hiding or restore a revoked permission.

## Medium priority for later versions

- [ ] **7. Manage ordinary menu bar icons**

  **Work.** Keep app icons separate from the shared privacy indicator. Start with a shortcut or instructions for Menu Bar Controls. If direct management adds value, support explicit per-app choices and independent undo.

  **Acceptance.** Hide the Wispr Flow waveform while ChatGPT remains visible and dictation works. Restore Wispr Flow without changing the shared indicator or any unrelated icon. Exclude recording and other protected status indicators.

- [ ] **8. Automatic app updates**

  **Work.** After item 3, add a signed update channel, an opt-in schedule, a manual check, release notes and compatibility checks. Document network behaviour and protect update signing keys separately from the app.

  **Acceptance.** Verify a valid upgrade preserves settings and the original undo file. Reject altered, unsigned or incompatible releases. Test offline startup, interrupted downloads, a disabled updater and recovery after failure.

## Before a public beta

Run the automated checks and a separate manual pass on every advertised macOS version. Include a fresh account, a Mac with existing custom menu bar settings and an upgrade from the prototype. Record the build tested, any unexpected changes and the outcome of Restore. Stop distribution if a test loses a backup, modifies an unrelated setting or leaves the user without a recovery path.

Agree on distribution terms, support contact and privacy documentation with the owner before publication. Release approval is separate from merging code.
