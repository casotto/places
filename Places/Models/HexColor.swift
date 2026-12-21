import SwiftUI
import UIKit

enum HexColor {
    /// Parses "#rrggbb". Anything else gives nil, and the caller falls back.
    static func components(_ hex: String) -> (red: Double, green: Double, blue: Double)? {
        guard hex.wholeMatch(of: #/#[0-9a-fA-F]{6}/#) != nil, let value = UInt32(hex.dropFirst(), radix: 16) else {
            return nil
        }
        return (Double((value >> 16) & 0xFF) / 255, Double((value >> 8) & 0xFF) / 255, Double(value & 0xFF) / 255)
    }

    static func uiColor(_ hex: String) -> UIColor {
        guard let c = components(hex) else { return .systemOrange }
        return UIColor(red: c.red, green: c.green, blue: c.blue, alpha: 1)
    }

    /// White or near-black, whichever reads better on the colour.
    static func textOn(_ hex: String) -> UIColor {
        guard let c = components(hex) else { return .white }
        func linear(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        let luminance = 0.2126 * linear(c.red) + 0.7152 * linear(c.green) + 0.0722 * linear(c.blue)
        return luminance > 0.4 ? UIColor(white: 0.08, alpha: 1) : .white
    }
}

extension Color {
    init(hex: String) {
        self.init(uiColor: HexColor.uiColor(hex))
    }
}
