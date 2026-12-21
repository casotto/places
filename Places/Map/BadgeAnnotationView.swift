import MapLibre
import UIKit

/// The annotation behind a place's pin.
final class PinAnnotation: MLNPointAnnotation {
    var pin: MapPin

    init(pin: MapPin) {
        self.pin = pin
        super.init()
        coordinate = pin.coordinate
        title = pin.name
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }
}

/// The annotation behind the "you are here" dot.
final class UserAnnotation: MLNPointAnnotation {}

/// A round badge: the list's colour, with the stop number for a route.
final class BadgeAnnotationView: MLNAnnotationView {
    static let reuseID = "badge"
    private let label = UILabel()

    override init(reuseIdentifier: String?) {
        super.init(reuseIdentifier: reuseIdentifier)
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.6
        addSubview(label)
        layer.borderColor = UIColor.white.cgColor
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.35
        layer.shadowRadius = 3
        layer.shadowOffset = CGSize(width: 0, height: 1)
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    func configure(_ pin: MapPin) {
        let hasBadge = pin.badge != nil
        let size: CGFloat = pin.isSelected ? 42 : (hasBadge ? 30 : 18)
        bounds = CGRect(x: 0, y: 0, width: size, height: size)
        label.frame = bounds.insetBy(dx: 3, dy: 3)
        label.text = pin.badge
        label.font = .systemFont(ofSize: pin.isSelected ? 18 : 14, weight: .bold)
        label.textColor = HexColor.textOn(pin.colorHex)
        backgroundColor = HexColor.uiColor(pin.colorHex)
        layer.cornerRadius = size / 2
        layer.borderWidth = pin.isSelected ? 3 : 2
        layer.zPosition = pin.isSelected ? 10 : 1
        accessibilityIdentifier = "pin.\(pin.id)"
        accessibilityLabel = [pin.badge.map { "Stop \($0)" }, pin.name].compactMap { $0 }.joined(separator: ", ")
    }
}

/// The blue dot for where the phone is.
final class UserAnnotationView: MLNAnnotationView {
    static let reuseID = "user"

    override init(reuseIdentifier: String?) {
        super.init(reuseIdentifier: reuseIdentifier)
        bounds = CGRect(x: 0, y: 0, width: 20, height: 20)
        backgroundColor = .systemBlue
        layer.cornerRadius = 10
        layer.borderColor = UIColor.white.cgColor
        layer.borderWidth = 3
        layer.shadowColor = UIColor.systemBlue.cgColor
        layer.shadowOpacity = 0.5
        layer.shadowRadius = 6
        layer.shadowOffset = .zero
        layer.zPosition = 20
        isUserInteractionEnabled = false
        isAccessibilityElement = true
        accessibilityIdentifier = "pin.user"
        accessibilityLabel = "Your location"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }
}
