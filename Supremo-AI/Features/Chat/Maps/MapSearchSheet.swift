import ScrechKit

/// A larger map that can be moved, unlike the one in the transcript
struct MapSearchSheet: View {
    @Environment(\.dismiss) private var dismiss
    
    private let search: MapSearch
    @State private var selection: UUID?
    
    init(_ search: MapSearch, selection: UUID?) {
        self.search = search
        _selection = State(initialValue: selection)
    }
    
    var body: some View {
        NavigationStack {
            MapSearchMap(search, selection: $selection)
                .safeAreaInset(edge: .bottom) {
                    if let place = search.places?.first(where: { $0.id == selection }) {
                        MapPlaceRow(place)
                            .padding()
                            .background(.regularMaterial, in: .rect(cornerRadius: 20))
                            .padding()
                    }
                }
                .navigationTitle(search.request.title)
                .toolbarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close", systemImage: "xmark") {
                            dismiss()
                        }
                    }
                }
        }
#if os(macOS)
        .frame(minWidth: 600, minHeight: 450)
#endif
    }
}
