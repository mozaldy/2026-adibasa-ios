import SwiftUI

struct RootTabView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState

        TabView(selection: $state.selectedTab) {
            Tab("Ngobrol", systemImage: "bubble.left.and.text.bubble.right.fill", value: AppTab.ngobrol) {
                NgobrolTabView()
            }

            Tab("Belajar", systemImage: "map.fill", value: AppTab.belajar) {
                BelajarTabView()
            }

            Tab("Kamus", systemImage: "book.closed.fill", value: AppTab.kamus) {
                KamusTabView()
            }

            Tab("Profil", systemImage: "person.crop.circle.fill", value: AppTab.profil) {
                ProfilTabView()
            }
        }
        .tint(AdibasaTheme.brandGreen)
    }
}
