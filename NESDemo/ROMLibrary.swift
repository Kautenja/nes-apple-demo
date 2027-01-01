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
    private let defaults: UserDefaults
    private var names: [String: String]
    private var notes: [String: String]
    private static let notesKey = "ImportedROMNotes"
    private(set) var artworkRevision = 0
    private static let namesKey = "ImportedROMNames"
    private(set) var entries: [SavedROM] = []
    private(set) var readError: String?

    init(directory: URL = URL.applicationSupportDirectory
        .appending(component: Bundle.main.bundleIdentifier ?? "NESDemo")
        .appending(component: "ROMs"), defaults: UserDefaults = .standard) {
        self.directory = directory
        self.defaults = defaults
        notes = defaults.dictionary(forKey: Self.notesKey) as? [String: String] ?? [:]
        names = defaults.dictionary(forKey: Self.namesKey) as? [String: String] ?? [:]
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

    func name(for entry: SavedROM) -> String {
        names[entry.url.lastPathComponent] ?? entry.title
    }

    func note(for entry: SavedROM) -> String {
        notes[entry.url.lastPathComponent] ?? ""
    }

    func coverURL(for entry: SavedROM) -> URL {
        directory.appending(component: "Covers").appending(component: entry.url.lastPathComponent + ".png")
    }

    /// Write the thumbnail first so a failed write leaves the editor's text uncommitted.
    func update(_ entry: SavedROM, name: String, note: String, cover: Data?) throws {
        guard entries.contains(entry) else { throw CocoaError(.fileNoSuchFile) }
        let url = coverURL(for: entry)
        if let cover {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try cover.write(to: url, options: .atomic)
        } else if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
        artworkRevision += 1
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        notes[entry.url.lastPathComponent] = trimmed.isEmpty ? nil : trimmed
        defaults.set(notes, forKey: Self.notesKey)
        rename(entry, to: name)
    }

    /// Keep filenames stable for duplicate detection, restart and other windows.
    private func rename(_ entry: SavedROM, to name: String) {
        guard entries.contains(entry) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        names[entry.url.lastPathComponent] = trimmed.isEmpty || trimmed == entry.title ? nil : trimmed
        defaults.set(names, forKey: Self.namesKey)
        sortEntries()
    }

    func matching(_ query: String) -> [SavedROM] {
        entries.filter {
            query.isEmpty || name(for: $0).localizedStandardContains(query) ||
                $0.url.lastPathComponent.localizedStandardContains(query) || note(for: $0).localizedStandardContains(query)
        }
    }

    private func sortEntries() {
        entries.sort { name(for: $0).localizedStandardCompare(name(for: $1)) == .orderedAscending }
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

    func remove(_ selection: [SavedROM]) -> [String] {
        var failures: [String] = []
        for entry in selection {
            do {
                try remove(entry)
            } catch {
                failures.append("\(entry.title).nes — \(error.localizedDescription)")
            }
        }
        return failures
    }

    func remove(_ entry: SavedROM) throws {
        guard let index = entries.firstIndex(of: entry) else { return }
        try FileManager.default.removeItem(at: entries[index].url)
        entries.remove(at: index)
        try? FileManager.default.removeItem(at: coverURL(for: entry))
        if notes.removeValue(forKey: entry.url.lastPathComponent) != nil {
            defaults.set(notes, forKey: Self.notesKey)
        }
        if names.removeValue(forKey: entry.url.lastPathComponent) != nil {
            defaults.set(names, forKey: Self.namesKey)
        }
        Cartridge.imported(entry).forgetIfSelected(defaults: defaults)
    }
}

enum Demo: String, CaseIterable {
    case chaos = "ChaosCartridge"
    case crusher = "BitCrusher"
    case orbit = "Orbit16"
    case bandit = "BreakbeatBandit"
    case noise = "NoiseDepartment"
    case pulse = "PulseBay"
    case radio = "Radio1985"
    case raster = "RasterDreams"
    case trash = "TrashDash"
    case trash3 = "TrashDash3"

    var title: String {
        switch self {
        case .chaos: "Chaos Cartridge"
        case .crusher: "Bit Crusher"
        case .orbit: "Orbit 16"
        case .bandit: "Breakbeat Bandit"
        case .noise: "Noise Department"
        case .pulse: "Pulse Bay"
        case .radio: "Radio 1985"
        case .raster: "Raster Dreams"
        case .trash: "Trash Dash"
        case .trash3: "Trash Dash 3"
        }
    }
}

enum Cartridge: Equatable {
    case bundled(Demo)
    case imported(SavedROM)

    var title: String {
        switch self {
        case .bundled(let demo): demo.title
        case .imported(let rom): rom.title
        }
    }

    // Bundled resource names have no extension. Imports retain their .nes
    // suffix so a namesake stays distinct even if the app container moves.
    private var identifier: String {
        switch self {
        case .bundled(let demo): demo.rawValue
        case .imported(let rom): rom.url.lastPathComponent
        }
    }

    private static let key = "LastCartridge"

    static func startup(entries: [SavedROM], defaults: UserDefaults = .standard) -> Cartridge {
        if let override = defaults.string(forKey: "Demo") {
            return .bundled(Demo(rawValue: override) ?? .trash)
        }
        guard let saved = defaults.string(forKey: key) else { return .bundled(.trash) }
        if let demo = Demo(rawValue: saved) { return .bundled(demo) }
        if let rom = entries.first(where: { $0.url.lastPathComponent == saved }) {
            return .imported(rom)
        }
        defaults.removeObject(forKey: key)
        return .bundled(.trash)
    }

    func remember(defaults: UserDefaults = .standard) {
        defaults.set(identifier, forKey: Self.key)
    }

    func forgetIfSelected(defaults: UserDefaults = .standard) {
        if defaults.string(forKey: Self.key) == identifier {
            defaults.removeObject(forKey: Self.key)
        }
    }
}
