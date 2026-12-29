import Foundation

@main
struct ROMLibraryTests {
    @MainActor static func main() throws {
        let files = FileManager.default
        let root = URL.temporaryDirectory.appending(component: UUID().uuidString)
        let directory = root.appending(component: "ROMs")
        defer { try? files.removeItem(at: root) }
        let library = ROMLibrary(directory: directory)
        precondition(library.entries.isEmpty && library.readError == nil)

        let staged = root.appending(component: "staged.nes")
        func save(_ byte: UInt8) throws -> SavedROM {
            try Data([byte]).write(to: staged)
            return try library.save(staged: staged, title: "Test Game")
        }

        let first = try save(1)
        let second = try save(2)
        let duplicate = try save(1)
        precondition(duplicate == first && second.title == "Test Game (2)")
        let reopened = ROMLibrary(directory: directory)
        precondition(reopened.entries.count == 2 && reopened.entries.contains(first))
        let bytes = try Data(contentsOf: first.url)
        precondition(bytes == Data([1]))

        let suite = "ROMLibraryTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        func startup() -> Cartridge {
            Cartridge.startup(entries: reopened.entries, defaults: defaults)
        }
        precondition(startup() == .bundled(.trash))
        Cartridge.bundled(.orbit).remember(defaults: defaults)
        precondition(startup() == .bundled(.orbit))
        Cartridge.imported(second).remember(defaults: defaults)
        precondition(startup() == .imported(second))
        defaults.set("BitCrusher", forKey: "Demo")
        precondition(startup() == .bundled(.crusher))
        defaults.removeObject(forKey: "Demo")
        precondition(startup() == .imported(second))

        // A source outside the library must never be removed.
        try reopened.remove(SavedROM(url: staged), defaults: defaults)
        precondition(files.fileExists(atPath: staged.path))
        try reopened.remove(first, defaults: defaults)
        precondition(!files.fileExists(atPath: first.url.path))
        precondition(ROMLibrary(directory: directory).entries == [second])
        precondition(startup() == .imported(second))
        try reopened.remove(second, defaults: defaults)
        precondition(startup() == .bundled(.trash))

        let namesake = SavedROM(url: directory.appending(component: "Orbit16.nes"))
        Cartridge.imported(namesake).remember(defaults: defaults)
        precondition(Cartridge.startup(entries: [namesake], defaults: defaults) == .imported(namesake))
        precondition(startup() == .bundled(.trash))
        precondition(Cartridge.startup(entries: [namesake], defaults: defaults) == .bundled(.trash))
        precondition(ROMLibrary(directory: directory).entries.isEmpty)
        print("ROM library persistence, selection, duplicate and removal tests passed")
    }
}
