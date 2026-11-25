# Reno architecture

The SwiftUI check-in screen collects four ratings and an optional note. VoiceCheckIn runs the spoken questionnaire and passes recognized scores back to the same editable fields. CheckInStore writes completed entries to Application Support, and HistoryView reads them through the shared store.

HourlyReminders manages local notification requests. ReminderSettingsView lets the user choose a daily window. Permission prompts and on-device testing are documented in the README.

Repository contents include source, shared Xcode settings and project documentation. Personal check-ins, recordings, signing credentials and per-user Xcode state belong outside Git.
