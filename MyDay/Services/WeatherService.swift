import Foundation
import Observation

/// Free weather from Open-Meteo (no key needed). Defaults to Hyderabad.
@MainActor
@Observable
final class WeatherService {
    static let shared = WeatherService()
    var temperature: Double?
    var high: Double?
    var low: Double?
    var rainChance: Double?
    var code: Int?
    var isDay = true
    private var fetchedAt: Date?

    var latitude = 17.385
    var longitude = 78.4867

    func refresh() async {
        if let f = fetchedAt, Date().timeIntervalSince(f) < 30 * 60 { return }
        guard let url = URL(string: "https://api.open-meteo.com/v1/forecast?latitude=\(latitude)&longitude=\(longitude)&current=temperature_2m,weather_code,is_day&daily=temperature_2m_max,temperature_2m_min,precipitation_probability_max&timezone=auto&forecast_days=1") else { return }
        struct R: Decodable {
            struct C: Decodable { let temperature_2m: Double; let weather_code: Int; let is_day: Int }
            struct D: Decodable { let temperature_2m_max: [Double]; let temperature_2m_min: [Double]; let precipitation_probability_max: [Double?]? }
            let current: C
            let daily: D
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let r = try JSONDecoder().decode(R.self, from: data)
            temperature = r.current.temperature_2m
            code = r.current.weather_code
            isDay = r.current.is_day == 1
            high = r.daily.temperature_2m_max.first
            low = r.daily.temperature_2m_min.first
            rainChance = r.daily.precipitation_probability_max?.first ?? nil
            fetchedAt = Date()
        } catch {}
    }

    var symbol: String {
        guard let c = code else { return "cloud.sun" }
        switch c {
        case 0: return isDay ? "sun.max.fill" : "moon.stars.fill"
        case 1, 2: return isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51...57: return "cloud.drizzle.fill"
        case 61...67, 80...82: return "cloud.rain.fill"
        case 71...77, 85, 86: return "cloud.snow.fill"
        case 95...99: return "cloud.bolt.rain.fill"
        default: return "cloud.sun.fill"
        }
    }

    var condition: String {
        guard let c = code else { return "" }
        switch c {
        case 0: return "Clear"
        case 1, 2: return "Partly cloudy"
        case 3: return "Cloudy"
        case 45, 48: return "Foggy"
        case 51...57: return "Drizzle"
        case 61...67, 80...82: return "Rain"
        case 71...77, 85, 86: return "Snow"
        case 95...99: return "Thunderstorm"
        default: return ""
        }
    }
}
