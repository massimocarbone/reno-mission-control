import SwiftUI
#if os(iOS)
import AVFoundation
#endif

@MainActor
struct CheckInView: View {
    @ObservedObject var store: CheckInStore
    #if os(iOS)
    @EnvironmentObject private var reminderActions: ReminderActions
    @StateObject private var reminders = HourlyReminders()
    @StateObject private var voice = VoiceCheckIn()
    @Environment(\.scenePhase) private var scenePhase
    #endif

    @State private var mood: Int?
    @State private var energy: Int?
    @State private var mentalClarity: Int?
    @State private var anxiety: Int?
    @State private var note = ""
    @State private var lastSavedAt: Date?
    @State private var showSaveError = false
    @FocusState private var noteFocused: Bool

    private var canSave: Bool {
        !store.loadFailed && !voiceIsRunning
            && mood != nil && energy != nil && mentalClarity != nil && anxiety != nil
    }

    private var voiceIsRunning: Bool {
        #if os(iOS)
        voice.isRunning
        #else
        false
        #endif
    }

    var body: some View {
        NavigationStack {
            Form {
                if store.loadFailed {
                    Section {
                        Text("Saved check-ins couldn’t be opened.")
                        Button("Retry Loading History") {
                            store.reload()
                        }
                    }
                }

                Section("Check-in") {
                    #if os(iOS)
                    Button {
                        if voice.isRunning {
                            voice.stop()
                        } else {
                            noteFocused = false
                            Task { await voice.start(onRating: applyVoiceRating) }
                        }
                    } label: {
                        Label(
                            voice.isRunning ? "Stop Voice Check-in" : "Start Voice Check-in",
                            systemImage: voice.isRunning ? "stop.circle" : "waveform"
                        )
                    }
                    if let status = voice.status {
                        Text(status)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    #endif
                    Group {
                        rating("Mood", low: "Awful", high: "Excellent", selection: $mood)
                        rating("Energy", low: "Exhausted", high: "Energized", selection: $energy)
                        rating("Mental clarity", low: "Foggy", high: "Sharp", selection: $mentalClarity)
                        rating("Anxiety", low: "Calm", high: "Extreme", selection: $anxiety)
                    }
                    .disabled(voiceIsRunning)
                }

                Section {
                    TextField("Add a short note", text: $note, axis: .vertical)
                        .lineLimit(2...5)
                        .focused($noteFocused)
                        .disabled(voiceIsRunning)
                } header: {
                    Text("Note (optional)")
                } footer: {
                    Text("Type or use the keyboard microphone to dictate.")
                }

                Section {
                    Button {
                        save()
                    } label: {
                        Text("Save Check-in")
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(!canSave)
                } footer: {
                    if let lastSavedAt {
                        Label {
                            Text("Last saved at \(lastSavedAt.formatted(date: .omitted, time: .shortened))")
                        } icon: {
                            Image(systemName: "checkmark.circle")
                        }
                    } else if !store.loadFailed && !canSave {
                        Text("Choose all four ratings to save.")
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Reno Mission Control")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                #if os(iOS)
                ToolbarItem(placement: .primaryAction) {
                    NavigationLink {
                        ReminderSettingsView(reminders: reminders)
                    } label: {
                        Label("Hourly Reminders", systemImage: "bell")
                            .labelStyle(.iconOnly)
                    }
                }
                #endif
                ToolbarItem(placement: .primaryAction) {
                    NavigationLink {
                        HistoryView(entries: store.entries)
                    } label: {
                        Label("History", systemImage: "clock")
                            .labelStyle(.iconOnly)
                    }
                    .disabled(store.loadFailed)
                }
            }
            .alert("Couldn’t save check-in", isPresented: $showSaveError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Your draft is still here. Try saving again.")
            }
            #if os(iOS)
            .onScenePhaseChange(scenePhase) { phase in
                if phase == .background {
                    voice.stop()
                }
            }
            .onDisappear { voice.stop() }
            .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) {
                voice.handleInterruption($0)
            }
            #endif
        }
        #if os(iOS)
        .id(reminderActions.navigationID)
        #endif
    }

    #if os(iOS)
    private func applyVoiceRating(_ question: VoiceQuestion, _ score: Int) {
        switch question {
        case .mood: mood = score
        case .energy: energy = score
        case .mentalClarity: mentalClarity = score
        case .anxiety: anxiety = score
        }
    }
    #endif

    private func rating(
        _ title: String,
        low: String,
        high: String,
        selection: Binding<Int?>
    ) -> some View {
        Picker(selection: selection) {
            Text("Choose").tag(nil as Int?)
            ForEach(0...10, id: \.self) { score in
                Text(score.formatted()).tag(Optional(score))
            }
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                Text("0 \(low) · 10 \(high)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .pickerStyle(.menu)
    }

    private func save() {
        guard let mood, let energy, let mentalClarity, let anxiety else { return }

        let entry = CheckIn(
            mood: mood,
            energy: energy,
            mentalClarity: mentalClarity,
            anxiety: anxiety,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : note
        )

        do {
            try store.save(entry)
            lastSavedAt = entry.timestamp
            self.mood = nil
            self.energy = nil
            self.mentalClarity = nil
            self.anxiety = nil
            note = ""
            noteFocused = false
            #if os(iOS)
            voice.stop()
            #endif
        } catch {
            showSaveError = true
        }
    }
}
