# AdobeSave

A tiny macOS menu bar app that reminds you to press **⌘S** in Adobe apps.

[Download the latest DMG](https://github.com/Figedi/AdobeSave/releases/latest) · Apple Silicon · macOS 13 or later

## Why this exists

You open Photoshop to move a logo two pixels to the left.

Forty minutes later, you’ve redone the whole layout, tried six different fonts and moved the logo back to where it was. Photoshop quits unexpectedly.

Would you like to send a crash report?

I’d quite like my forty minutes back, actually.

Sometimes the recovery file opens. Sometimes it’s corrupt. And sometimes it’s a lovely little time capsule of what the design looked like before you fixed everything.

So I made a small droplet that lives in the menu bar and reminds me to save. I could, of course, just remember to press ⌘S. That was the previous system.

## How politely will it ask?

| Time unsaved | What happens |
| --- | --- |
| 10 min | A pair of eyes peeks out. You seem busy. |
| 20 min | The droplet leans a little farther out. Just checking. |
| 30 min | It lets go of the menu bar. There’s a frown now. |
| 60 min | It follows your cursor and starts putting its concerns in writing. |

Press **⌘S** and it might wink, bounce or give you a little smile before it gets sucked back into the menu bar. Apparently we’re both very proud of you.

The reminders are silent and clicks pass right through them. Reduce Motion keeps the droplet still. **AdobeSave never saves your work for you.** The smile means it saw the shortcut. Only your editor knows whether the save worked.

## Getting started

1. Quit any earlier copy. Open the DMG, drag **AdobeSave** into **Applications**, eject the disk image and launch the installed app.
2. Click the arrow and tray in the menu bar and open **Settings…** (⌘,). Choose the apps you want to watch. Acrobat and Reader are off by default. Lightroom and Lightroom Classic save edits automatically, so AdobeSave skips both.
3. Allow **Automation** for document checks in supported apps and **Accessibility** for window detection and ⌘S feedback. You can also use a simple timer without either permission.

### If macOS blocks the first launch

AdobeSave is locally signed and hasn’t been notarized by Apple. If macOS can’t verify the developer or check the app for malicious software, follow these steps only if you trust the download.

1. Try opening **AdobeSave** from **Applications** once, then dismiss the warning.
2. Open **System Settings → Privacy & Security** and scroll down to **Security**.
3. Click **Open Anyway** next to AdobeSave. Authenticate if prompted, then confirm **Open**.

If macOS says the app contains malware or will damage your computer, stop. [Apple’s guide to opening downloaded apps](https://support.apple.com/en-us/102445) explains the different warnings.

## How does it know?

Every 10 seconds, AdobeSave checks the selected running apps. Open the menu to see which method each editor supports.

- **Documents** checks open documents in Acrobat, Photoshop, Illustrator and InDesign via Automation. Support varies by version. Documents that share a name can share a timer if the editor provides no document IDs.
- **Visible windows** uses Accessibility to read the edited flag on each exposed window. Hidden tabs can be missed.
- **Timer only** counts from when AdobeSave first sees the editor, even with no document open. Pressing ⌘S in that editor resets the timer if Accessibility is enabled, even if you cancel the save. After saving from a menu, choose **I saved — reset timer**.

The oldest reported change in each editor sets the reminder level. In Documents and Visible windows modes, the editor has to report that the change cleared. Saving and immediately editing again between checks can look like one long edit. Timers include sleep and reset when AdobeSave quits.

To check detection, edit two documents and save one. In Documents mode the unsaved count should drop to one within 10 seconds. Save the other and it should clear. If your editor never reports changes, try turning off Automation to use window detection.

Pointer positions are sampled during animation and never recorded.

## Updates

Version 1.1 and later use Sparkle to check GitHub Releases for signed updates. Choose **Check for Updates…** or manage automatic checks in **Settings**. AdobeSave asks before installing an update. GitHub receives the update requests without any document information. Version 1.0 needs a one-time manual upgrade from the DMG.

## Build from source

Install the Xcode Command Line Tools, quit AdobeSave and run `make run`. Use `make test` to run the tests or `./build.sh` to test and build together. Every successful build signs and verifies the app and points `~/Applications/AdobeSave.app` at the latest build. Use an installed copy from the DMG to test updates.

Development builds made with `make`, `make run` or `./build.sh` include **Admin**. Want to meet the droplet without neglecting a document for an hour? Open **Admin** and pick a reminder. **Simulate ⌘S** plays the happy reaction without sending a keystroke. **Stop preview** ends the test. Previews leave your timers alone. During a preview, ⌘S in any app can trigger the reaction. The shortcut still reaches the foreground app.

Development builds live in `build/AdobeSave.app`. Both `make dmg` and `make release` compile a separate copy in `build/distribution/AdobeSave.app` without Admin.

Local builds use ad hoc signing by default. Override it with `make SIGNING_IDENTITY="Your identity"` or set `SIGNING_IDENTITY` in the ignored file `.signing.local.mk`. Changing identities or rebuilding an ad hoc app may require granting permissions again.

## Publish a new version

Run these commands from the project directory on the signing Mac. The first build downloads Sparkle 2.11.1 and verifies its SHA-256 checksum. Use the same Keychain signing identity and Sparkle key (account `local.figedi.AdobeSave`) across releases. Keep a secure backup of that key. The release tool compares the public key in Info.plist to the Keychain entry.

1. Quit AdobeSave. Increment both versions in Info.plist. For example, after 1.4 (build 5), run
   ```sh
   plutil -replace CFBundleShortVersionString -string 1.5 Info.plist
   plutil -replace CFBundleVersion -string 6 Info.plist
   ```
2. Run `make release` to test, build, sign the app and DMG, and generate and verify the signed feed in `build/releases/1.5/`. Mount the DMG and check it before publishing. Use a fresh release directory for each version.
3. Commit the release changes and push to `main`. Run `make publish` to publish the prepared DMG and feed together using GitHub CLI. Use `make publish NOTES=path/to/notes.md` for custom release notes.
4. Check the latest release URL and use **Check for Updates…** from an older installed Sparkle-enabled version.

The release tag must be new. Sparkle compares the numeric CFBundleVersion, so that number must increase on each release. Do not edit the signed appcast or change the DMG after signing. The `make clean` target removes local release artifacts and the downloaded Sparkle tools as well as other build intermediates.
