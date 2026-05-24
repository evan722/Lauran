import Foundation

enum WeatherError: LocalizedError {
    case missingAPIKey
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            "OpenWeather API key is not configured. Add OPENWEATHER_API_KEY to Secrets.plist."
        case .invalidResponse:
            "Could not fetch weather data."
        }
    }
}

struct WeatherSnapshot: Equatable {
    let description: String
    let temperatureF: Double
    let feelsLikeF: Double
    let cityName: String

    var spokenSummary: String {
        let temp = Int(temperatureF.rounded())
        let feels = Int(feelsLikeF.rounded())
        if cityName.isEmpty {
            return "It's \(temp) degrees and \(description.lowercased()). Feels like \(feels)."
        }
        return "In \(cityName), it's \(temp) degrees and \(description.lowercased()). Feels like \(feels)."
    }

    var gptContextBlock: String {
        """
        weather_city: \(cityName)
        weather_description: \(description)
        temperature_f: \(temperatureF)
        feels_like_f: \(feelsLikeF)
        """
    }
}

struct WeatherService {
    private let session: URLSession
    private let apiKey: String

    init(apiKey: String = AppConfiguration.openWeatherAPIKey, session: URLSession = .shared) {
        self.apiKey = apiKey
        self.session = session
    }

    func fetchCurrentWeather(latitude: Double, longitude: Double) async throws -> WeatherSnapshot {
        guard !apiKey.isEmpty else { throw WeatherError.missingAPIKey }

        var components = URLComponents(string: "https://api.openweathermap.org/data/2.5/weather")!
        components.queryItems = [
            URLQueryItem(name: "lat", value: String(latitude)),
            URLQueryItem(name: "lon", value: String(longitude)),
            URLQueryItem(name: "appid", value: apiKey),
            URLQueryItem(name: "units", value: "imperial")
        ]

        guard let url = components.url else { throw WeatherError.invalidResponse }

        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200 ... 299).contains(http.statusCode) else {
            throw WeatherError.invalidResponse
        }

        guard
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let main = json["main"] as? [String: Any],
            let temp = main["temp"] as? Double,
            let feelsLike = main["feels_like"] as? Double,
            let weather = (json["weather"] as? [[String: Any]])?.first,
            let description = weather["description"] as? String
        else {
            throw WeatherError.invalidResponse
        }

        let city = (json["name"] as? String) ?? ""
        return WeatherSnapshot(
            description: description.capitalized,
            temperatureF: temp,
            feelsLikeF: feelsLike,
            cityName: city
        )
    }
}
