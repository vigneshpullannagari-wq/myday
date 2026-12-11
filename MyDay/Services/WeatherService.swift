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

    struct Hour: Identifiable { var id: Date { time }; let time: Date; let temp: Double; let rain: Double; let code: Int; let isDay: Bool }
    struct Day: Identifiable { var id: Date { date }; let date: Date; let high: Double; let low: Double; let rain: Double; let code: Int; let uv: Double; let sunrise: Date?; let sunset: Date? }
    var feelsLike: Double?
    var humidity: Double?
    var wind: Double?
    var hours: [Hour] = []
    var days: [Day] = []

    func refresh() async {
        if let f = fetchedAt, Date().timeIntervalSince(f) < 30 * 60 { return }
        guard let url = URL(string: "https://api.open-meteo.com/v1/forecast?latitude=\(latitude)&longitude=\(longitude)&current=temperature_2m,weather_code,is_day,apparent_temperature,relative_humidity_2m,wind_speed_10m&hourly=temperature_2m,precipitation_probability,weather_code,is_day&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,uv_index_max,sunrise,sunset&timezone=auto&forecast_days=7") else { return }
        struct R: Decodable {
            struct C: Decodable { let temperature_2m: Double; let weather_code: Int; let is_day: Int; let apparent_temperature: Double?; let relative_humidity_2m: Double?; let wind_speed_10m: Double? }
            struct H: Decodable { let time: [String]; let temperature_2m: [Double?]; let precipitation_probability: [Double?]?; let weather_code: [Int?]; let is_day: [Int?] }
            struct D: Decodable { let time: [String]; let weather_code: [Int?]; let temperature_2m_max: [Double?]; let temperature_2m_min: [Double?]; let precipitation_probability_max: [Double?]?; let uv_index_max: [Double?]?; let sunrise: [String]?; let sunset: [String]? }
            let current: C
            let hourly: H
            let daily: D
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let r = try JSONDecoder().decode(R.self, from: data)
            temperature = r.current.temperature_2m
            code = r.current.weather_code
            isDay = r.current.is_day == 1
            feelsLike = r.current.apparent_temperature
            humidity = r.current.relative_humidity_2m
            wind = r.current.wind_speed_10m
            high = r.daily.temperature_2m_max.first ?? nil
            low = r.daily.temperature_2m_min.first ?? nil
            rainChance = r.daily.precipitation_probability_max?.first ?? nil
            let hf = DateFormatter(); hf.dateFormat = "yyyy-MM-dd'T'HH:mm"; hf.locale = Locale(identifier: "en_US_POSIX")
            let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"; df.locale = Locale(identifier: "en_US_POSIX")
            let now = Date().addingTimeInterval(-3600)
            var hs: [Hour] = []
            for i in r.hourly.time.indices {
                guard let t = hf.date(from: r.hourly.time[i]), t >= now, hs.count < 24 else { continue }
                hs.append(Hour(time: t, temp: r.hourly.temperature_2m[i] ?? 0, rain: r.hourly.precipitation_probability?[i] ?? 0,
                               code: r.hourly.weather_code[i] ?? 0, isDay: (r.hourly.is_day[i] ?? 1) == 1))
            }
            hours = hs
            var ds: [Day] = []
            for i in r.daily.time.indices {
                guard let d = df.date(from: r.daily.time[i]) else { continue }
                ds.append(Day(date: d, high: r.daily.temperature_2m_max[i] ?? 0, low: r.daily.temperature_2m_min[i] ?? 0,
                              rain: r.daily.precipitation_probability_max?[i] ?? 0, code: r.daily.weather_code[i] ?? 0,
                              uv: r.daily.uv_index_max?[i] ?? 0,
                              sunrise: r.daily.sunrise.flatMap { hf.date(from: $0[i]) }, sunset: r.daily.sunset.flatMap { hf.date(from: $0[i]) }))
            }
            days = ds
            fetchedAt = Date()
        } catch {}
    }

    static func symbol(_ c: Int, isDay: Bool = true) -> String {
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
