import SwiftUI

struct StripView: View {
    @ObservedObject var model: StripModel
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search", text: $model.query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .focused($searchFocused)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 8).fill(.quaternary))
            .frame(maxWidth: 360)
            .frame(maxWidth: .infinity, alignment: .leading)

            cards
        }
        .padding(14)
        .onChange(of: model.showToken) { _, _ in
            // The panel only becomes key after this render pass, so focus on the next turn.
            DispatchQueue.main.async { searchFocused = true }
        }
    }

    @ViewBuilder private var cards: some View {
        let items = model.filtered
        if items.isEmpty {
            Text(model.query.isEmpty ? "Nothing copied yet" : "No matches")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            let selected = model.selectedItem?.id
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(items) { item in
                            ClipCard(item: item, image: model.store.image(for: item), isSelected: item.id == selected)
                                .id(item.id)
                                // Simultaneous so the first click selects without waiting out the double-click interval.
                                .onTapGesture(count: 2) { model.activateSelection() }
                                .simultaneousGesture(TapGesture().onEnded { model.selection = item.id })
                        }
                    }
                    .padding(.vertical, 3)
                    .padding(.horizontal, 3)
                }
                .onChange(of: model.selection) { _, id in
                    guard let id else { return }
                    withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(id, anchor: .center) }
                }
            }
        }
    }
}
