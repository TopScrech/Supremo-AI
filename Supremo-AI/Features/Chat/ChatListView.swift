import SwiftUI
import FanControlAd

struct ChatListView: View {
    @Environment(ChatAppModel.self) private var appModel
    
    @Binding var showSettings: Bool
    
    var body: some View {
        @Bindable var appModel = appModel
        
        List(selection: $appModel.selectedChatID) {
            Section {
                FanControlAdView(source: "supremo-ai")
            }
            
            ForEach(appModel.filteredChats) {
                ChatCard($0)
                    .tag($0.id)
            }
            .onDelete(perform: appModel.deleteChats)
        }
        .navigationTitle("Chats")
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem {
                Button("Settings", systemImage: "gear") {
                    showSettings = true
                }
            }
#if !os(macOS)
            ToolbarItem(placement: .bottomBar) {
                TextField("  Search chats", text: $appModel.searchText)
            }
#if !os(visionOS)
            ToolbarSpacer(.fixed, placement: .bottomBar)
#endif
            ToolbarItem(placement: .bottomBar) {
                Button("New Chat", systemImage: "plus", action: appModel.createChat)
            }
#endif
        }
    }
}
