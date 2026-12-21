import SwiftUI

/// The same badge the map draws: the list's colour, and the stop number for a route.
struct PlaceBadge: View {
    let entry: PlaceEntry
    var size: CGFloat = 30

    var body: some View {
        ZStack {
            Circle().fill(Color(hex: entry.colorHex))
            if let badge = entry.badge {
                Text(badge)
                    .font(.system(size: size * 0.46, weight: .bold))
                    .foregroundStyle(Color(uiColor: HexColor.textOn(entry.colorHex)))
                    .minimumScaleFactor(0.6)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(entry.badge == nil)
        .accessibilityLabel(entry.badge.map { "Stop \($0)" } ?? "")
    }
}
