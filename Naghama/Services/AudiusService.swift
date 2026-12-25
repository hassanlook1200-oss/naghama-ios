import Foundation

enum AudiusError: LocalizedError {
    case invalidURL
    case networkFailure(String)
    case decodingFailure
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "رابط الخدمة غير صالح."
        case .networkFailure(let message):
            return message
        case .decodingFailure:
            return "تعذّر قراءة بيانات الأغاني من الخادم."
        case .emptyResponse:
            return "لم يتم العثور على نتائج حالياً."
        }
    }
}

final class AudiusService {
    static let shared = AudiusService()
    private let appName = "Naghama"
    private let defaultHost = "https://api.audius.co"
    private var cachedHost: String?

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 30
        return URLSession(configuration: config)
    }()

    private init() {}

    func fetchTrending(genre: String? = nil, limit: Int = 25, apiKey: String = "") async throws -> [Track] {
        let host = await resolveHost()
        var components = URLComponents(string: "\(host)/v1/tracks/trending")
        var items: [URLQueryItem] = [
            URLQueryItem(name: "app_name", value: appName),
            URLQueryItem(name: "limit", value: String(limit)),
            URLQueryItem(name: "time", value: "week")
        ]
        if let genre, !genre.isEmpty {
            items.append(URLQueryItem(name: "genre", value: genre))
        }
        components?.queryItems = items
        guard let url = components?.url else { throw AudiusError.invalidURL }
        return try await fetchTracks(from: url, host: host, apiKey: apiKey)
    }

    func searchTracks(query: String, limit: Int = 25, apiKey: String = "") async throws -> [Track] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let host = await resolveHost()
        var components = URLComponents(string: "\(host)/v1/tracks/search")
        components?.queryItems = [
            URLQueryItem(name: "query", value: trimmed),
            URLQueryItem(name: "app_name", value: appName),
            URLQueryItem(name: "limit", value: String(limit))
        ]
        guard let url = components?.url else { throw AudiusError.invalidURL }
        return try await fetchTracks(from: url, host: host, apiKey: apiKey)
    }

    func streamURL(for trackID: String, host: String? = nil, apiKey: String = "") -> URL? {
        let base = host ?? cachedHost ?? defaultHost
        var components = URLComponents(string: "\(base)/v1/tracks/\(trackID)/stream")
        var items: [URLQueryItem] = [URLQueryItem(name: "app_name", value: appName)]
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedKey.isEmpty {
            items.append(URLQueryItem(name: "api_key", value: trimmedKey))
        }
        components?.queryItems = items
        return components?.url
    }

    private func resolveHost() async -> String {
        if let cachedHost {
            return cachedHost
        }
        guard let url = URL(string: defaultHost) else {
            return defaultHost
        }
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return defaultHost
            }
            if let decoded = try? JSONDecoder().decode(HostDiscoveryResponse.self, from: data),
               let first = decoded.data.first,
               first.hasPrefix("https://") {
                cachedHost = first.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
                return cachedHost!
            }
        } catch {
            return defaultHost
        }
        return defaultHost
    }

    private func fetchTracks(from url: URL, host: String, apiKey: String) async throws -> [Track] {
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedKey.isEmpty {
            request.setValue(trimmedKey, forHTTPHeaderField: "x-api-key")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            cachedHost = nil
            throw AudiusError.networkFailure("تعذّر الاتصال بخدمة Audius. تأكد من الإنترنت أو جرّب لاحقاً.")
        }

        guard let http = response as? HTTPURLResponse else {
            throw AudiusError.networkFailure("استجابة غير متوقعة من الخادم.")
        }

        guard (200...299).contains(http.statusCode) else {
            if http.statusCode == 401 || http.statusCode == 403 {
                throw AudiusError.networkFailure("يتطلب Audius مفتاح API مجاني — أضفه من صفحة الإعدادات.")
            }
            cachedHost = nil
            throw AudiusError.networkFailure("تعذّر تحميل الأغاني (رمز \(http.statusCode)).")
        }

        guard let decoded = try? JSONDecoder().decode(AudiusTracksResponse.self, from: data) else {
            throw AudiusError.decodingFailure
        }

        return decoded.data.compactMap { item in
            guard item.isStreamable != false else { return nil }
            let streamURL = streamURL(for: item.id, host: host, apiKey: trimmedKey)?.absoluteString
            let artURL = item.artwork?.bestURLString
            let permalink: String?
            if let path = item.permalink, !path.isEmpty {
                permalink = path.hasPrefix("http") ? path : "https://audius.co\(path)"
            } else {
                permalink = nil
            }
            return Track(
                id: "audius-\(item.id)",
                title: item.title,
                artist: item.user?.name ?? "فنان Audius",
                album: item.mood ?? "",
                duration: TimeInterval(item.duration ?? 0),
                source: .audius,
                streamURLString: streamURL,
                artworkURLString: artURL,
                permalinkURLString: permalink,
                remoteID: item.id,
                genre: item.genre
            )
        }
    }
}

private struct HostDiscoveryResponse: Decodable {
    let data: [String]
}

private struct AudiusTracksResponse: Decodable {
    let data: [AudiusTrackDTO]
}

private struct AudiusTrackDTO: Decodable {
    let id: String
    let title: String
    let duration: Int?
    let genre: String?
    let mood: String?
    let permalink: String?
    let isStreamable: Bool?
    let user: AudiusUserDTO?
    let artwork: AudiusArtworkDTO?

    enum CodingKeys: String, CodingKey {
        case id, title, duration, genre, mood, permalink, user, artwork
        case isStreamable = "is_streamable"
    }
}

private struct AudiusUserDTO: Decodable {
    let name: String?
    let handle: String?
}

private struct AudiusArtworkDTO: Decodable {
    let size150: String?
    let size480: String?
    let size1000: String?

    enum CodingKeys: String, CodingKey {
        case size150 = "150x150"
        case size480 = "480x480"
        case size1000 = "1000x1000"
    }

    var bestURLString: String? {
        size480 ?? size1000 ?? size150
    }
}
