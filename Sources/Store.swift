import AppKit
import SwiftUI

struct ClipItem: Identifiable, Codable, Equatable {
    enum Kind: String, Codable { case text, image }
    var id = UUID()
    var kind: Kind
    var text: String?
    var imageFile: String?
    var date = Date()
    var sourceApp: String?
    var pinned = false
}

@MainActor
final class ClipStore: ObservableObject {
    static let shared = ClipStore()

    @Published private(set) var items: [ClipItem] = []

    private let dir: URL
    private let imagesDir: URL
    private let jsonURL: URL
    private var lastChangeCount = NSPasteboard.general.changeCount
    private var timer: Timer?

    var maxItems: Int {
        let v = UserDefaults.standard.integer(forKey: "maxItems")
        return v > 0 ? v : 200
    }

    private init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        dir = base.appendingPathComponent("ClipHistory")
        imagesDir = dir.appendingPathComponent("images")
        jsonURL = dir.appendingPathComponent("history.json")
        try? FileManager.default.createDirectory(at: imagesDir, withIntermediateDirectories: true)
        load()
    }

    func start() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.poll() }
        }
    }

    // MARK: - Pasteboard

    private func poll() {
        let pb = NSPasteboard.general
        guard pb.changeCount != lastChangeCount else { return }
        lastChangeCount = pb.changeCount

        let types = pb.types?.map(\.rawValue) ?? []
        // Skip password managers / transient data
        if types.contains("org.nspasteboard.ConcealedType") || types.contains("org.nspasteboard.TransientType") { return }

        let app = NSWorkspace.shared.frontmostApplication?.localizedName

        if let s = pb.string(forType: .string), !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            addText(s, app: app)
        } else if let data = pb.data(forType: .png) ?? pb.data(forType: .tiff),
                  let rep = NSBitmapImageRep(data: data),
                  let png = rep.representation(using: .png, properties: [:]) {
            addImage(png, app: app)
        }
    }

    private func addText(_ s: String, app: String?) {
        if let i = items.firstIndex(where: { $0.kind == .text && $0.text == s }) {
            var it = items.remove(at: i)
            it.date = Date()
            items.insert(it, at: 0)
        } else {
            items.insert(ClipItem(kind: .text, text: s, sourceApp: app), at: 0)
        }
        trimAndSave()
    }

    private func addImage(_ png: Data, app: String?) {
        let name = UUID().uuidString + ".png"
        do { try png.write(to: imagesDir.appendingPathComponent(name)) } catch { return }
        items.insert(ClipItem(kind: .image, imageFile: name, sourceApp: app), at: 0)
        trimAndSave()
    }

    func copyToPasteboard(_ item: ClipItem) {
        let pb = NSPasteboard.general
        pb.clearContents()
        switch item.kind {
        case .text:
            pb.setString(item.text ?? "", forType: .string)
        case .image:
            if let img = image(for: item) { pb.writeObjects([img]) }
        }
        lastChangeCount = pb.changeCount
        // move to top
        if let i = items.firstIndex(where: { $0.id == item.id }) {
            var it = items.remove(at: i)
            it.date = Date()
            items.insert(it, at: 0)
            save()
        }
    }

    func image(for item: ClipItem) -> NSImage? {
        guard let f = item.imageFile else { return nil }
        return NSImage(contentsOf: imagesDir.appendingPathComponent(f))
    }

    // MARK: - Editing

    func togglePin(_ item: ClipItem) {
        guard let i = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[i].pinned.toggle()
        save()
    }

    func delete(_ item: ClipItem) {
        removeFile(item)
        items.removeAll { $0.id == item.id }
        save()
    }

    func clearAll(keepPinned: Bool = true) {
        for it in items where !(keepPinned && it.pinned) { removeFile(it) }
        items.removeAll { !(keepPinned && $0.pinned) }
        save()
    }

    private func removeFile(_ item: ClipItem) {
        if let f = item.imageFile { try? FileManager.default.removeItem(at: imagesDir.appendingPathComponent(f)) }
    }

    // MARK: - Persistence

    private func trimAndSave() {
        let unpinned = items.filter { !$0.pinned }
        if unpinned.count > maxItems {
            let drop = unpinned.suffix(unpinned.count - maxItems)
            for it in drop { removeFile(it) }
            let ids = Set(drop.map(\.id))
            items.removeAll { ids.contains($0.id) }
        }
        save()
    }

    private func save() {
        let enc = JSONEncoder()
        if let data = try? enc.encode(items) { try? data.write(to: jsonURL, options: .atomic) }
    }

    private func load() {
        guard let data = try? Data(contentsOf: jsonURL),
              let arr = try? JSONDecoder().decode([ClipItem].self, from: data) else { return }
        items = arr
    }
}
