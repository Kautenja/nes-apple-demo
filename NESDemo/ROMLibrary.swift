import Foundation
import Observation

struct SavedROM: Identifiable, Equatable {
    let url: URL
    var id: URL { url }
    var title: String { url.deletingPathExtension().lastPathComponent }
}

/// All windows share the same library. The directory is also its index.
@MainActor @Observable
final class ROMLibrary {
    private let directory: URL
    private(set) var entries: [SavedROM] = []
    private(set) var readError: String?

    init(directory: URL = URL.applicationSupportDirectory
        .appending(component: Bundle.main.bundleIdentifier ?? "NESDemo")
        .appending(component: "ROMs")) {
        self.directory = directory
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let files = try FileManager.default.contentsOfDirectory(
                at: directory, includingPropertiesForKeys: [.isRegularFileKey])
            entries = files.filter {
                $0.pathExtension.lowercased() == "nes" &&
                    (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
            }.map { SavedROM(url: directory.appending(component: $0.lastPathComponent)) }
            sortEntries()
        } catch {
            readError = error.localizedDescription
        }
    }

    private func sortEntries() {
        entries.sort { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    /// Consume a validated staging file without overwriting a namesake.
    func save(staged: URL, title: String) throws -> SavedROM {
        let files = FileManager.default
        guard !title.isEmpty, !title.contains("/") else {
            throw CocoaError(.fileWriteInvalidFileName)
        }
        if let existing = entries.first(where: {
            ($0.title == title || $0.title.hasPrefix(title + " (")) &&
                files.contentsEqual(atPath: staged.path, andPath: $0.url.path)
        }) {
            return existing
        }
        var number = 1
        while true {
            let name = number == 1 ? title : "\(title) (\(number))"
            let url = directory.appending(component: name + ".nes")
            if !files.fileExists(atPath: url.path) {
                try files.moveItem(at: staged, to: url)
                let entry = SavedROM(url: url)
                entries.append(entry)
                sortEntries()
                return entry
            }
            number += 1
        }
    }

    func remove(_ entry: SavedROM) throws {
        guard let index = entries.firstIndex(of: entry) else { return }
        try FileManager.default.removeItem(at: entries[index].url)
        entries.remove(at: index)
    }
}
