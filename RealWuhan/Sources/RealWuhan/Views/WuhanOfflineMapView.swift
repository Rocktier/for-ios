import SwiftUI
import MapKit
#if canImport(UIKit)
import UIKit
#endif
#if canImport(MapLibre)
import MapLibre
#endif

/// Offline vector map of Wuhan rendered from a bundled PMTiles archive.
///
/// The map is intentionally thin: it shows the city basemap plus one symbol
/// per place, and degrades to a plain canvas if the PMTiles resource is
/// missing (e.g. test bundles without the content folder).
///
/// Two complete Protomaps styles ship with the app (light and dark), together
/// with their glyphs and sprites, so the basemap renders with English labels
/// even with no network. Switching appearance swaps the whole style.
#if canImport(MapLibre)
struct WuhanOfflineMapView: UIViewRepresentable {
    let places: [Place]
    /// When set, the map opens centred on this place instead of the whole city.
    var focus: Place? = nil
    /// One-shot user coordinate from `LocationService`. Drawn as a custom
    /// annotation instead of `showsUserLocation` so the app never starts the
    /// continuous location stream promised against in the review notes.
    var userLocation: CLLocation? = nil
    /// Optional offline trip line drawn above the basemap.
    var route: [CLLocationCoordinate2D] = []
    /// 已在 Wuhan Passport 盖章的地点 ID（朱砂红实心 vs 未盖章江水青轮廓）。
    var visitedPlaceIds: Set<String> = []
    /// 三镇快速定位视野（汉口 / 武昌 / 汉阳）。
    var regionFocus: WuhanRegion? = nil
    /// Bumped by the "recenter" button. Only changes when the user taps.
    var recenterRequest: UUID? = nil
    let onTapPlace: (Place) -> Void

    @Environment(\.colorScheme) private var colorScheme

    func makeUIView(context: Context) -> MLNMapView {
        let mapView = MLNMapView(frame: .zero)
        mapView.styleURL = Self.styleURL(for: colorScheme)
        if let coord = focus?.coordinate {
            mapView.setCenter(
                CLLocationCoordinate2D(latitude: coord.latitude, longitude: coord.longitude),
                zoomLevel: 15.5,
                animated: false
            )
            context.coordinator.focusedPlaceId = focus?.id
        } else {
            mapView.setCenter(CLLocationCoordinate2D(latitude: 30.55, longitude: 114.32), zoomLevel: 11, animated: false)
        }
        // ODbL requires visible © OpenStreetMap attribution for the tileset.
        // Protomaps' style already carries the attribution string; keep the
        // native button so it stays on screen without custom UI.
        // Keep the provider logo and attribution visible: nothing in the UI may
        // look hidden or review-specific (Guideline 5.6 feedback).
        mapView.logoView.isHidden = false
        mapView.delegate = context.coordinator
        // 底图样式解析不到（json 或 pmtiles 没进包）时 MapLibre 只画一片灰，
        // 看起来像在慢慢加载。离线地图正是这屏唯一的承诺，落空时必须说出来。
        if mapView.styleURL == nil {
            Self.showBasemapNotice(in: mapView)
        }
        context.coordinator.route = route
        context.coordinator.visitedPlaceIds = visitedPlaceIds
        context.coordinator.colorScheme = colorScheme
        return mapView
    }

    /// 底图缺席时贴在地图区的一段说明。用标签而不是空 View：地图上的列表、
    /// 步行清单和景点针脚仍然可用，只说「底图没了」会把整屏判死。
    static func showBasemapNotice(in mapView: MLNMapView) {
        guard mapView.viewWithTag(basemapNoticeTag) == nil else { return }
        let label = UILabel()
        label.tag = basemapNoticeTag
        label.text = "The offline basemap is missing from this build. Pins, walking lists and place details still work."
        label.numberOfLines = 0
        label.textAlignment = .center
        label.font = .preferredFont(forTextStyle: .footnote)
        label.textColor = .secondaryLabel
        label.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        label.accessibilityIdentifier = "map-basemap-missing"
        mapView.addSubview(label)
    }

    private static let basemapNoticeTag = 8_817

