import ScrechKit

struct EditingMessageBar: View {
    let cancelAction: () -> Void
    
    var body: some View {
        HStack {
            Label("Sending replaces this message and everything after it", systemImage: "pencil")
            
            Spacer()
            
            Button("Cancel", action: cancelAction)
                .buttonStyle(.plain)
                .bold()
        }
        .footnote()
        .secondary()
        .padding(.horizontal)
    }
}
