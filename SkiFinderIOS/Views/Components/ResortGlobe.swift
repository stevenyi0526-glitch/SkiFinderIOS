import SwiftUI
import MapKit

/// 3D globe-style view of a resort. Cesium isn't available on iOS without a
/// heavy WebView shim, so we use MapKit's hybrid satellite imagery with a
/// pitched camera (3D mountain perspective). Adds a red resort pin and a blue
/// airport pin matching the web's CesiumGlobe.
struct ResortGlobe: UIViewRepresentable {
    let resort: Resort
    var is3D: Bool = true

    func makeCoordinator() -> Coordinator { Coordinator(resort: resort, is3D: is3D) }

    func makeUIView(context: Context) -> MKMapView {
        // FramingMapView calls back on layoutSubviews — the only hook that's
        // GUARANTEED to run once the view has real bounds. The delegate's
        // `mapViewDidFinishLoadingMap` does NOT fire when tiles are already
        // cached (e.g. toggling 2D→3D recreates the view over cached tiles),
        // and `updateUIView` runs before layout — both left the initial camera
        // unset, so the resort "disappeared" from the recreated 3D view.
        let map = FramingMapView()
        map.onLayout = { [weak coordinator = context.coordinator] m in
            // Once the camera has been applied, detach the hook — no need to
            // re-check on every subsequent layout pass.
            if coordinator?.applyInitialCamera(m) == true {
                (m as? FramingMapView)?.onLayout = nil
            }
        }
        map.showsCompass = true
        map.showsScale = true
        map.delegate = context.coordinator

        let resortPin = MKPointAnnotation()
        resortPin.coordinate = CLLocationCoordinate2D(latitude: resort.latitude, longitude: resort.longitude)
        resortPin.title = resort.name
        map.addAnnotation(resortPin)

        if resort.airport_latitude != 0 && resort.airport_longitude != 0 {
            let ap = AirportAnnotation()
            ap.coordinate = CLLocationCoordinate2D(latitude: resort.airport_latitude, longitude: resort.airport_longitude)
            ap.title = resort.airport_code.isEmpty ? resort.airport_name : "✈ \(resort.airport_code)"
            ap.subtitle = resort.airport_name
            map.addAnnotation(ap)
        }

        // 3D: hybrid satellite + realistic elevation. 2D: flat standard map.
        map.preferredConfiguration = is3D
            ? MKHybridMapConfiguration(elevationStyle: .realistic)
            : MKStandardMapConfiguration(elevationStyle: .flat)

        if is3D {
            // Cap only how far OUT the user can zoom — MapKit auto-flattens the
            // pitch (looks 2D) toward globe scale. Zooming IN is unrestricted by
            // choice: very close up the terrain relief exceeds the elevation
            // mesh's resolution and the view reads flatter, but users preferred
            // that trade-off over a hard zoom floor.
            map.setCameraZoomRange(
                MKMapView.CameraZoomRange(maxCenterCoordinateDistance: 90000),
                animated: false)
        }
        return map
    }

    func updateUIView(_ uiView: MKMapView, context: Context) {
        // Frame the resort only once the map has a real size. Setting a pitched
        // 3D camera in makeUIView (before layout) doesn't take effect, which left
        // the resort off-screen until the user zoomed. Applying here (after
        // layout) and again from `mapViewDidFinishLoadingMap` frames it on first
        // display — and after a 2D⇄3D swap, which recreates this view fresh.
        context.coordinator.applyInitialCamera(uiView)
    }

    class AirportAnnotation: MKPointAnnotation {}

    /// MKMapView that reports layout passes — used to apply the initial camera
    /// at the first moment the view actually has a size.
    final class FramingMapView: MKMapView {
        var onLayout: ((MKMapView) -> Void)?
        override func layoutSubviews() {
            super.layoutSubviews()
            onLayout?(self)
        }
    }

    class Coordinator: NSObject, MKMapViewDelegate {
        let resort: Resort
        let is3D: Bool
        private var didFrame = false

