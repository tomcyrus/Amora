import Foundation

nonisolated struct ForecastMoment: Identifiable, Sendable {
    let id: Int
    let date: Date
    let kind: Int
    let temperature: Int

    // Demo provider: replace these moments with timestamped API forecasts.
    // The calm transition represents a forecast sunset, not a temperature threshold.
    static func demo(start: Date) -> [ForecastMoment] {
        let kinds = [0, 6, 7, 19, 2, 8, 9, 1, 20, 21, 22, 23, 5, 24, 25, 26, 17, 27, 3, 11, 28, 29, 30, 31, 32, 33, 12, 4, 13, 14, 34, 35, 36, 15, 16, 18, 10]
        let minutes = kinds.indices.map { $0 * 20 }
        let temperatures = kinds.map { kind in
            switch kind {
            case 3, 11, 22, 23, 28, 29, 30, 31, 32, 33: -2
            case 18: -18
            case 16: 42
            case 0, 6, 7, 21: 26
            default: 18
            }
        }
        return minutes.indices.map { index in
            ForecastMoment(id: index, date: start.addingTimeInterval(Double(minutes[index]) * 60),
                           kind: kinds[index], temperature: temperatures[index])
        }
    }
}

nonisolated struct WeatherPlace: Codable, Identifiable, Hashable, Sendable {
    let name: String
    let country: String
    let latitude: Double
    let longitude: Double
    var id: String { "\(latitude),\(longitude)" }
    var subtitle: String { country }
    static let losAngeles = WeatherPlace(name: "Los Angeles", country: "US", latitude: 34.0522, longitude: -118.2437)
    static let berlin = WeatherPlace(name: "Berlin", country: "DE", latitude: 52.52, longitude: 13.405)
    static let suggestions: [WeatherPlace] = [.losAngeles, .berlin,
        .init(name: "London", country: "GB", latitude: 51.5074, longitude: -0.1278),
        .init(name: "Rome", country: "IT", latitude: 41.9028, longitude: 12.4964),
        .init(name: "Tokyo", country: "JP", latitude: 35.6762, longitude: 139.6503)]
}

nonisolated struct ForecastDay: Identifiable, Sendable {
    let date: Date
    let kind: Int
    let low: Int
    let high: Int
    var id: Date { date }
}

nonisolated struct LiveWeatherSnapshot: Sendable {
    let place: WeatherPlace
    let forecast: [ForecastMoment]
    let days: [ForecastDay]
    let humidity: Int
    let wind: Int
    let rainChance: Int?
    let low: Int
    let high: Int
    let feelsLike: Int
    let sunset: Date?
    let timezoneOffset: Int
    let updated: Date
    var pressure: Int? = nil
    var visibility: Int? = nil
    var sunrise: Date? = nil
    var city: String { place.name }
    var timezone: TimeZone { TimeZone(secondsFromGMT: timezoneOffset) ?? .gmt }

    static func demo(place: WeatherPlace = .losAngeles, kind: Int = 1) -> Self {
        let now = Date()
        let calendar = Calendar.current
        let temperature = [3, 11, 28, 29, 30, 31, 32, 33].contains(kind) ? -2 : kind == 18 ? -18 : kind == 16 ? 42 : [0, 6, 7].contains(kind) ? 26 : 18
        let days = (0..<6).map { offset in
            ForecastDay(date: calendar.date(byAdding: .day, value: offset, to: now)!, kind: offset == 0 ? kind : 7, low: temperature - 3, high: temperature + 3)
        }
        let moments = (0..<9).map { ForecastMoment(id: $0, date: now.addingTimeInterval(Double($0) * 10800), kind: $0 < 3 ? kind : 7, temperature: temperature + ($0 % 3) - 1) }
        return .init(place: place, forecast: moments, days: days,
                     humidity: 62, wind: [4, 13].contains(kind) ? 12 : 4, rainChance: [1, 5, 9, 20, 21, 22, 23].contains(kind) ? 80 : 10, low: temperature - 3, high: temperature + 3, feelsLike: temperature - 2,
                     sunset: calendar.date(bySettingHour: 18, minute: 20, second: 0, of: now),
                     timezoneOffset: TimeZone.current.secondsFromGMT(), updated: now)
    }
}

nonisolated enum OpenWeatherError: LocalizedError {
    case missingKey, unauthorized, rateLimited, unavailable, invalidResponse
    var errorDescription: String? {
        switch self {
        case .missingKey: "Live weather is not configured in this build. Please update the app or explore sample weather."
        case .unauthorized: "OpenWeather has not accepted this API key. Check that the key is active and has access to current weather and the 5-day forecast."
        case .rateLimited: "OpenWeather's request limit was reached. Please try again later."
        case .unavailable: "OpenWeather is unavailable right now. Please try again."
        case .invalidResponse: "The weather response could not be read. Please try again."
        }
    }
}

