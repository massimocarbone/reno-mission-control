import Combine
import Foundation

struct CheckIn: Codable, Identifiable {
    var id = UUID()
    var timestamp = Date()
    let mood: Int
    let energy: Int
    let mentalClarity: Int
    let anxiety: Int
    let note: String?
}

@MainActor
final class CheckInStore: ObservableObject {
    @Published private(set) var entries: [CheckIn] = []
    @Published private(set) var loadFailed = false

    private let fileURL: URL

    init(fileURL: URL = URL.applicationSupportDirectory
        .appendingPathComponent("RenoMissionControl", isDirectory: true)
        .appendingPathComponent("check-ins.json")
    ) {
        self.fileURL = fileURL
        reload()
    }

    func reload() {
        do {
            let data = try Data(contentsOf: fileURL)
            entries = try JSONDecoder().decode([CheckIn].self, from: data)
            loadFailed = false
        } catch CocoaError.fileReadNoSuchFile {
            entries = []
            loadFailed = false
        } catch {
            loadFailed = true
        }
    }

    func save(_ entry: CheckIn) throws {
        guard !loadFailed else { throw SaveError.historyUnavailable }

        let updatedEntries = [entry] + entries
        let data = try JSONEncoder().encode(updatedEntries)
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: fileURL, options: .atomic)
        entries = updatedEntries
    }

    private enum SaveError: Error {
        case historyUnavailable
    }
}
