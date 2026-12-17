import SwiftUI
import CoreLocation

@MainActor @Observable
final class LiveWeatherStore: NSObject, CLLocationManagerDelegate {
    private(set) var snapshot: LiveWeatherSnapshot?
    private(set) var nearby: [NearbyWeather] = []
    private(set) var nearbyMessage: String?
    private(set) var nearbyLoading = false
    private var nearbyOrigin: String?
    private(set) var cached: [String: LiveWeatherSnapshot] = [:]
    private(set) var isLoading = false
    private(set) var message: String?
    private(set) var isDemo = false
    private(set) var selectedPlace = WeatherPlace.losAngeles
    private(set) var savedPlaces: [WeatherPlace] = []
    let client = OpenWeatherClient()
    private let manager = CLLocationManager()
    private var fetchTask: Task<Void, Never>?
    private var timeoutTask: Task<Void, Never>?
    private var awaitingLocation = false
    private var requestID = UUID()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
        if let data = UserDefaults.standard.data(forKey: "atmora.savedPlaces"), let saved = try? JSONDecoder().decode([WeatherPlace].self, from: data) { savedPlaces = saved }
        if let data = UserDefaults.standard.data(forKey: "atmora.selectedPlace"), let saved = try? JSONDecoder().decode(WeatherPlace.self, from: data) { selectedPlace = saved }
    }

    func load(place: WeatherPlace) {
        cancelPending()
        if selectedPlace.id != place.id { nearby = []; nearbyOrigin = nil }
        selectedPlace = place
        UserDefaults.standard.set(try? JSONEncoder().encode(place), forKey: "atmora.selectedPlace")
        snapshot = cached[place.id]
        isDemo = false
        message = nil
        isLoading = true
        let token = requestID
        fetchTask = Task {
            do {
                let (result, note) = try await client.weather(for: place)
                guard !Task.isCancelled, token == requestID else { return }
                cached[place.id] = result
                snapshot = result
                message = note
                isLoading = false
            } catch {
                guard !Task.isCancelled, token == requestID else { return }
                isLoading = false
                message = (error as? OpenWeatherError)?.localizedDescription ?? "Weather could not be loaded. Check your connection and try again."
            }
        }
    }
    func refreshAndWait() async { refresh(); await fetchTask?.value }
    func refresh() { load(place: selectedPlace) }
    func useDemo(kind: Int = 1) {
        cancelPending()
        isDemo = true
        message = nil
        snapshot = .demo(place: selectedPlace, kind: kind)
    }
    func save(_ place: WeatherPlace) {
        guard !savedPlaces.contains(where: { $0.id == place.id }) else { return }
        savedPlaces.append(place)
        persistPlaces()
    }
    func remove(_ place: WeatherPlace) {
        savedPlaces.removeAll { $0.id == place.id }
        persistPlaces()
    }
    private func persistPlaces() { UserDefaults.standard.set(try? JSONEncoder().encode(savedPlaces), forKey: "atmora.savedPlaces") }
    func loadNearby(force: Bool = false) async {
        let origin = selectedPlace
        guard !nearbyLoading, force || nearbyOrigin != origin.id else { return }
        nearbyLoading = true; nearbyMessage = nil
        defer { nearbyLoading = false }
        do {
            let results = try await client.nearby(origin)
            try Task.checkCancellation()
            guard selectedPlace.id == origin.id else { return }
            nearby = results; nearbyOrigin = origin.id
        } catch {
            guard !Task.isCancelled else { return }
            nearbyMessage = "Nearby weather could not be loaded. Pull to refresh or search for a city."
        }
    }
    func loadSavedPlaces() async {
        for place in savedPlaces where cached[place.id] == nil {
            guard !Task.isCancelled else { return }
            if let (result, _) = try? await client.weather(for: place) { cached[place.id] = result }
        }
    }
    private func cancelPending() {
        requestID = UUID()
        fetchTask?.cancel(); timeoutTask?.cancel()
        manager.stopUpdatingLocation()
        awaitingLocation = false
        isLoading = false
    }
    func useCurrentLocation() {
        cancelPending()
        message = nil
        isLoading = true
        awaitingLocation = true
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse: locate()
        default: locationDenied()
        }
    }
    private func locate() {
        manager.requestLocation()
        timeoutTask?.cancel()
        timeoutTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(20))
            guard !Task.isCancelled, let self, self.awaitingLocation else { return }
            self.awaitingLocation = false; self.isLoading = false
            self.message = "Location is taking too long. Try again or choose a city in Places."
        }
    }
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard awaitingLocation else { return }
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse: locate()
        case .denied, .restricted: locationDenied()
        default: break
        }
    }
    private func locationDenied() {
        awaitingLocation = false; isLoading = false
        message = "Location access is off. Choose a city in Places or enable location in Settings."
    }
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard awaitingLocation, let location = locations.last(where: { $0.horizontalAccuracy >= 0 && abs($0.timestamp.timeIntervalSinceNow) < 300 }) else { return }
        load(place: WeatherPlace(name: "Current location", country: "", latitude: location.coordinate.latitude, longitude: location.coordinate.longitude))
    }
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard awaitingLocation else { return }
        awaitingLocation = false; timeoutTask?.cancel(); isLoading = false
        message = "Could not get your location. Try again or choose a city."
    }
}
