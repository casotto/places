import SwiftUI

/// The sheet over the map: the place list, and what opens from it.
struct PanelView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $model.path) {
            PlaceListView()
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: PanelRoute.self) { route in
                    switch route {
                    case .place(let ref):
                        if let entry = model.entry(ref) {
                            PlaceDetailView(entry: entry)
                        } else {
                            ContentUnavailableView("This place is no longer in the list", systemImage: "mappin.slash")
                        }
                    case .settings:
                        SettingsView()
                    }
                }
        }
    }
}