    func updateUIView(_ mapView: MLNMapView, context: Context) {
        context.coordinator.places = places
        context.coordinator.onTapPlace = onTapPlace
        let userChanged = context.coordinator.userLocation?.coordinate.latitude != userLocation?.coordinate.latitude ||
            context.coordinator.userLocation?.coordinate.longitude != userLocation?.coordinate.longitude
        let visitedChanged = context.coordinator.visitedPlaceIds != visitedPlaceIds
        context.coordinator.userLocation = userLocation
        context.coordinator.visitedPlaceIds = visitedPlaceIds
        context.coordinator.route = route
        context.coordinator.syncRoute(mapView)
        context.coordinator.syncLabelsLayer(mapView)
        context.coordinator.syncAnnotations(mapView, force: userChanged || visitedChanged)
        if let focus, focus.id != context.coordinator.focusedPlaceId, let coord = focus.coordinate {
            context.coordinator.focusedPlaceId = focus.id
            mapView.setCenter(
                CLLocationCoordinate2D(latitude: coord.latitude, longitude: coord.longitude),
                zoomLevel: 15.5,
                animated: false
            )
        }
        if let regionFocus, regionFocus != context.coordinator.lastRegionFocus {
            context.coordinator.lastRegionFocus = regionFocus
            mapView.setCenter(Self.regionCenter(regionFocus), zoomLevel: 12.6, animated: true)
        }
        if let request = recenterRequest, request != context.coordinator.lastRecenterRequest {
            context.coordinator.lastRecenterRequest = request
            if let coord = userLocation?.coordinate {
                mapView.setCenter(coord, zoomLevel: 14.5, animated: true)
            } else {
                mapView.setCenter(CLLocationCoordinate2D(latitude: 30.55, longitude: 114.32), zoomLevel: 11, animated: true)
            }
        }
        if context.coordinator.colorScheme != colorScheme {
            context.coordinator.colorScheme = colorScheme
            mapView.styleURL = Self.styleURL(for: colorScheme)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(places: places, onTapPlace: onTapPlace) }

    /// 武汉三镇参考视野中心点（供地图一键视角切换，非地点数据）。
    private static func regionCenter(_ region: WuhanRegion) -> CLLocationCoordinate2D {
        switch region {
        case .hankou: return CLLocationCoordinate2D(latitude: 30.592, longitude: 114.285)
        case .wuchang: return CLLocationCoordinate2D(latitude: 30.545, longitude: 114.345)
        case .hanyang: return CLLocationCoordinate2D(latitude: 30.553, longitude: 114.245)
        }
    }

    /// Bundled PMTiles archive. The content folder may be flattened into the
    /// bundle root or kept under a versioned directory depending on how the
    /// project is generated, so both layouts are checked.
    static func bundledPMTilesURL() -> URL? {
        if let direct = Bundle.main.url(forResource: "wuhan-core", withExtension: "pmtiles") {
            return direct
        }
        guard let root = Bundle.main.resourceURL,
              let entries = try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
        else { return nil }

        for entry in entries where entry.hasDirectoryPath && entry.lastPathComponent.hasPrefix("v") {
            let candidate = entry.appendingPathComponent("wuhan-core.pmtiles")
            if FileManager.default.fileExists(atPath: candidate.path) {
                return candidate
            }
        }
        return nil
    }

    /// Protomaps' own basemap style, generated for English labels in both
    /// themes (`scripts/map/wuhan-{light,dark}.json`). It ships 71 layers
    /// instead of the 11 hand-written ones and uses `name:en`, so the map
    /// matches the rest of this English-first app.
    ///
    /// Only the PMTiles path is substituted at runtime. Glyphs and sprites are
    /// already local `asset://` URLs resolved inside the app bundle, so the map
    /// stays readable with no network at all.
    ///
    /// MapLibre reads local archives only for the `pmtiles://file://<path>`
    /// scheme — `pmtiles://<path>` is parsed as a remote fetch and fails with
    /// "PMTiles header response has no data", which leaves the map blank.
    /// The bundled template already contains the `pmtiles://file://` prefix,
    /// so only the absolute path is substituted here.
    static func styleURL(for scheme: ColorScheme) -> URL? {
        let name = scheme == .dark ? "wuhan-dark" : "wuhan-light"
        guard let template = styleTemplate(named: name) else { return nil }
        guard let pmtiles = bundledPMTilesURL() else { return nil }
        let style = template.replacingOccurrences(
            of: "PLACEHOLDER_PMTILES_PATH",
            with: pmtiles.path
        )
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        let url = dir.appendingPathComponent("\(name).json")
        try? style.data(using: .utf8)?.write(to: url)
        return url
    }

    static func styleTemplate(named name: String) -> String? {
        #if canImport(MapLibre)
        if let url = Bundle.main.url(forResource: name, withExtension: "json", subdirectory: "map") ??
            Bundle.main.url(forResource: name, withExtension: "json") {
            return try? String(contentsOf: url, encoding: .utf8)
        }
        #endif
        return nil
    }

    final class Coordinator: NSObject, MLNMapViewDelegate {
        var route: [CLLocationCoordinate2D] = []

        func mapView(_ mapView: MLNMapView, didFinishLoading style: MLNStyle) {
            syncRoute(mapView)
            syncLabelsLayer(mapView)
        }

        // 样式 URL 存在但解析失败（pmtiles 头读不出来 / CJK 字形缺失）走这条，
        // 和 styleURL == nil 一样得说明，否则用户只会盯着一块灰。
        func mapViewDidFailLoadingMap(_ mapView: MLNMapView, withError error: any Error) {
            WuhanOfflineMapView.showBasemapNotice(in: mapView)
        }

        /// 放大至 12.5 级以上时自动显示地标英文短名（MapLibre 原生碰撞避让，零杂乱重叠）。
        func syncLabelsLayer(_ mapView: MLNMapView) {
            guard let style = mapView.style else { return }
            let features: [MLNPointFeature] = places.compactMap { place in
                guard let coord = place.coordinate else { return nil }
                let feature = MLNPointFeature()
                feature.coordinate = CLLocationCoordinate2D(latitude: coord.latitude, longitude: coord.longitude)
                feature.attributes = ["name": place.name]
                return feature
            }
            let collection = MLNShapeCollectionFeature(shapes: features)
            if let existing = style.source(withIdentifier: "place-labels-source") as? MLNShapeSource {
                existing.shape = collection
                return
            }
            let source = MLNShapeSource(identifier: "place-labels-source", shape: collection, options: nil)
            style.addSource(source)
            let layer = MLNSymbolStyleLayer(identifier: "place-labels-layer", source: source)
            layer.text = NSExpression(forKeyPath: "name")
            layer.textFontSize = NSExpression(forConstantValue: 11)
            layer.textOffset = NSExpression(forConstantValue: NSValue(cgVector: CGVector(dx: 0, dy: 1.25)))
            layer.textColor = NSExpression(forConstantValue: colorScheme == .dark ? UIColor.white : UIColor(red: 0.12, green: 0.11, blue: 0.09, alpha: 1))
            layer.textHaloColor = NSExpression(forConstantValue: colorScheme == .dark ? UIColor(white: 0.08, alpha: 0.85) : UIColor(white: 0.98, alpha: 0.9))
            layer.textHaloWidth = NSExpression(forConstantValue: 1.5)
            layer.minimumZoomLevel = 12.5
            style.addLayer(layer)
        }

        func syncRoute(_ mapView: MLNMapView) {
            guard let style = mapView.style else { return }
            if let existing = style.layer(withIdentifier: "trip-route-line") {
                style.removeLayer(existing)
            }
            if let existing = style.source(withIdentifier: "trip-route") {
                style.removeSource(existing)
            }
            guard route.count > 1 else { return }
            let feature = route.withUnsafeBufferPointer { buffer in
                MLNPolylineFeature(coordinates: buffer.baseAddress!, count: UInt(buffer.count))
            }
            let source = MLNShapeSource(identifier: "trip-route", shape: feature, options: nil)
            style.addSource(source)
            let layer = MLNLineStyleLayer(identifier: "trip-route-line", source: source)
            layer.lineColor = NSExpression(forConstantValue: UIColor(DesignSystem.accent))
            layer.lineWidth = NSExpression(forConstantValue: 3)
            layer.lineCap = NSExpression(forConstantValue: "round")
            style.addLayer(layer)
        }

        var places: [Place]
        var onTapPlace: (Place) -> Void
        var colorScheme: ColorScheme = .light
        var focusedPlaceId: String?
        var userLocation: CLLocation?
        var visitedPlaceIds: Set<String> = []
        var lastRegionFocus: WuhanRegion?
        var lastRecenterRequest: UUID?
        private var placedIds = Set<String>()

        init(places: [Place], onTapPlace: @escaping (Place) -> Void) {
            self.places = places
            self.onTapPlace = onTapPlace
        }

        /// Sentinel subtitle for the single-fix blue dot. Content slugs never
        /// use this value, so it cannot collide with a real place.
        private static let userAnnotationId = "__user_location__"

        func syncAnnotations(_ mapView: MLNMapView, force: Bool = false) {
            var wanted = Set(places.map(\.id))
            if userLocation != nil { wanted.insert(Self.userAnnotationId) }
            guard force || wanted != placedIds else { return }
            placedIds = wanted
            if let existing = mapView.annotations as? [MLNPointAnnotation] {
                mapView.removeAnnotations(existing)
            }
            for place in places {
                guard let coord = place.coordinate else { continue }
                let point = MLNPointAnnotation()
                point.coordinate = CLLocationCoordinate2D(latitude: coord.latitude, longitude: coord.longitude)
                point.title = place.name
                point.subtitle = place.id
                mapView.addAnnotation(point)
            }
            if let coord = userLocation?.coordinate {
                let point = MLNPointAnnotation()
                point.coordinate = coord
                point.title = "You are here"
                point.subtitle = Self.userAnnotationId
                mapView.addAnnotation(point)
            }
        }

        /// Category-tinted circular pin for places; white-ringed blue dot for
        /// the one-shot user position.
        func mapView(_ mapView: MLNMapView, imageFor annotation: MLNAnnotation) -> MLNAnnotationImage? {
            guard let point = annotation as? MLNPointAnnotation,
                  let id = point.subtitle else { return nil }
            if id == Self.userAnnotationId {
                return MLNAnnotationImage(
                    image: Self.circleImage(fill: .systemBlue, ring: .white, diameter: 13),
                    reuseIdentifier: Self.userAnnotationId
                )
            }
            let place = places.first(where: { $0.id == id })
            let visited = visitedPlaceIds.contains(id)
            if visited {
                return MLNAnnotationImage(
                    image: Self.circleImage(fill: DesignSystem.uiAccent, ring: .white, diameter: 16),
                    reuseIdentifier: "place-visited"
                )
            }
            let category = place?.category ?? "default"
            return MLNAnnotationImage(
                image: Self.hollowPinImage(stroke: Self.pinColor(for: place?.category), diameter: 15),
                reuseIdentifier: "place-unvisited-\(category)"
            )
        }

        func mapView(_ mapView: MLNMapView, didSelect annotation: MLNAnnotation) {
            // Deselect immediately. MapLibre otherwise keeps the annotation
            // selected and a second tap on the same pin fires nothing.
            mapView.deselectAnnotation(annotation, animated: false)
            guard let id = annotation.subtitle, id != Self.userAnnotationId,
                  let place = places.first(where: { $0.id == id }) else { return }
            onTapPlace(place)
        }

        private static func pinColor(for category: String?) -> UIColor {
            switch category?.lowercased() {
            case "landmark", "museum", "temple", "historic-street":
                return DesignSystem.uiAccent
            case "food-street", "market":
                return DesignSystem.uiColor(DesignSystem.Palette.warning)
            default:
                return DesignSystem.uiColor(DesignSystem.Palette.river)
            }
        }

        private static func hollowPinImage(stroke: UIColor, diameter: CGFloat) -> UIImage {
            let outer = diameter + 4
            let renderer = UIGraphicsImageRenderer(size: CGSize(width: outer, height: outer))
            return renderer.image { _ in
                UIColor.white.setFill()
                UIBezierPath(ovalIn: CGRect(x: 1, y: 1, width: outer - 2, height: outer - 2)).fill()
                stroke.setStroke()
                let ring = UIBezierPath(ovalIn: CGRect(x: 3, y: 3, width: diameter - 2, height: diameter - 2))
                ring.lineWidth = 3.0
                ring.stroke()
            }
        }

        private static func circleImage(fill: UIColor, ring: UIColor, diameter: CGFloat) -> UIImage {
            let outer = diameter + 4
            let renderer = UIGraphicsImageRenderer(size: CGSize(width: outer, height: outer))
            return renderer.image { _ in
                ring.setFill()
                UIBezierPath(ovalIn: CGRect(x: 0, y: 0, width: outer, height: outer)).fill()
                fill.setFill()
                UIBezierPath(ovalIn: CGRect(x: 2, y: 2, width: diameter, height: diameter)).fill()
            }
        }
    }
}

#else
/// Fallback when MapLibre is unavailable (e.g. `swift test` on macOS runners).
struct WuhanOfflineMapView: UIViewRepresentable {
    let places: [Place]
    var focus: Place? = nil
    var userLocation: CLLocation? = nil
    /// Optional offline trip line drawn above the basemap.
    var route: [CLLocationCoordinate2D] = []
    var visitedPlaceIds: Set<String> = []
    var regionFocus: WuhanRegion? = nil
    var recenterRequest: UUID? = nil
    let onTapPlace: (Place) -> Void

    func makeUIView(context: Context) -> UIView { UIView() }
    func updateUIView(_ uiView: UIView, context: Context) {}
}
#endif
