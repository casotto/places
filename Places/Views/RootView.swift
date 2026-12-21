import SwiftUI

/// The whole app: a full-screen map with the list chips on top, and the panel
/// (list, place, settings) as a sheet that never goes away.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        @Bindable var model = model
        GeometryReader { geometry in
            PlacesMapView(
                pins: pins,
                routes: routes,
                user: model.location.coordinate,
                styleURL: MapStyle.url(dark: colorScheme == .dark),
                bottomInset: bottomInset(in: geometry.size.height + geometry.safeAreaInsets.top + geometry.safeAreaInsets.bottom),
                cameraRequest: model.cameraRequest,
                onSelect: select(pinID:)
            )
            .ignoresSafeArea()
            .overlay(alignment: .top) {
                MapControls()
            }
        }
        .sheet(isPresented: .constant(true)) {
            PanelView()
                .presentationDetents([AppModel.peekDetent, .medium, .large], selection: $model.detent)
                .presentationBackgroundInteraction(.enabled(upThrough: .medium))
                .presentationDragIndicator(.visible)
                .interactiveDismissDisabled()
        }
    }

    private var pins: [MapPin] {
        let selected = model.selection?.pinID
        return model.entries.map { entry in
            MapPin(id: entry.id, latitude: entry.place.lat, longitude: entry.place.lon, badge: entry.badge,
                   colorHex: entry.colorHex, name: entry.place.name, isSelected: entry.id == selected)
        }
    }

    private var routes: [MapRoute] {
        model.visibleLists.filter { $0.kind == .route }.map { list in
            MapRoute(id: list.id, colorHex: list.accent, points: list.orderedPlaces.map { [$0.lat, $0.lon] })
        }
    }

    /// How much of the map the panel covers. At the large detent the map is hidden
    /// anyway, so it keeps the medium value and does not jump.
    private func bottomInset(in height: CGFloat) -> CGFloat {
        model.detent == AppModel.peekDetent ? 150 : height * 0.5 + 24
    }

    private func select(pinID: String) {
        guard let entry = model.entries.first(where: { $0.id == pinID }) else { return }
        model.select(entry.ref)
    }
}
