import SwiftUI

/// One place: its photo, what to know, how to get there, and its long reads.
struct PlaceDetailView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    let entry: PlaceEntry

    private var place: Place { entry.place }
    private var accent: Color { Color(hex: entry.colorHex) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let url = model.cache.photoURL(listID: entry.list.id, place: place),
                   let image = PhotoLoader.image(at: url) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 240)
                        .clipShape(.rect(cornerRadius: 12))
                        .accessibilityIdentifier(A11y.detailPhoto)
                        .accessibilityLabel("Photo of \(place.name)")
                }

                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    PlaceBadge(entry: entry, size: 32)
                    Text(place.name)
                        .font(.title2.bold())
                        .accessibilityIdentifier(A11y.detailName)
                        .accessibilityAddTraits(.isHeader)
                }

                if let blurb = place.blurb {
                    Text(blurb).font(.body)
                }

                if let note = place.note {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Good to know")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(note)
                            .font(.callout)
                            .accessibilityIdentifier(A11y.detailNote)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(accent.opacity(0.16), in: .rect(cornerRadius: 10))
                }

                if place.address != nil || entry.distance != nil {
                    HStack {
                        if let address = place.address {
                            Label(address, systemImage: "mappin.and.ellipse")
                        }
                        Spacer()
                        if let distance = entry.distance {
                            Text("\(Geo.format(metres: distance)) away")
                                .monospacedDigit()
                                .accessibilityIdentifier(A11y.detailDistance)
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }

                HStack(spacing: 10) {
                    if let url = MapsLinks.walk(to: place) {
                        Button("Walk there", systemImage: "figure.walk") { openURL(url) }
                            .buttonStyle(.borderedProminent)
                            .accessibilityIdentifier(A11y.detailDirections)
                    }
                    if let url = MapsLinks.search(place) {
                        Button("Google Maps", systemImage: "arrow.up.forward.app") { openURL(url) }
                            .buttonStyle(.bordered)
                            .accessibilityIdentifier(A11y.detailOpenInMaps)
                    }
                }
                .controlSize(.large)

                neighbours

                ForEach(Array((place.sections ?? []).enumerated()), id: \.offset) { index, section in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(section.title)
                            .font(.headline)
                            .accessibilityAddTraits(.isHeader)
                        Text(section.text)
                            .font(.body)
                            .accessibilityIdentifier(A11y.detailSection(index))
                    }
                    .padding(.top, 4)
                }

            }
            .padding(16)
        }
        // A new place starts at its top, not where the last one was scrolled to.
        .id(entry.id)
        .navigationTitle(entry.list.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private var neighbours: some View {
        let previous = model.neighbour(of: entry.ref, offset: -1)
        let next = model.neighbour(of: entry.ref, offset: 1)
        if previous != nil || next != nil {
            HStack {
                if let previous {
                    Button {
                        model.select(previous.ref)
                    } label: {
                        Label("\(previous.badge ?? "") \(previous.place.name)", systemImage: "chevron.left")
                            .lineLimit(1)
                    }
                    .accessibilityIdentifier(A11y.detailPrevious)
                }
                Spacer()
                if let next {
                    Button {
                        model.select(next.ref)
                    } label: {
                        Label("\(next.badge ?? "") \(next.place.name)", systemImage: "chevron.right")
                            .labelStyle(TrailingIconLabelStyle())
                            .lineLimit(1)
                    }
                    .accessibilityIdentifier(A11y.detailNext)
                }
            }
            .font(.subheadline.weight(.medium))
            .padding(.top, 8)
        }
    }
}

private struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.title
            configuration.icon
        }
    }
}
