import SwiftUI

struct HistoryView: View {
    let entries: [CheckIn]

    var body: some View {
        List {
            if entries.isEmpty {
                Label("No check-ins yet", systemImage: "clock")
                    .foregroundStyle(.secondary)
            }

            ForEach(entries) { entry in
                VStack(alignment: .leading, spacing: 6) {
                    Text(entry.timestamp.formatted(date: .abbreviated, time: .shortened))
                        .font(.headline)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Mood \(entry.mood)/10 · Energy \(entry.energy)/10")
                        Text("Mental clarity \(entry.mentalClarity)/10 · Anxiety \(entry.anxiety)/10")
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                    if let note = entry.note {
                        Text(note)
                            .padding(.top, 2)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .navigationTitle("History")
    }
}
