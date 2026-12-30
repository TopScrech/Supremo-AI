import ScrechKit

struct MarkdownTableView: View {
    private let rows: [[String]]
    
    init(_ rows: [[String]]) {
        self.rows = rows
    }
    
    var body: some View {
        ScrollView(.horizontal) {
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 20, verticalSpacing: 8) {
                ForEach(rows.enumerated(), id: \.offset) { row in
                    GridRow {
                        ForEach(row.element.enumerated(), id: \.offset) {
                            MarkdownText($0.element)
                                .bold(row.offset == 0)
                        }
                    }
                    
                    if row.offset < rows.count - 1 {
                        Divider()
                    }
                }
            }
            .callout()
            .padding(12)
        }
        .scrollIndicators(.hidden)
        .background(.fill.quaternary, in: .rect(cornerRadius: 12))
    }
}