/// The key stays in an ignored local resource, never in the checked-in Swift files.
/// A shipped mobile binary can be inspected; use a server proxy for a private production credential.
nonisolated struct OpenWeatherClient: Sendable {
    private let configuredKey: String?
    private let session: URLSession
    init(apiKey: String? = nil, session: URLSession = .shared) {
        configuredKey = apiKey
        self.session = session
    }
    private var apiKey: String {
        if let configuredKey { return configuredKey }
        guard let url = Bundle.main.url(forResource: "OpenWeather.local", withExtension: "plist"),
              let data = try? Data(contentsOf: url),
              let dictionary = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String]
        else { return "" }
        return dictionary["APIKey"]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private func request<T: Decodable & Sendable>(_ path: String, parameters: [String: String]) async throws -> T {
        guard !apiKey.isEmpty else { throw OpenWeatherError.missingKey }
        var url = URLComponents(string: "https://api.openweathermap.org\(path)")!
        url.queryItems = (parameters.merging(["appid": apiKey]) { _, new in new }).sorted { $0.key < $1.key }
            .map { URLQueryItem(name: $0.key, value: $0.value) }
        var request = URLRequest(url: url.url!)
        request.timeoutInterval = 20
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw OpenWeatherError.invalidResponse }
        switch http.statusCode {
        case 200...299: break
        case 401, 403: throw OpenWeatherError.unauthorized
        case 429: throw OpenWeatherError.rateLimited
        default: throw OpenWeatherError.unavailable
        }
        do { return try JSONDecoder().decode(T.self, from: data) }
        catch { throw OpenWeatherError.invalidResponse }
    }

    func search(_ query: String) async throws -> [WeatherPlace] {
        let results: [GeocodedPlace] = try await request("/geo/1.0/direct", parameters: ["q": query, "limit": "5"])
        return results.map { WeatherPlace(name: $0.name, country: [$0.state, $0.country].compactMap { $0 }.joined(separator: ", "), latitude: $0.lat, longitude: $0.lon) }
    }

    func weather(for place: WeatherPlace) async throws -> (LiveWeatherSnapshot, String?) {
        let parameters = ["lat": String(place.latitude), "lon": String(place.longitude), "units": "metric"]
        async let currentRequest: CurrentResponse = request("/data/2.5/weather", parameters: parameters)
        async let forecastRequest: ForecastResponse? = try? request("/data/2.5/forecast", parameters: parameters)
        let current = try await currentRequest
        let forecast = await forecastRequest
        try Task.checkCancellation()
        let currentKind = Self.kind(id: current.weather.first?.id ?? 800, icon: current.weather.first?.icon ?? "01d")
        var moments = [ForecastMoment(id: 0, date: Date(timeIntervalSince1970: current.dt), kind: currentKind, temperature: Int(current.main.temp.rounded()))]
        for entry in forecast?.list ?? [] where entry.dt > current.dt {
            moments.append(ForecastMoment(id: moments.count, date: Date(timeIntervalSince1970: entry.dt),
                kind: Self.kind(id: entry.weather.first?.id ?? 800, icon: entry.weather.first?.icon ?? "01d"), temperature: Int(entry.main.temp.rounded())))
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: current.timezone) ?? .gmt
        let grouped = Dictionary(grouping: forecast?.list ?? []) { calendar.startOfDay(for: Date(timeIntervalSince1970: $0.dt)) }
        let days = grouped.keys.sorted().map { date in
            let entries = grouped[date]!
            let midday = entries.min { abs(calendar.component(.hour, from: Date(timeIntervalSince1970: $0.dt)) - 12) < abs(calendar.component(.hour, from: Date(timeIntervalSince1970: $1.dt)) - 12) }!
            return ForecastDay(date: date, kind: Self.kind(id: midday.weather.first?.id ?? 800, icon: midday.weather.first?.icon ?? "01d"),
                low: Int((entries.map(\.main.temp_min).min() ?? current.main.temp_min).rounded()),
                high: Int((entries.map(\.main.temp_max).max() ?? current.main.temp_max).rounded()))
        }
        let today = days.first { calendar.isDate($0.date, inSameDayAs: Date(timeIntervalSince1970: current.dt)) }
        let resolvedPlace = WeatherPlace(name: current.name.isEmpty ? place.name : current.name, country: place.country, latitude: place.latitude, longitude: place.longitude)
        let snapshot = LiveWeatherSnapshot(place: resolvedPlace, forecast: moments, days: days, humidity: current.main.humidity,
            wind: Int(current.wind.speed.rounded()), rainChance: forecast?.list.first?.pop.map { Int(($0 * 100).rounded()) },
            low: today?.low ?? Int(current.main.temp_min.rounded()), high: today?.high ?? Int(current.main.temp_max.rounded()),
            feelsLike: Int(current.main.feels_like.rounded()), sunset: current.sys.sunset.map { Date(timeIntervalSince1970: $0) },
            timezoneOffset: current.timezone, updated: Date(timeIntervalSince1970: current.dt), pressure: current.main.pressure, visibility: current.visibility, sunrise: current.sys.sunrise.map { Date(timeIntervalSince1970: $0) })
        return (snapshot, forecast == nil ? "Current weather loaded. The forecast is temporarily unavailable." : nil)
    }

    func nearby(_ place: WeatherPlace) async throws -> [NearbyWeather] {
        let response: NearbyResponse = try await request("/data/2.5/find", parameters: ["lat": String(place.latitude), "lon": String(place.longitude), "cnt": "12", "units": "metric"])
        var names: Set<String> = [place.name.lowercased()]
        return response.list.compactMap { item in
            guard names.insert(item.name.lowercased()).inserted else { return nil }
            let city = WeatherPlace(name: item.name, country: item.sys.country ?? "", latitude: item.coord.lat, longitude: item.coord.lon)
            guard Self.distance(from: place, to: city) > 1 else { return nil }
            return NearbyWeather(place: city, temperature: Int(item.main.temp.rounded()), kind: Self.kind(id: item.weather.first?.id ?? 800, icon: item.weather.first?.icon ?? "01d"), distance: Self.distance(from: place, to: city))
        }.sorted { $0.distance < $1.distance }
    }

    static func distance(from a: WeatherPlace, to b: WeatherPlace) -> Double {
        let lat = (b.latitude - a.latitude) * .pi / 180
        let lon = (b.longitude - a.longitude) * .pi / 180
        let value = pow(sin(lat / 2), 2) + cos(a.latitude * .pi / 180) * cos(b.latitude * .pi / 180) * pow(sin(lon / 2), 2)
        return 6371 * 2 * asin(sqrt(min(1, max(0, value))))
    }

    static func kind(id: Int, icon: String) -> Int {
        switch id {
        case 200...232: return 5
        case 300...321: return 9
        case 500: return 1
        case 501...504: return 20
        case 511: return 23
        case 520...531: return 1
        case 600: return 28
        case 601: return 3
        case 602: return 11
        case 611...613: return 32
        case 615...616: return 33
        case 620...622: return 3
        case 701, 741: return 14
        case 711: return 35
        case 721: return 34
        case 731, 751, 761: return 36
        case 762: return 35
        case 771: return 13
        case 781: return 17
        case 800: return icon.hasSuffix("n") ? 8 : 0
        case 801: return icon.hasSuffix("n") ? 8 : 6
        case 802: return 7
        case 803: return 19
        default: return 2
        }
    }
}

