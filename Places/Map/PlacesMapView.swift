import CoreLocation
import MapLibre
import SwiftUI

/// The MapLibre map: pins, route lines, the user's dot. SwiftUI hands it plain
/// values; the coordinator works out what changed and tells MapLibre.
struct PlacesMapView: UIViewRepresentable {
    var pins: [MapPin]
    var routes: [MapRoute]
    var user: CLLocationCoordinate2D?
    var styleURL: URL
    /// Height the panel covers at the bottom, so the map centres above it.
    var bottomInset: CGFloat
    var cameraRequest: CameraRequest?
    var onSelect: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onSelect: onSelect)
    }

    func makeUIView(context: Context) -> MLNMapView {
        let map = MLNMapView(frame: .zero, styleURL: styleURL)
        map.delegate = context.coordinator
        map.automaticallyAdjustsContentInset = false
        map.logoView.isHidden = true
        map.compassView.isHidden = true
        map.attributionButtonPosition = .topLeft
        map.attributionButtonMargins = CGPoint(x: 14, y: 112)
        map.isRotateEnabled = false
        map.isPitchEnabled = false
        map.accessibilityIdentifier = A11y.map
        // Midtown, until the first pins arrive.
        map.setCenter(CLLocationCoordinate2D(latitude: 40.758, longitude: -73.979), zoomLevel: 12, animated: false)
        return map
    }

    func updateUIView(_ map: MLNMapView, context: Context) {
        let coordinator = context.coordinator
        coordinator.onSelect = onSelect
        if map.styleURL != styleURL {
            map.styleURL = styleURL
        }
        coordinator.bottomInset = bottomInset
        coordinator.apply(pins: pins, to: map)
        coordinator.apply(routes: routes, to: map)
        coordinator.apply(user: user, to: map)
        coordinator.apply(cameraRequest, to: map)
    }

    @MainActor
    final class Coordinator: NSObject, @preconcurrency MLNMapViewDelegate {
        var onSelect: (String) -> Void
        var bottomInset: CGFloat = 0

        private var pins: [MapPin] = []
        private var annotations: [String: PinAnnotation] = [:]
        private var routes: [MapRoute] = []
        private var drawnRouteIDs: [String] = []
        private var userAnnotation: UserAnnotation?
        private var lastCameraRequestID: UUID?
        private var pendingCameraRequest: CameraRequest?
        private var hasFitted = false
        private var styleLoaded = false

        init(onSelect: @escaping (String) -> Void) {
            self.onSelect = onSelect
        }

        // MARK: Pins

        func apply(pins new: [MapPin], to map: MLNMapView) {
            guard new != pins else { return }
            let samePlaces = new.map(\.id) == pins.map(\.id)
                && zip(new, pins).allSatisfy { $0.latitude == $1.latitude && $0.longitude == $1.longitude }
            pins = new
            if samePlaces {
                // Only looks changed (selection, colour): restyle the views in place.
                for pin in new {
                    guard let annotation = annotations[pin.id] else { continue }
                    annotation.pin = pin
                    (map.view(for: annotation) as? BadgeAnnotationView)?.configure(pin)
                }
            } else {
                map.removeAnnotations(Array(annotations.values))
                annotations = Dictionary(uniqueKeysWithValues: new.map { ($0.id, PinAnnotation(pin: $0)) })
                map.addAnnotations(new.compactMap { annotations[$0.id] })
                if !hasFitted { fit(map, animated: false) }
            }
        }

        // MARK: Routes

        func apply(routes new: [MapRoute], to map: MLNMapView) {
            guard new != routes else { return }
            routes = new
            drawRoutes(on: map)
        }

        private func drawRoutes(on map: MLNMapView) {
            guard styleLoaded, let style = map.style else { return }
            for id in drawnRouteIDs {
                for layerID in ["route-line-\(id)", "route-casing-\(id)"] {
                    if let layer = style.layer(withIdentifier: layerID) { style.removeLayer(layer) }
                }
                if let source = style.source(withIdentifier: "route-\(id)") { style.removeSource(source) }
            }
            drawnRouteIDs = []
            for route in routes where route.points.count >= 2 {
                var coordinates = route.coordinates
                let line = MLNPolylineFeature(coordinates: &coordinates, count: UInt(coordinates.count))
                let source = MLNShapeSource(identifier: "route-\(route.id)", shape: line, options: nil)
                style.addSource(source)
                // A dark casing under the coloured stroke, so the line reads over any map.
                let casing = MLNLineStyleLayer(identifier: "route-casing-\(route.id)", source: source)
                casing.lineColor = NSExpression(forConstantValue: UIColor(white: 0.05, alpha: 0.7))
                casing.lineWidth = NSExpression(forConstantValue: 7)
                casing.lineCap = NSExpression(forConstantValue: "round")
                casing.lineJoin = NSExpression(forConstantValue: "round")
                style.addLayer(casing)
                let stroke = MLNLineStyleLayer(identifier: "route-line-\(route.id)", source: source)
                stroke.lineColor = NSExpression(forConstantValue: HexColor.uiColor(route.colorHex))
                stroke.lineWidth = NSExpression(forConstantValue: 4)
                stroke.lineCap = NSExpression(forConstantValue: "round")
                stroke.lineJoin = NSExpression(forConstantValue: "round")
                style.addLayer(stroke)
                drawnRouteIDs.append(route.id)
            }
        }

        // MARK: User

        func apply(user: CLLocationCoordinate2D?, to map: MLNMapView) {
            guard let user else {
                if let existing = userAnnotation {
                    map.removeAnnotation(existing)
                    userAnnotation = nil
                }
                return
            }
            if let existing = userAnnotation {
                if existing.coordinate.latitude != user.latitude || existing.coordinate.longitude != user.longitude {
                    existing.coordinate = user
                }
            } else {
                let annotation = UserAnnotation()
                annotation.coordinate = user
                annotation.title = "Your location"
                userAnnotation = annotation
                map.addAnnotation(annotation)
            }
        }

        // MARK: Camera

        func apply(_ request: CameraRequest?, to map: MLNMapView) {
            guard let request, request.id != lastCameraRequestID else { return }
            lastCameraRequestID = request.id
            guard map.bounds.width > 0 else {
                pendingCameraRequest = request
                return
            }
            perform(request, on: map)
        }

        private func perform(_ request: CameraRequest, on map: MLNMapView) {
            switch request.target {
            case .fitPins:
                fit(map, animated: true)
            case .place(let ref):
                guard let pin = pins.first(where: { $0.id == ref.pinID }) else { return }
                centre(map, on: pin.coordinate)
            case .user:
                guard let user = userAnnotation?.coordinate else { return }
                centre(map, on: user)
            }
        }

        private var padding: UIEdgeInsets {
            UIEdgeInsets(top: 130, left: 44, bottom: bottomInset + 36, right: 44)
        }

        private func centre(_ map: MLNMapView, on coordinate: CLLocationCoordinate2D) {
            let camera = MLNMapCamera(lookingAtCenter: coordinate, altitude: map.camera.altitude, pitch: 0, heading: 0)
            if map.zoomLevel < 15 {
                // Close enough to tell one block from the next.
                camera.altitude = 2200
            }
            map.setCamera(camera, withDuration: UIView.areAnimationsEnabled ? 0.5 : 0,
                          animationTimingFunction: CAMediaTimingFunction(name: .easeInEaseOut),
                          edgePadding: UIEdgeInsets(top: 100, left: 0, bottom: bottomInset, right: 0),
                          completionHandler: nil)
        }

        private func fit(_ map: MLNMapView, animated: Bool) {
            guard !pins.isEmpty, map.bounds.width > 0 else { return }
            hasFitted = true
            let lats = pins.map(\.latitude), lons = pins.map(\.longitude)
            guard let south = lats.min(), let north = lats.max(), let west = lons.min(), let east = lons.max() else { return }
            if north - south < 0.0005, east - west < 0.0005 {
                centre(map, on: CLLocationCoordinate2D(latitude: south, longitude: west))
                return
            }
            let bounds = MLNCoordinateBounds(
                sw: CLLocationCoordinate2D(latitude: south, longitude: west),
                ne: CLLocationCoordinate2D(latitude: north, longitude: east))
            map.setVisibleCoordinateBounds(bounds, edgePadding: padding,
                                           animated: animated && UIView.areAnimationsEnabled, completionHandler: nil)
        }

        // MARK: MLNMapViewDelegate

        func mapView(_ mapView: MLNMapView, didFinishLoading style: MLNStyle) {
            styleLoaded = true
            drawnRouteIDs = []
            drawRoutes(on: mapView)
            if let pending = pendingCameraRequest {
                pendingCameraRequest = nil
                perform(pending, on: mapView)
            } else if !hasFitted {
                fit(mapView, animated: false)
            }
        }

        func mapView(_ mapView: MLNMapView, viewFor annotation: MLNAnnotation) -> MLNAnnotationView? {
            if annotation is UserAnnotation {
                return mapView.dequeueReusableAnnotationView(withIdentifier: UserAnnotationView.reuseID)
                    ?? UserAnnotationView(reuseIdentifier: UserAnnotationView.reuseID)
            }
            guard let pinAnnotation = annotation as? PinAnnotation else { return nil }
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: BadgeAnnotationView.reuseID) as? BadgeAnnotationView
                ?? BadgeAnnotationView(reuseIdentifier: BadgeAnnotationView.reuseID)
            view.configure(pinAnnotation.pin)
            return view
        }

        func mapView(_ mapView: MLNMapView, annotationCanShowCallout annotation: MLNAnnotation) -> Bool {
            false
        }

        func mapView(_ mapView: MLNMapView, didSelect annotation: MLNAnnotation) {
            // The app draws the selection itself (a larger badge), so MapLibre's own
            // selection is cleared at once; otherwise a second tap would do nothing.
            mapView.deselectAnnotation(annotation, animated: false)
            guard let pinAnnotation = annotation as? PinAnnotation else { return }
            onSelect(pinAnnotation.pin.id)
        }
    }
}