        init(resort: Resort, is3D: Bool) {
            self.resort = resort
            self.is3D = is3D
        }

        /// Returns true once the camera has been applied (map had real bounds).
        @discardableResult
        func applyInitialCamera(_ map: MKMapView) -> Bool {
            if didFrame { return true }
            guard map.bounds.width > 0, map.bounds.height > 0 else { return false }
            didFrame = true
            let target = CLLocationCoordinate2D(latitude: resort.latitude, longitude: resort.longitude)
            if is3D {
                // Cinematic pitched camera (~9km altitude) looking north at the resort.
                let eye = CLLocationCoordinate2D(latitude: resort.latitude - 0.04, longitude: resort.longitude)
                let camera = MKMapCamera(lookingAtCenter: target, fromEyeCoordinate: eye, eyeAltitude: 9000)
                camera.pitch = 65
                map.setCamera(camera, animated: false)
            } else {
                map.setRegion(MKCoordinateRegion(center: target,
                    span: MKCoordinateSpan(latitudeDelta: 0.3, longitudeDelta: 0.3)), animated: false)
            }
            return true
        }

        func mapViewDidFinishLoadingMap(_ mapView: MKMapView) {
            applyInitialCamera(mapView)
        }

        private var restoringPitch = false
        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            // MapKit can drop the camera pitch to ~0 (e.g. after a double-tap
            // zoom), which makes the 3D globe look flat/2D. When it fully
            // collapses in 3D mode, restore a tilt so the perspective persists.
            // Flag transitions are driven by observed state, not a timer: a
            // wall-clock reset left a window where an interrupted restore
            // stranded the map flat, and retrying every change would loop
            // forever when MapKit clamps pitch (e.g. near the zoom ceiling).
            guard is3D, didFrame else { return }
            if mapView.camera.pitch >= 12 { restoringPitch = false; return }
            if restoringPitch {
                // Previous attempt landed still-flat (clamped or interrupted):
                // skip once to break any animation loop; retry on the next change.
                restoringPitch = false
                return
            }
            restoringPitch = true
            let cam = mapView.camera.copy() as! MKMapCamera
            cam.pitch = 55
            mapView.setCamera(cam, animated: true)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if annotation is MKUserLocation { return nil }
            let id = annotation is AirportAnnotation ? "airport" : "resort"
            let v = mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView
                ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: id)
            v.annotation = annotation
            v.canShowCallout = true
            if annotation is AirportAnnotation {
                v.markerTintColor = .systemBlue
                v.glyphImage = UIImage(systemName: "airplane")
            } else {
                v.markerTintColor = UIColor(red: 0.659, green: 0.349, blue: 0.247, alpha: 1.0)
                v.glyphImage = UIImage(systemName: "mountain.2.fill")
            }
            return v
        }
    }
}

struct ResortGlobeCard: View {
    let resort: Resort
    @EnvironmentObject var language: LanguageManager
    @State private var is3D = true

    var body: some View {
        if resort.latitude != 0 && resort.longitude != 0 {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "globe.asia.australia.fill")
                        .foregroundStyle(.cyan)
                        .padding(8)
                        .background(.cyan.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
                    Text(language.t("map.title")).font(.headline)
                    Spacer()
                    Picker("", selection: $is3D) {
                        Text("3D").tag(true)
                        Text("2D").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 96)
                }
                ResortGlobe(resort: resort, is3D: is3D)
                    // REQUIRED: ResortGlobe's coordinator freezes is3D at creation
                    // and frames the camera exactly once — identity-based
                    // recreation via .id is what makes a 2D⇄3D toggle (and a
                    // language switch, for map labels) re-frame correctly.
                    // Removing this modifier reintroduces the "resort vanishes
                    // after switching back to 3D" bug.
                    .id("\(is3D)-\(language.current.rawValue)")
                    .frame(height: 320)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                Text(language.t("map.cesiumCredit"))
                    .font(.caption2).foregroundStyle(.secondary)
            }
            .padding(14)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
        }
    }
}
