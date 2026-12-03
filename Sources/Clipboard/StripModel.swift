import Combine
import Foundation

@MainActor
final class StripModel: ObservableObject {
    let store: ClipStore
    @Published var query = "" {
        didSet { selection = filtered.first?.id }
    }
    @Published var selection: ClipItem.ID?
    /// Bumped on every show so the view can re-focus the search field.
    @Published private(set) var showToken = 0
    var onActivate: ((ClipItem) -> Void)?

    private var cancellable: AnyCancellable?

    init(store: ClipStore) {
        self.store = store
        cancellable = store.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }
    }

    var filtered: [ClipItem] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return store.items }
        return store.items.filter {
            ($0.text?.localizedCaseInsensitiveContains(q) ?? false)
                || ($0.sourceName?.localizedCaseInsensitiveContains(q) ?? false)
        }
    }

    var selectedItem: ClipItem? {
        let items = filtered
        return items.first { $0.id == selection } ?? items.first
    }

    func moveSelection(by delta: Int) {
        let items = filtered
        guard !items.isEmpty else { return }
        let current = items.firstIndex { $0.id == selection } ?? 0
        selection = items[min(max(current + delta, 0), items.count - 1)].id
    }

    func deleteSelection() {
        let items = filtered
        guard let item = selectedItem, let index = items.firstIndex(of: item) else { return }
        store.delete(item)
        let remaining = filtered
        selection = remaining.isEmpty ? nil : remaining[min(index, remaining.count - 1)].id
    }

    func activateSelection() {
        if let selectedItem { onActivate?(selectedItem) }
    }

    func reset() {
        query = ""
        selection = filtered.first?.id
        showToken += 1
    }
}