private nonisolated struct GeocodedPlace: Decodable, Sendable { let name: String; let country: String; let state: String?; let lat: Double; let lon: Double }
private nonisolated struct WeatherCode: Decodable, Sendable { let id: Int; let icon: String }
private nonisolated struct WeatherReadings: Decodable, Sendable { let temp: Double; let feels_like: Double; let temp_min: Double; let temp_max: Double; let humidity: Int; let pressure: Int? }
private nonisolated struct WindReadings: Decodable, Sendable { let speed: Double }
private nonisolated struct SunReadings: Decodable, Sendable { let sunset: Double?; let sunrise: Double? }
private nonisolated struct CurrentResponse: Decodable, Sendable {
    let dt: Double; let name: String; let timezone: Int; let main: WeatherReadings; let weather: [WeatherCode]; let wind: WindReadings; let sys: SunReadings; let visibility: Int?
}
private nonisolated struct ForecastEntry: Decodable, Sendable { let dt: Double; let main: WeatherReadings; let weather: [WeatherCode]; let pop: Double? }
private nonisolated struct ForecastResponse: Decodable, Sendable { let list: [ForecastEntry] }


nonisolated struct NearbyWeather: Identifiable, Sendable {
    let place: WeatherPlace
    let temperature: Int
    let kind: Int
    let distance: Double
    var id: String { place.id }
}
private nonisolated struct NearbyCoordinate: Decodable, Sendable { let lat: Double; let lon: Double }
private nonisolated struct NearbyCountry: Decodable, Sendable { let country: String? }
private nonisolated struct NearbyEntry: Decodable, Sendable {
    let name: String; let coord: NearbyCoordinate; let main: WeatherReadings; let weather: [WeatherCode]; let sys: NearbyCountry
}
private nonisolated struct NearbyResponse: Decodable, Sendable { let list: [NearbyEntry] }
