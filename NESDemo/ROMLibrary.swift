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

    func remove(_ entry: SavedROM, defaults: UserDefaults = .standard) throws {
        guard let index = entries.firstIndex(of: entry) else { return }
        try FileManager.default.removeItem(at: entries[index].url)
        entries.remove(at: index)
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
