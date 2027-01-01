import SwiftUI
import UniformTypeIdentifiers
import ImageIO

struct GameLibrary: View {
    @Environment(ROMLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    let current: Cartridge
    let play: (Cartridge) -> Void
    let openFile: () -> Void

    @State private var query = ""
    @State private var selecting = false
    @State private var selected: Set<URL> = []
    @State private var pending: [SavedROM] = []
    @State private var failures: [String] = []
    @State private var editing: SavedROM?
    @State private var showingImports = false

    init(current: Cartridge, play: @escaping (Cartridge) -> Void, openFile: @escaping () -> Void) {
        self.current = current
        self.play = play
        self.openFile = openFile
        if case .imported = current { _showingImports = State(initialValue: true) }
    }

    var body: some View {
        let imports = library.matching(query)
        let demos = Demo.allCases.filter {
            query.isEmpty || $0.title.localizedStandardContains(query) || $0.rawValue.localizedStandardContains(query)
        }
        NavigationStack {
            Group {
                if showingImports {
                    List {
                        ForEach(imports) { entry in
                            importedRow(entry)
                        }
                    }
                    .listStyle(.plain)
                } else {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 136, maximum: 225),
                                                    spacing: 16, alignment: .top)], spacing: 20) {
                            ForEach(demos, id: \.self) { demo in
                                let active = current == .bundled(demo)
                                Button {
                                    play(.bundled(demo))
                                } label: {
                                    VStack(alignment: .leading, spacing: 8) {
                                        BoxArt(demo: demo)
                                            .clipShape(RoundedRectangle(cornerRadius: 10))
                                            .overlay {
                                                RoundedRectangle(cornerRadius: 10)
                                                    .strokeBorder(active ? .orange : .white.opacity(0.16),
                                                                  lineWidth: active ? 3 : 1)
                                            }
                                            .overlay(alignment: .topTrailing) {
                                                if active {
                                                    Image(systemName: "gamecontroller.fill")
                                                        .font(.caption).foregroundStyle(.black)
                                                        .padding(6).background(.orange, in: Capsule())
                                                        .padding(6)
                                                        .accessibilityLabel("Current game")
                                                }
                                            }
                                        Text(demo.title).font(.subheadline.bold())
                                            .multilineTextAlignment(.leading)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding()
                    }
                }
            }
            .overlay {
                if showingImports && library.entries.isEmpty {
                    ContentUnavailableView("No imports yet", systemImage: "tray",
                                           description: Text("Open a .nes file to add your first game."))
                } else if showingImports ? imports.isEmpty : demos.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
            // Keep selection actions visible while filtering on compact screens.
            .safeAreaInset(edge: .top) {
                VStack(spacing: 10) {
                    if !selecting {
                        Picker("Collection", selection: $showingImports) {
                            Text("Bundled").tag(false)
                            Text("Imported (\(library.entries.count))").tag(true)
                        }
                        .pickerStyle(.segmented)
                    }
                    HStack {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                        TextField("Search games", text: $query)
                            .textFieldStyle(.plain)
                            .autocorrectionDisabled()
                            .submitLabel(.search)
                        if !query.isEmpty {
                            Button("Clear search", systemImage: "xmark.circle.fill") { query = "" }
                                .labelStyle(.iconOnly)
                                .buttonStyle(.plain)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(10)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(.bar)
            }
            #if !os(visionOS)
            .scrollDismissesKeyboard(.immediately)
            #endif
            .navigationTitle(selecting ? "Select Imports" : "Games")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(selecting ? "Cancel" : "Close") {
                        if selecting {
                            selecting = false
                            selected.removeAll()
                        } else {
                            dismiss()
                        }
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    if selecting {
                        Button(selected.count == imports.count ? "Deselect All" : "Select All") {
                            selected = selected.count == imports.count ? [] : Set(imports.map(\.id))
                        }
                        .disabled(imports.isEmpty)
                    } else if showingImports && !imports.isEmpty {
                        Button("Select") { selecting = true }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Group {
                    if selecting {
                        Button(role: .destructive) {
                            pending = imports.filter { selected.contains($0.id) }
                        } label: {
                            Label("Remove Selected (\(selected.count))", systemImage: "trash")
                        }
                        .disabled(selected.isEmpty)
                    } else {
                        Button("Open ROM…", systemImage: "folder", action: openFile)
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding()
                .frame(maxWidth: .infinity)
                .background(.bar)
            }
        }
        #if os(macOS)
        .frame(width: 540, height: 590)
        #endif
        .onChange(of: query) { selected.removeAll() }
        .onChange(of: library.entries) {
            selected.formIntersection(imports.map(\.id))
            if library.entries.isEmpty { selecting = false }
        }
        .sheet(item: $editing) { entry in
            GameEditor(entry: entry, library: library)
        }
        .alert(pending.count == 1 ? "Remove “\(pending.first?.title ?? "")”?" :
                "Remove \(pending.count) imported games?", isPresented: Binding(
            get: { !pending.isEmpty }, set: { if !$0 { pending = [] } }
        ), presenting: pending) { entries in
            Button("Remove", role: .destructive) {
                failures = library.remove(entries)
                selecting = false
                selected.removeAll()
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Only app copies will be deleted. Windows playing these games will return to Trash Dash.")
        }
        .alert("Could not remove some games", isPresented: Binding(
            get: { !failures.isEmpty }, set: { if !$0 { failures = [] } }
        )) {
            Button("OK") {}
        } message: {
            Text(failures.joined(separator: "\n"))
        }
    }

    private func importedRow(_ entry: SavedROM) -> some View {
        HStack {
            importButton(entry)
            if !selecting {
                Menu {
                    Button("Edit Game", systemImage: "pencil") {
                        editing = entry
                    }
                    Button("Remove", systemImage: "trash", role: .destructive) { pending = [entry] }
                } label: {
                    Image(systemName: "ellipsis.circle").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Actions for \(entry.title)")
            }
        }
        .swipeActions(allowsFullSwipe: false) {
            if !selecting {
                Button("Remove", systemImage: "trash") { pending = [entry] }.tint(.red)
            }
        }
    }

    private func importButton(_ entry: SavedROM) -> some View {
        let title = library.name(for: entry)
        let note = library.note(for: entry)
        let checked = selected.contains(entry.id)
        return Button {
            if selecting {
                if !selected.insert(entry.id).inserted { selected.remove(entry.id) }
            } else {
                play(.imported(entry))
            }
        } label: {
            HStack(spacing: 12) {
                if selecting {
                    Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(checked ? Color.accentColor : .secondary)
                        .accessibilityLabel(checked ? "Selected" : "Unselected")
                } else {
                    ImportThumbnail(url: library.coverURL(for: entry), revision: library.artworkRevision)
                        .frame(width: 52, height: 52)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline)
                    if !note.isEmpty {
                        Text(note).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                    }
                    if title != entry.title {
                        Text(entry.title).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if current == .imported(entry) {
                    Image(systemName: "gamecontroller.fill")
                        .foregroundStyle(.orange)
                        .accessibilityLabel("Current game")
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct ImportThumbnail: View {
    let url: URL
    let revision: Int
    @State private var data: Data?

    var body: some View {
        ImportArt(data: data)
            .task(id: revision) { data = try? Data(contentsOf: url) }
    }
}

private struct ImportArt: View {
    let data: Data?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8).fill(.indigo.opacity(0.24))
            if let data, let source = CGImageSourceCreateWithData(data as CFData, nil),
               let image = CGImageSourceCreateImageAtIndex(source, 0, nil) {
                Image(decorative: image, scale: 1).resizable().scaledToFit()
            } else {
                Image(systemName: "gamecontroller.fill").font(.title2).foregroundStyle(.indigo)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityHidden(true)
    }
}

private struct GameEditor: View {
    @Environment(\.dismiss) private var dismiss
    let entry: SavedROM
    let library: ROMLibrary
    @State private var name: String
    @State private var note: String
    @State private var cover: Data?
    @State private var choosing = false
    @State private var errorMessage: String?

    init(entry: SavedROM, library: ROMLibrary) {
        self.entry = entry
        self.library = library
        _name = State(initialValue: library.name(for: entry))
        _note = State(initialValue: library.note(for: entry))
        _cover = State(initialValue: try? Data(contentsOf: library.coverURL(for: entry)))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Cover") {
                    HStack(spacing: 16) {
                        ImportArt(data: cover).frame(width: 96, height: 96)
                        VStack(alignment: .leading, spacing: 12) {
                            Button("Choose Image…") { choosing = true }
                            if cover != nil {
                                Button("Remove Cover", role: .destructive) { cover = nil }
                            }
                        }
                        .buttonStyle(.borderless)
                    }
                }
                Section("Game details") {
                    TextField("Title", text: $name, prompt: Text(entry.title))
                    TextField("Notes", text: $note, axis: .vertical).lineLimit(2...5)
                    LabeledContent("File", value: entry.url.lastPathComponent)
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Edit Game")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            try library.update(entry, name: name, note: note, cover: cover)
                            dismiss()
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                    }
                }
            }
        }
        #if os(macOS)
        .frame(width: 420, height: 430)
        #endif
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.image]) { result in
            do {
                cover = try Self.thumbnail(result.get())
            } catch {
                errorMessage = error.localizedDescription
            }
        }
        .alert("Game details", isPresented: Binding(
            get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK") {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private static func thumbnail(_ url: URL) throws -> Data {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 512
        ]
        let output = NSMutableData()
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let destination = CGImageDestinationCreateWithData(output, UTType.png.identifier as CFString, 1, nil)
        else { throw CocoaError(.fileReadCorruptFile) }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
        return output as Data
    }
}

/// Original two-tone pixel illustrations for the bundled cartridges.
private struct BoxArt: View {
    let demo: Demo

    private var design: (Color, Color, [String]) {
        switch demo {
        case .chaos:
            (.purple, .mint, [
                "...aaa...aaa...", "..aaaaa.aaaaa..", ".aa...aaa...aa.", ".a..w..a..w..a.",
                ".aa...aaa...aa.", "..aaaa.b.aaaa..", "....a.bbb.a....", "...a.bb.bb.a...",
                "..aa.b...b.aa..", ".aa..bb.bb..aa.", "..aaa.bbb.aaa..", "....aaa.aaa...."
            ])
        case .crusher:
            (.red, .yellow, [
                "...bbbbbbbbb...", "..baaaaaaaaab..", ".baabbaaabbaab.", ".baawwaaawwaab.",
                ".baaaaaaaaaaab.", "..bbabbbbbabb..", "....b.....b....", ".a...w.a.w...a.",
                "...a..a.a..a...", "..bbbbbbbbbbb..", ".baaaaaaaaaaab.", ".bbbbbbbbbbbbb."
            ])
        case .orbit:
            (.blue, .orange, [
                "......aaa......", "....aaaaaaa....", "...aawaaaaab.ww", "..aawaaaaabww.w",
                "..aaaaaabwwb.ww", "..aaaabwwbbww..", "..aabwwbbwwbb..", "..bwwbbwwbbb...",
                ".wwbbwwbbbb....", "ww.wwbbbbb.....", "www...bb......."
            ])
        case .bandit:
            (.pink, .yellow, [
                ".....aaaaa.....", "...aaaaaaaaa...", "..aa.......aa..", ".aa..bbbbb..aa.",
                ".a.bbbbbbbbb.a.", "aaa.........aaa", "aba.ww...ww.aba", "aba.wa...aw.aba",
                "aaa.........aaa", ".a..bbbbbbb..a.", ".....bbbbb.....", "......bbb......"
            ])
        case .noise:
            (.indigo, .green, [
                "....w.....w....", ".....w...w.....", "......w.w......", "aaaaaaaaaaaaaaa",
                "abbbbbbbbbbbbba", "ab.w.ww.w..b.wa", "abw.ww.w.w.b.aa", "ab.ww.w.ww.b.wa",
                "abw..ww.w.wb.aa", "abbbbbbbbbbbbba", "aaaaaaaaaaaaaaa", "..bb.......bb.."
            ])
        case .pulse:
            (.teal, .pink, [
                "......aaa......", "....aaaaaaa....", "...aaaaaaaaa...", "..aaaaaaaaaaa..",
                "......w........", ".....www...w...", "wwwww..w..w.www", "........ww.....",
                "......aaaa.....", "....aaaaa......", "..aaa..aaaa....", "....aaaaa......"
            ])
        case .radio:
            (.orange, .cyan, [
                "............ww.", ".........www...", "......www......", "...www.........",
                ".aaaaaaaaaaaaa.", "abbbbbbbbbbbbba", "abwwwwawwwwwwba", "abbbbbbbbbbbbba",
                "ab.aaa..aaa..ba", "abaabwa.abwa.ba", "ab.aaa..aaa..ba", ".aaaaaaaaaaaaa."
            ])
        case .raster:
            (.purple, .pink, [
                "......aaa......", "....aaaaaaa....", "...aaaaaaaaa...", "..aaaaaaaaaaa..",
                "...............", "..aaaaaaaaaaa..", "...............", "...aaaaaaaaa...",
                "...w.......w...", "..wbw..w..wbw..", ".wbbbw.bwwbbbw.", "wbbbbbwbbwbbbbw"
            ])
        case .trash:
            (.green, .yellow, [
                "..aa.......aa..", "..aba.....aba..", "..abbaaaaabba..", "..aaaaaaaaaaa..",
                ".aabbbbaabbbba.", "aabbwwbbbbwwbba", "aabbwbbbbbbwbba",
                ".aaabbawaabbaa.", "..aawwwbwwwaa..",
                "...awwwwwwwa...", ".....aaaaa....."
            ])
        case .trash3:
            (.pink, .orange, [
                "..aaaaaaaaaa...", ".awwwwwwwwwaa..", "..bbbbbbbbaaa..", "........aaaa...",
                "....aaaaaaa....", "....awwwwwaa...", ".....bbbbbaaa..", "..........aaa..",
                ".aaaaaaaaaaaa..", "awwwwwwwwwaa...", ".bbbbbbbbbb...."
            ])
        }
    }

    var body: some View {
        let (base, accent, pixels) = design
        Canvas { context, size in
            let unit = size.width / 24
            func block(_ x: Int, _ y: Int, _ width: Int, _ color: Color) {
                let rect = CGRect(x: CGFloat(x) * unit, y: CGFloat(y) * unit,
                                  width: CGFloat(width) * unit + 0.5, height: unit + 0.5)
                context.fill(Path(rect), with: .color(color))
            }
            for i in 0..<30 {
                block((i * 13 + i * i * 3) % 24, (i * 7) % 18, 1, .white.opacity(0.16))
            }
            for (y, row) in pixels.enumerated() {
                for (x, pixel) in row.enumerated() where pixel != "." {
                    block(x + 4, y + 3, 1, pixel == "w" ? .white : pixel == "a" ? accent : .black)
                }
            }
            block(0, 16, 24, accent)
            block(0, 18, 24, base)
        }
        .aspectRatio(24 / 19, contentMode: .fit)
        .background(LinearGradient(colors: [base.opacity(0.85), base.opacity(0.2), .black],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
        .background(.black)
        .accessibilityHidden(true)
    }
}
