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

        // A source outside the library must never be removed.
        try reopened.remove(SavedROM(url: staged))
        precondition(files.fileExists(atPath: staged.path))
        try reopened.remove(first)
        precondition(!files.fileExists(atPath: first.url.path))
        precondition(ROMLibrary(directory: directory).entries == [second])
        try reopened.remove(second)
        precondition(ROMLibrary(directory: directory).entries.isEmpty)
        print("ROM library persistence, duplicate and removal tests passed")
    }
}
