# Reno engineering guide for Codex and Claude

Reno is a local-first SwiftUI iPhone app. Keep the four-score check-in quick, optional and useful on low-energy days. Manual entry and keyboard Dictation are first-class paths. Prioritize usable feature MVPs over polishing voice. Keep new event types independently loggable so they don't lengthen every check-in.

## Picking up a session

1. Read the user's assignment and the [handoff](docs/handoff.md). Check `git status -sb`, staged and unstaged diffs, recent commits and the upstream tip when available. A local branch may contain another agent's work. Preserve it and identify your base before editing.
2. Check [README](README.md) for running the app, [architecture](docs/architecture.md) for data flow and [backlog](docs/feature-backlog.md) for scope and rationale. Read the relevant Swift files. Source establishes behavior. Test evidence establishes what has actually run. Historical audits describe their own builds.
3. The user owns product direction and usually works through architecture and roadmap decisions in ChatGPT. Carry confirmed decisions into the repo with their rationale when in scope. Keep proposals labeled. A concept can be accepted while storage, permissions and release scope are still open. Never infer approval from a brainstorm or a prior agent's plan.

## Implementing a feature

- Take reversible implementation decisions yourself. Ask about consequential UX, shared schema or migration, data retention, external services, permissions, cost or compatibility. Give a concrete example, options, a recommendation and what depends on it. Continue independent tests or prototypes while waiting. Silence grants no consent.
- Work on the assigned feature. For concurrent sessions, agree on interfaces, one integration owner and separate files or worktrees. Coordinate before touching shared project files, navigation, storage or the same view. Keep commits scoped. Avoid rewriting history or bundling another session's changes.
- Use synthetic fixtures and temporary stores. Keep personal records, recordings, transcripts, signing material and secrets out of Git, diagnostics and agent handoffs. Preserve explicit Save, editable drafts on failure, atomic writes and the unreadable-history guard. Never recast old save times as known event times. Keep reports distinct from inferences and avoid diagnostic, causal or dosing claims.

## Verify and hand off

The shared scheme is `RenoMissionControl`. Check actual target membership when adding files. For a compile check on the development Mac, run from the repo root with Xcode installed.

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild \
  -project RenoMissionControl.xcodeproj -scheme RenoMissionControl \
  -configuration Debug -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$(mktemp -d)" CODE_SIGNING_ALLOWED=NO build
```

For a separate compatibility compile, add `IPHONEOS_DEPLOYMENT_TARGET=16.0` before `build`. Run relevant tests or a reproducible manual check. A compile alone verifies neither launch nor device behavior.

At a feature handoff, update the [shared checkpoint](docs/handoff.md) with the branch or implementation commit, what changed, decisions, checks run, pending device checks and the next concrete step. In parallel sessions, only the integration lead edits that file. Other workers send their findings to the lead. Include how to try it and any uncommitted dependencies. Summarize any decision the user should bring back to ChatGPT. Keep the checkpoint short and use Git history for earlier versions.
