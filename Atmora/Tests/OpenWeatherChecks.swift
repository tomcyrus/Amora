import Foundation

private final class WeatherStub: URLProtocol, @unchecked Sendable {
    static let lock = NSLock()
    nonisolated(unsafe) static var mode = "success"
    nonisolated(unsafe) static var urls: [URL] = []
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        let url = request.url!
        Self.lock.lock()
        Self.urls.append(url)
        let mode = Self.mode
        Self.lock.unlock()
        let path = url.path
        var status = 200
        var body = ""
        if mode == "unauthorized" { status = 401 }
        else if mode == "limited" { status = 429 }
        else if mode == "invalid" { body = "not-json" }
        else if path.contains("/geo/") {
            body = #"[{"name":"São Paulo","country":"BR","state":"São Paulo","lat":-23.55,"lon":-46.63}]"#
        } else if path.hasSuffix("/find") {
            body = #"{"list":[{"name":"Los Angeles","coord":{"lat":34.0522,"lon":-118.2437},"main":{"temp":15,"feels_like":14,"temp_min":14,"temp_max":16,"humidity":50},"weather":[{"id":800,"icon":"01d"}],"sys":{"country":"US"}},{"name":"Pasadena","coord":{"lat":34.1478,"lon":-118.1445},"main":{"temp":16,"feels_like":15,"temp_min":15,"temp_max":17,"humidity":48},"weather":[{"id":802,"icon":"03d"}],"sys":{"country":"US"}},{"name":"Pasadena","coord":{"lat":34.1478,"lon":-118.1445},"main":{"temp":16,"feels_like":15,"temp_min":15,"temp_max":17,"humidity":48},"weather":[{"id":802,"icon":"03d"}],"sys":{"country":"US"}}]}"#
        } else if path.hasSuffix("/forecast") {
            if mode == "partial" { status = 503 }
            else {
                body = #"{"list":[{"dt":1797411600,"main":{"temp":13,"feels_like":12,"temp_min":11,"temp_max":14,"humidity":50},"weather":[{"id":500,"icon":"10d"}],"pop":0.6},{"dt":1797487200,"main":{"temp":17,"feels_like":16,"temp_min":12,"temp_max":19,"humidity":50},"weather":[{"id":802,"icon":"03n"}],"pop":0.2},{"dt":1797508800,"main":{"temp":10,"feels_like":9,"temp_min":8,"temp_max":12,"humidity":50},"weather":[{"id":800,"icon":"01n"}],"pop":0}]}"#
            }
        } else {
            body = #"{"dt":1797406200,"name":"Los Angeles","timezone":-28800,"main":{"temp":14.2,"feels_like":12.8,"temp_min":13,"temp_max":16,"humidity":62},"weather":[{"id":800,"icon":"01n"}],"wind":{"speed":3.7},"sys":{"sunset":1797469200}}"#
        }
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
    static func setMode(_ value: String) { lock.lock(); defer { lock.unlock() }; mode = value; urls = [] }
    static func captured() -> [URL] { lock.lock(); defer { lock.unlock() }; return urls }
}

@main struct OpenWeatherChecks {
    struct Failed: Error { let message: String }
    static func check(_ condition: @autoclosure () -> Bool, _ message: String) throws {
        guard condition() else { throw Failed(message: message) }
    }
    static func main() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [WeatherStub.self]
        let session = URLSession(configuration: configuration)
        let client = OpenWeatherClient(apiKey: "test-key", session: session)
        let cases: [(Int, String, Int)] = [(800,"01d",0),(800,"01n",8),(802,"03d",7),(804,"04d",2),(211,"11d",5),(301,"09d",9),(500,"10d",1),(502,"10d",20),(511,"13d",23),(600,"13d",28),(602,"13d",11),(612,"13d",32),(615,"13d",33),(741,"50d",14),(711,"50d",35),(761,"50d",36),(781,"50d",17)]
        for (code, icon, expected) in cases { try check(OpenWeatherClient.kind(id: code, icon: icon) == expected, "Condition mapping \(code)") }
        print("PASS: day/night and precipitation animation mapping")

        WeatherStub.setMode("success")
        let places = try await client.search("São Paulo, BR")
        try check(places.count == 1 && places[0].name == "São Paulo" && places[0].country == "São Paulo, BR", "Geocoded city")
        let query = URLComponents(url: WeatherStub.captured()[0], resolvingAgainstBaseURL: false)!.queryItems!
        try check(query.first(where: { $0.name == "q" })?.value == "São Paulo, BR", "Unicode query encoding")
        print("PASS: worldwide city search and query encoding")

        WeatherStub.setMode("success")
        let (snapshot, note) = try await client.weather(for: .losAngeles)
        try check(snapshot.city == "Los Angeles" && snapshot.forecast.count == 4 && note == nil, "Current and future readings")
        try check(snapshot.forecast.map(\.id) == [0,1,2,3], "Contiguous forecast IDs")
        try check(snapshot.forecast[0].kind == 8 && snapshot.wind == 4 && snapshot.feelsLike == 13 && snapshot.rainChance == 60, "Current metrics and rounding")
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = snapshot.timezone
        try check(snapshot.days.count == 2, "City-local day grouping")
        try check(calendar.component(.day, from: snapshot.days[0].date) == 16 && snapshot.days[0].low == 11 && snapshot.days[0].high == 19, "Daily ranges")
        try check(snapshot.timezoneOffset == -28800 && snapshot.sunset != nil, "City timezone and sunset")
        print("PASS: live response decoding, local dates, daily ranges and metrics")

        WeatherStub.setMode("success")
        let nearby = try await client.nearby(.losAngeles)
        try check(nearby.count == 1 && nearby[0].place.name == "Pasadena" && nearby[0].temperature == 16 && nearby[0].distance > 10, "Nearby cities exclude current place and duplicates")
        print("PASS: nearby city decoding, geographic distance and deduplication")

        WeatherStub.setMode("partial")
        let (partial, partialNote) = try await client.weather(for: .losAngeles)
        try check(partial.forecast.count == 1 && partial.days.isEmpty && partial.rainChance == nil && partialNote != nil, "Partial feed handling")
        print("PASS: current weather survives a forecast outage")

        for (mode, expected) in [("unauthorized", "unauthorized"), ("limited", "rateLimited"), ("invalid", "invalidResponse")] {
            WeatherStub.setMode(mode)
            do { _ = try await client.search("Rome"); throw Failed(message: "Expected provider error") }
            catch let error as OpenWeatherError { try check(String(describing: error) == expected, "Provider error \(mode)") }
        }
        let missing = OpenWeatherClient(apiKey: "", session: session)
        do { _ = try await missing.search("Rome"); throw Failed(message: "Expected missing key error") }
        catch let error as OpenWeatherError { try check(String(describing: error) == "missingKey", "Missing key") }
        print("PASS: authentication, request limits, malformed responses and missing credentials")
        print("All OpenWeather checks passed.")
    }
}
