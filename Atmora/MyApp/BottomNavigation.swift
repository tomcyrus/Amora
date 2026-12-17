import SwiftUI
import MapKit

// Kept for the independent wardrobe carousel's scroll observer.
extension View {
    func observesNavigationScroll(_ collapsed: Binding<Bool>) -> some View { self }
}

struct WeatherMapSheet: View {
    let place: WeatherPlace
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Map(initialPosition: .region(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude), span: MKCoordinateSpan(latitudeDelta: 0.4, longitudeDelta: 0.4)))) {
                Marker(place.name, coordinate: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)).tint(AtmoraStyle.purple)
            }
            .mapControls { MapCompass(); MapScaleView() }
            .safeAreaInset(edge: .bottom) {
                Text("Location map · Precipitation radar is not available from this weather feed.")
                    .font(.caption).padding().frame(maxWidth: .infinity).background(.regularMaterial)
            }
            .navigationTitle(place.name).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }.tint(AtmoraStyle.purple)
    }
}
