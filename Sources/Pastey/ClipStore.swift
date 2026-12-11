import AppKit

@MainActor
final class ClipStore: ObservableObject {
    @Published private(set) var items: [ClipItem] = []

    private let maxItems = 500
    // Images are kept at full size on disk, so they get a much tighter cap than text.
    private let maxImages = 50
    private let dir: URL
    private let imageCache = NSCache<NSString, NSImage>()
    private var indexURL: URL { dir.appendingPathComponent("history.json") }
    var imagesDir: URL { dir.appendingPathComponent("images", isDirectory: true) }

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        dir = support.appendingPathComponent("Pastey", isDirectory: true)
        // Carry history over from before the rename; checking for history.json avoids adopting another app's "Clipboard" folder.
        let old = support.appendingPathComponent("Clipboard", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path),
           FileManager.default.fileExists(atPath: old.appendingPathComponent("history.json").path) {
            try? FileManager.default.moveItem(at: old, to: dir)
        }
        try? FileManager.default.createDirectory(at: imagesDir, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: indexURL),
           let decoded = try? JSONDecoder().decode([ClipItem].self, from: data) {
            items = decoded
        }
    }

    func add(_ item: ClipItem) {
        if let text = item.text,
           let existing = items.firstIndex(where: { $0.kind == item.kind && $0.text == text }) {
            var moved = items.remove(at: existing)
            moved.copiedAt = item.copiedAt
            items.insert(moved, at: 0)
        } else {
            items.insert(item, at: 0)
        }
        while items.count > maxItems { removeFiles(of: items.removeLast()) }
        for old in items.filter({ $0.kind == .image }).dropFirst(maxImages) {
            items.removeAll { $0.id == old.id }
            removeFiles(of: old)
        }
        save()
    }

    func bump(_ item: ClipItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        var moved = items.remove(at: index)
        moved.copiedAt = Date()
        items.insert(moved, at: 0)
        save()
    }

    func delete(_ item: ClipItem) {
        items.removeAll { $0.id == item.id }
        removeFiles(of: item)
        save()
    }

    func clear() {
        items.forEach(removeFiles)
        items = []
        save()
    }

    func saveImage(_ png: Data) -> String? {
        let name = UUID().uuidString + ".png"
        do {
            try png.write(to: imagesDir.appendingPathComponent(name))
            return name
        } catch {
            return nil
        }
    }

    func image(for item: ClipItem) -> NSImage? {
        guard let file = item.imageFile else { return nil }
        if let cached = imageCache.object(forKey: file as NSString) { return cached }
        guard let image = NSImage(contentsOf: imagesDir.appendingPathComponent(file)) else { return nil }
        imageCache.setObject(image, forKey: file as NSString)
        return image
    }

    private func removeFiles(of item: ClipItem) {
        guard let file = item.imageFile else { return }
        imageCache.removeObject(forKey: file as NSString)
        try? FileManager.default.removeItem(at: imagesDir.appendingPathComponent(file))
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: indexURL, options: .atomic)
    }
}
