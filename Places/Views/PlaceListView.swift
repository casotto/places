import SwiftUI

/// The panel's first screen: what is shown, the places, and the route links.
struct PlaceListView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if model.entries.isEmpty {
                ContentUnavailableView(
                    model.lists.isEmpty ? "No lists yet" : "No lists shown",
                    systemImage: "map",
                    description: Text(model.lists.isEmpty
                        ? "Lists arrive from the tower when it can be reached."
                        : "Tap a list above the map to show it.")
                )
                .accessibilityIdentifier(A11y.emptyState)
            } else {
                places
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.title3.bold())
                    .lineLimit(1)
                    .accessibilityIdentifier(A11y.panelTitle)
                    .accessibilityAddTraits(.isHeader)
                Text(summary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier(A11y.panelSummary)
                Text(model.syncStatusText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier(A11y.syncStatus)
            }
            Spacer()
            Button("Settings", systemImage: "gearshape") {
                model.path.append(.settings)
            }
            .labelStyle(.iconOnly)
            .frame(width: 44, height: 44)
            .accessibilityIdentifier(A11y.settingsButton)
        }
        .padding(.horizontal, 16)
        .padding(.top, 22)
        .padding(.bottom, 8)
    }

    private var places: some View {
        List {
            Picker("Order", selection: sortBinding) {
                Text(model.visibleLists.contains { $0.kind == .route } ? "Route order" : "List order")
                    .tag(AppModel.SortMode.listOrder)
                Text("Nearest first").tag(AppModel.SortMode.nearest)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier(A11y.sortPicker)
            .listRowSeparator(.hidden)

            if model.sortMode == .nearest, model.location.coordinate == nil {
                Text(model.location.isDenied
                    ? "Location is off for Places. Turn it on in Settings to sort by distance."
                    : "Waiting for your location…")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            ForEach(model.entries) { entry in
                Button {
                    model.select(entry.ref)
                } label: {
                    PlaceRow(entry: entry)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(A11y.row(entry.list.id, entry.place.id))
            }

            ForEach(model.visibleLists.filter { $0.kind == .route }) { list in
                routeLinks(for: list)
            }

            ForEach(model.visibleLists) { list in
                if let credit = list.credit {
                    Text(credit)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .listRowSeparator(.hidden)
                }
            }
        }
        .listStyle(.plain)
    }

    @ViewBuilder
    private func routeLinks(for list: PlaceList) -> some View {
        let legs = MapsLinks.routeLegs(list.orderedPlaces)
        ForEach(legs) { leg in
            Button {
                openURL(leg.url)
            } label: {
                Label(
                    legs.count == 1
                        ? "Walk the route in Google Maps"
                        : "Walk stops \(leg.firstStop)–\(leg.lastStop) in Google Maps",
                    systemImage: "figure.walk"
                )
            }
            .accessibilityIdentifier(A11y.routeLeg(leg.firstStop))
        }
    }

    private var sortBinding: Binding<AppModel.SortMode> {
        Binding { model.sortMode } set: { model.setSort($0) }
    }

    private var title: String {
        let visible = model.visibleLists
        switch visible.count {
        case 0: return model.lists.isEmpty ? "Places" : "No lists shown"
        case 1: return visible[0].title
        default: return "\(visible.count) lists"
        }
    }

    private var summary: String {
        let visible = model.visibleLists
        switch visible.count {
        case 0: return "Nothing on the map"
        case 1: return visible[0].summaryLine
        default: return "\(model.entries.count) places"
        }
    }
}

private struct PlaceRow: View {
    let entry: PlaceEntry

    var body: some View {
        HStack(spacing: 12) {
            PlaceBadge(entry: entry, size: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.place.name)
                    .font(.body.weight(.medium))
                if let blurb = entry.place.blurb {
                    Text(blurb)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            if let distance = entry.distance {
                Text(Geo.format(metres: distance))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
