# Reno product and architecture

November 25, 2026. Implementation evidence is pinned to [main at 178fa8b][main]. The [product brief][brief] defines the voice-first observation → interpretation → action → learning loop. The native baseline delivers observation and reminders. The [feature backlog](feature-backlog.md) tracks the rest of the product intent and preserves proposal status. The [Space decision page][space] retains the original goals and open questions.

## Current data flow

- **Capture.** [CheckInView][form] collects four whole-number ratings and an optional editable note. Voice feeds the same fields. Save creates a record, clears the draft on success and displays an error on failure while leaving the draft in the form. The keyboard owns note Dictation.
- **Speech.** [VoiceCheckIn][voice] uses a system English voice and an en-US recognition request that requires on-device processing. Main currently asks four sequential questions, evaluating one answer at a time with one retry per question. Draft PR [#1][pr1] changes this to one labeled utterance containing all four scores, with one retry and the existing manual review/save flow. Session, utterance and capture identities guard stale callbacks. Backgrounding, leaving the form, audio interruption and Stop end the session. Transcripts are transient and source audio is not written by Reno.
- **Storage.** A shared main-actor [CheckInStore][store] reads and atomically rewrites a JSON array under Application Support at `RenoMissionControl/check-ins.json`. Each entry carries UUID, a save-time Date, four integers and optional note text. There is no stored time-zone ID, wake-hour or reminder link. An unreadable or undecodable file blocks writes and offers a retry. [HistoryView][history] displays the shared store’s entries in newest-save-first order.
- **Scheduling.** [HourlyReminders][schedule] stores window and prompt preferences in UserDefaults. It reads older hour-based settings, preserves original on-the-hour request IDs and generates daily calendar triggers at 60-minute intervals within the window. Same start/end gives one daily trigger. An earlier end wraps through midnight. Schedule changes add new requests before removing obsolete ones and remove newly added IDs after a failure.
- **Responses.** [ReminderActions][app] registers the optional notification category and routes notification taps through the SwiftUI view identity. In foreground, actionable notifications request an in-app alert and sound. Standard notifications return no foreground presentation options. Snooze reuses one ten-minute request and leaves the recurring schedule in place. Skip has no separate outcome write. iOS settings govern banners, interruption and lock-screen access.
- **Compatibility.** [v0.21][v21] added iOS 17+ availability paths for scene changes and microphone permissions, retaining older APIs behind availability checks. [v0.22][v22] serialized `setActive` calls off the UI thread. Audio category setup, engine control and app state remain outside that serial queue. The [project settings][project] and the audit’s build evidence govern the effective deployment target.
- **Privacy.** Reno’s app code has no backend, account, sync or AI service. Local storage alone leaves OS backup, file protection, retention, recovery, export and deletion policy to be specified. The on-device speech claim applies to Reno’s scoring recognizer. Test with synthetic records. Personal check-ins, transcripts, recordings, intake logs and signing material belong outside Git. [Git ignore][ignore], [brief][brief]

## Decision record

| Decision reflected in code | Rationale and evidence | Revisit when |
| --- | --- | --- |
| Native SwiftUI iPhone baseline with a manual fallback | The tagged snapshot and device record establish the native path. The Shortcut remains a separate feasibility recipe. The brief explains the value of validating voice friction early. No formal Shortcut-versus-native selection record was found. [Baseline][v01], [pilot][pilot] | A Siri or Watch entry point needs its own latency, permissions and lock-screen proof. |
| Four separate spoken prompts, explicit review and local save | The implementation enforces one score at a time and uses the manual form for review or recovery. The brief envisioned one utterance. The presumed value is simpler ambiguity handling and user control. That rationale is an inference from source and product principles. [Voice][voice], [brief][brief] | Timed tests show the current path misses the normal 20–40 second target or is burdensome. |
| Atomic JSON for the small local baseline | The code protects an unreadable file by refusing writes and publishes state after a successful write. Small local storage fits the privacy direction. The absence of a formal storage ADR leaves backup, recovery and scale open. [Store][store], [Space decision page][space] | Before schema changes, add legacy fixtures and decide versioning and user data controls. Measure history load/save before selecting a more complex store. |
| Opt-in daily notification controls with no coercion | The baseline validates basic delivery. The v0.2 checkpoint records response controls. Fixed slots avoid requesting context permissions. The brief gives the user discretion to skip or pause. [Scheduler][schedule], [checkpoint](v0.2.md), [brief][brief] | When outcome logging or conflict-aware scheduling is accepted, define prompted session identity, collision rules, expiry and the permission policy. |
| Keep older iOS API paths and serialize audio activation | The v0.21 commit names compatibility as its purpose. The v0.22 code comments describe serial activation for rapid stop/start and avoiding UI-thread transitions. [v0.21][v21], [v0.22][v22] | Verify the resolved deployment target, older-device smoke test and audio lifecycle before claiming runtime support or closing the regressions. |

## Accepted voice UX direction

FR-004 is accepted. Routine check-ins should be a quick exchange of the four measurements; Reno should explore unusual answers and engage with rambling. A spontaneous Discussion counts toward the next scheduled Discussion. Reno may deepen naturally but asks before a substantial Deep Dive. The evening Deep Dive uses that day's observations and reflection, with a proactive turn toward action when more analysis seems unhelpful. See the [Product & Architecture page][space] and [feature backlog](feature-backlog.md).

The compact four-score exchange is in draft PR [#1][pr1]. The other behaviors require discussion state and daily context. Define unusual-answer handling, Discussion-credit rules, observation provenance, user correction, and transcript/summary retention before implementation. The current app cannot deliver those behaviors and should not imply that it can.

## Decisions still open

- Whether to retain transcripts or recordings and which user controls to provide. Define the privacy boundary before storing speech. The compact four-score utterance is accepted and is in draft PR [#1][pr1]; FR-004 also allows proactive action pivots while preserving user choice and avoiding medical advice.
- Whether to keep a clock window, infer waking hours, or add calendar availability. FR-001 stays proposed. Decide automatic deferral, manual scheduling and missed-outcome policy before adding permissioned sources.
- Which portability, deletion, backup and protection guarantees Reno makes. Decide what, if anything, can leave the device for interpretation and how to represent provenance and corrections.
- How to assess later patterns, experiment outcomes and uncertainty without suggesting causation or autonomous medication changes.

The [reconciliation](reconciliations/2026-11-25.md) records the branch history, risks and the next validation gate.

[main]: https://github.com/massimocarbone/reno-mission-control/tree/178fa8b105ffada4d03ffa618839d5fe7983a6c9
[brief]: https://docs.google.com/document/d/1XI788N2FMVwEHqvuz36D_9mh6QawJh_F3MJeffVK2To/edit
[space]: https://chatgpt.com/space/page_c81f12ed2f3081918177d4e70f466735
[pr1]: https://github.com/massimocarbone/reno-mission-control/pull/1
[pilot]: https://chatgpt.com/space/page_772bdcbc4e14819185603383f159558e
[v01]: https://github.com/massimocarbone/reno-mission-control/tree/v0.1
[v21]: https://github.com/massimocarbone/reno-mission-control/commit/22151fb5907a1d8e33da4219729b60a4c539b2d8
[v22]: https://github.com/massimocarbone/reno-mission-control/commit/0f5296b842b77d5d7498e727058d38f1256c247f
[form]: ../RenoMissionControl/CheckInView.swift
[voice]: ../RenoMissionControl/VoiceCheckIn.swift
[store]: ../RenoMissionControl/CheckInStore.swift
[history]: ../RenoMissionControl/HistoryView.swift
[schedule]: ../RenoMissionControl/HourlyReminders.swift
[app]: ../RenoMissionControl/RenoMissionControlApp.swift
[project]: ../RenoMissionControl.xcodeproj/project.pbxproj
[ignore]: ../.gitignore
