import SwiftUI

/// What floats over the map: one chip per list (tap to show or hide it), and the
/// buttons that move the camera.
struct MapControls: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .trailing, spacing: 10) {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(model.lists) { list in
                        ListChip(list: list, isOn: model.isVisible(list)) {
                            model.toggle(list)
                        }
                    }
                }
                .padding(.horizontal, 12)
            }
            .scrollIndicators(.hidden)

            VStack(spacing: 0) {
                Button("Show my location", systemImage: "location.fill", action: model.showUser)
                    .accessibilityIdentifier(A11y.locateButton)
                    .frame(width: 44, height: 44)
                Divider().frame(width: 44)
                Button("Show all pins", systemImage: "arrow.up.left.and.arrow.down.right", action: model.showAllPins)
                    .accessibilityIdentifier(A11y.fitButton)
                    .frame(width: 44, height: 44)
            }
            .labelStyle(.iconOnly)
            .background(.regularMaterial, in: .rect(cornerRadius: 10))
            .padding(.trailing, 12)
        }
        .padding(.top, 6)
    }
}

private struct ListChip: View {
    let list: PlaceList
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Circle()
                    .fill(Color(hex: list.accent))
                    .frame(width: 10, height: 10)
                    .opacity(isOn ? 1 : 0.35)
                Text(list.title)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 36)
            .foregroundStyle(isOn ? .primary : .secondary)
            .background(.regularMaterial, in: .capsule)
            .overlay {
                Capsule().strokeBorder(Color(hex: list.accent).opacity(isOn ? 0.9 : 0), lineWidth: 1.5)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(A11y.listChip(list.id))
        .accessibilityLabel(list.title)
        .accessibilityValue(isOn ? "shown" : "hidden")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
