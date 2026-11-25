# Reno Mission Control

[Architecture](docs/architecture.md) · The working iPhone baseline is tagged `v0.1`. Development for the next milestone is on branch `v0.2`.

Reno v0 is a native SwiftUI app for iPhone running iOS 16 or later. Open the app, choose four ratings, and save a timestamped check-in. Tap the clock in the top-right corner to open History.

## Run in the iPhone simulator

1. Install and open Xcode 15 or later. If Xcode asks for an iOS simulator runtime, install it.
2. Open `RenoMissionControl.xcodeproj` and select the **RenoMissionControl** scheme.
3. Choose an iPhone simulator from the run destination menu and press **⌘R**. Simulator builds require no Apple Account or signing team.

## Install on your iPhone

1. Open **Xcode → Settings → Apple Accounts** and add your Apple Account. Some versions of Xcode label this pane **Accounts**.
2. In the project, select the **RenoMissionControl** target and open **Signing & Capabilities**. Keep **Automatically manage signing** enabled and choose your team. An Apple Personal Team works for personal testing. If signing reports that the bundle identifier is already taken, enter a unique one, such as `com.yourname.renomissioncontrol`.
3. Connect and unlock your iPhone. Tap **Trust** if prompted, then select the iPhone as the run destination. If Xcode asks for Developer Mode, enable it under **Settings → Privacy & Security → Developer Mode** on the phone, then restart and confirm.
4. Press **⌘R** in Xcode. For a free Personal Team, the signing profile expires after seven days. Run again from Xcode to refresh it.

[Apple’s Xcode run guide](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices) · [Developer Mode](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device) · [Apple Personal Team requirements](https://developer.apple.com/help/account/basics/about-your-developer-account)

## Do a voice check-in

1. Tap **Start Voice Check-in** on the check-in screen. Allow Speech Recognition and Microphone access when iOS asks.
2. Reno reads the four questions aloud, one at a time. After each prompt, say one whole number from zero to ten. Reno fills in the rating and moves to the next question.
3. Review or change the four ratings, add a note if you want, and tap **Save Check-in**.

Voice check-in uses spoken English prompts and on-device English speech recognition. Reno keeps the resulting scores and stores no audio. If Reno can’t understand an answer, it asks again once. You can stop at any point and finish with the manual fields. The app stops the voice session when it goes into the background.

## Dictate a note

Tap the optional note field, tap the microphone on the iPhone’s onscreen keyboard, and speak. Review or edit the text before saving. If the microphone is missing, check **Settings → General → Keyboard → Enable Dictation**. Typing and leaving the note blank both work with Dictation off.

The iPhone keyboard handles Dictation for notes independently of Reno’s voice check-in. [Apple’s Dictation guide](https://support.apple.com/en-euro/guide/iphone/iph2c0651d2/ios)

## What v0 includes

- A manual check-in with mood, energy, mental clarity, and anxiety. Each rating starts blank and accepts whole numbers from 0 to 10, with the scale anchors from the brief.
- A voice check-in that asks the four questions aloud and fills in the same ratings.
- Optional editable notes and save confirmation. A failed save keeps the draft intact.
- Timestamped check-ins in the app’s local Application Support directory. Writes are atomic. If existing history can’t be read, Reno offers a retry and blocks saving to protect the file.
- History in most-recently-saved order with timestamps, ratings, and notes. Deleting the app removes its local data.
- Opt-in hourly iPhone reminders during a daily window you choose.

Deferred from v0 are snooze, saved voice recordings, adaptive questions, charts and coaching, backend or sync, Apple Watch, HealthKit, calendar integration, and phone locking.

## Hourly reminders on iPhone

1. Tap the bell on the check-in screen. Pick **First reminder** and **Stop after** to the minute. The defaults are **9 AM** and **9 PM**.
2. Tap **Turn On Reminders** and allow notifications when iOS asks. If you previously declined, use **Open Notification Settings** to change permission.
3. Reminders repeat every day, starting at the first time and repeating every hour through the cutoff. A schedule from 9:05 AM through noon sends reminders at 9:05, 10:05, and 11:05. Choose the same time for one reminder per day, or an earlier cutoff for an overnight schedule. Reno displays the next scheduled reminder below the controls.
4. Use **Update Schedule** to apply edits or **Turn Off Reminders** to cancel future Reno reminders.

To check delivery, choose the next minute for both times and save the schedule before that minute starts. Check that Reno shows the expected next reminder, then lock the iPhone. Tap the notification when it arrives to open Reno. If you only wanted a test, turn reminders off afterward. iOS notification settings control delivery. [Apple’s local notifications guide](https://developer.apple.com/documentation/usernotifications/scheduling-a-notification-locally-from-your-app)

## First-run check

1. Open History before saving anything and confirm it shows “No check-ins yet.”
2. Select all four ratings, including a 0 and a 10. Add a short note and save. Confirm you see a save message and the fields clear.
3. Save a second check-in with different ratings and an empty note. Confirm History shows both timestamps and the newest save first.
4. Stop the app and relaunch it. Confirm both check-ins are still in History.
5. On an iPhone with Dictation enabled, dictate a note, edit the text, and save it. Confirm the final text appears in History.
6. Start a voice check-in and answer all four questions aloud. Confirm the scores appear in the matching fields and you can change them before saving.

Reno builds with Xcode 27.2. Spoken prompts, microphone recognition, and locked-screen notification delivery need a hands-on check on iPhone.

Product context comes from the [Reno product brief](https://docs.google.com/document/d/1XI788N2FMVwEHqvuz36D_9mh6QawJh_F3MJeffVK2To/edit?usp=drivesdk) and [Reno Space](https://chatgpt.com/space/page_6b049e29449881919f57137599eea667).

## v0.2 reminder choices

Enable **Prompt for a response** on the bell screen and save the schedule. While Reno is open, choose Check In, Snooze 10 Minutes, or Skip in the alert. In other apps or on the Lock Screen, touch and hold the notification to reveal those choices. Tapping the notification opens the check-in. Snooze schedules one follow-up and Skip dismisses this occurrence. iOS controls banners and unlocking. To keep banners visible longer, choose Persistent under Reno’s notification settings.
