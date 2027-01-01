import Foundation

@main
struct ROMLibraryTests {
    @MainActor static func main() throws {
        let files = FileManager.default
        let root = URL.temporaryDirectory.appending(component: UUID().uuidString)
        let directory = root.appending(component: "ROMs")
        defer { try? files.removeItem(at: root) }
        let suite = "ROMLibraryTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let library = ROMLibrary(directory: directory, defaults: defaults)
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
        let reopened = ROMLibrary(directory: directory, defaults: defaults)
        precondition(reopened.entries.count == 2 && reopened.entries.contains(first))
        let bytes = try Data(contentsOf: first.url)
        precondition(bytes == Data([1]))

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
        try reopened.remove(SavedROM(url: staged))
        precondition(files.fileExists(atPath: staged.path))
        try reopened.remove(first)
        precondition(!files.fileExists(atPath: first.url.path))
        precondition(ROMLibrary(directory: directory, defaults: defaults).entries == [second])
        precondition(startup() == .imported(second))
        let thumbnail = Data([42])
        try reopened.update(second, name: "  Nightly  ", note: "  Test build  ", cover: thumbnail)
        let restored = ROMLibrary(directory: directory, defaults: defaults)
        precondition(restored.name(for: second) == "Nightly")
        precondition(restored.note(for: second) == "Test build")
        precondition(restored.matching("build") == [second])
        let savedCover = try Data(contentsOf: restored.coverURL(for: second))
        precondition(savedCover == thumbnail)
        precondition(restored.matching("night") == [second])
        precondition(restored.matching("game") == [second])
        precondition(startup() == .imported(second))
        let third = try reopened.save(staged: staged, title: "Other")
        try Data([3]).write(to: staged)
        let fourth = try reopened.save(staged: staged, title: "Nightly v2")
        let failures = reopened.remove(reopened.matching("night"))
        precondition(failures.isEmpty && reopened.entries == [third])
        precondition(!files.fileExists(atPath: fourth.url.path))
        try reopened.remove(third)
        precondition(reopened.entries.isEmpty)
        precondition(!files.fileExists(atPath: reopened.coverURL(for: second).path))
        precondition(reopened.note(for: second).isEmpty)
        precondition(reopened.name(for: second) == second.title)
        precondition(startup() == .bundled(.trash))

        let namesake = SavedROM(url: directory.appending(component: "Orbit16.nes"))
        Cartridge.imported(namesake).remember(defaults: defaults)
        precondition(Cartridge.startup(entries: [namesake], defaults: defaults) == .imported(namesake))
        precondition(startup() == .bundled(.trash))
        precondition(Cartridge.startup(entries: [namesake], defaults: defaults) == .bundled(.trash))
        precondition(ROMLibrary(directory: directory, defaults: defaults).entries.isEmpty)
        print("ROM library persistence, selection, duplicate and removal tests passed")
    }
}
