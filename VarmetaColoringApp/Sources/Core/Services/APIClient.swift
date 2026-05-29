import CoreGraphics
import Foundation

struct APIClient {
    enum HTTPMethod: String {
        case get = "GET"
        case post = "POST"
        case put = "PUT"
        case patch = "PATCH"
        case delete = "DELETE"
    }

    let baseURL: URL
    var session: URLSession = .shared

    static func live(arguments: [String] = ProcessInfo.processInfo.arguments) -> APIClient {
        if let index = arguments.firstIndex(of: "-API_BASE_URL"),
           arguments.indices.contains(arguments.index(after: index)),
           let url = URL(string: arguments[arguments.index(after: index)]) {
            return APIClient(baseURL: url)
        }
        return APIClient(baseURL: URL(string: "https://imagen.var-meta.com/coloringapp")!)
    }

    static func resolveURL(_ value: String?, relativeTo baseURL: URL) -> URL? {
        guard let value, !value.isEmpty else { return nil }
        if let absoluteURL = URL(string: value), absoluteURL.scheme != nil {
            return absoluteURL
        }
        if value.hasPrefix("/") {
            var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)
            components?.path = value
            components?.query = nil
            components?.fragment = nil
            return components?.url
        }
        return baseURL.appendingPathComponent(value.trimmingCharacters(in: CharacterSet(charactersIn: "/")))
    }

    func send<Response: Decodable>(
        _ path: String,
        method: HTTPMethod = .get,
        queryItems: [URLQueryItem] = []
    ) async throws -> Response {
        try await send(path, method: method, queryItems: queryItems, body: Optional<EmptyBody>.none)
    }

    func send<Response: Decodable, Body: Encodable>(
        _ path: String,
        method: HTTPMethod = .get,
        queryItems: [URLQueryItem] = [],
        body: Body?
    ) async throws -> Response {
        let url = Self.makeURL(baseURL: baseURL, path: path, queryItems: queryItems)
        var request = URLRequest(url: url)
        request.httpMethod = method.rawValue
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpBody = try JSONEncoder.api.encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AppError.persistenceFailure
        }
        guard (200 ..< 300).contains(httpResponse.statusCode) else {
            if httpResponse.statusCode == 404 {
                throw AppError.artworkNotFound
            }
            if let message = Self.errorMessage(from: data) {
                throw AppError.serverMessage(message)
            }
            throw AppError.persistenceFailure
        }
        if Response.self == EmptyResponse.self {
            return EmptyResponse() as! Response
        }
        return try JSONDecoder.api.decode(Response.self, from: data)
    }

    static func makeURL(baseURL: URL, path: String, queryItems: [URLQueryItem] = []) -> URL {
        let normalizedPath = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let url = baseURL.appendingPathComponent(normalizedPath)
        guard !queryItems.isEmpty else {
            return url
        }

        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.queryItems = queryItems
        return components?.url ?? url
    }

    private static func errorMessage(from data: Data) -> String? {
        guard !data.isEmpty else { return nil }
        if let response = try? JSONDecoder.api.decode(APIErrorResponse.self, from: data) {
            return response.detailText
        }
        return String(data: data, encoding: .utf8)
    }
}

struct EmptyBody: Encodable {}
struct EmptyResponse: Decodable {}

struct APIErrorResponse: Decodable {
    let detail: Detail

    var detailText: String {
        switch detail {
        case .message(let message):
            message
        case .validation(let entries):
            entries.map(\.msg).joined(separator: "\n")
        }
    }

    enum Detail: Decodable {
        case message(String)
        case validation([ValidationEntry])

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let message = try? container.decode(String.self) {
                self = .message(message)
                return
            }
            self = .validation(try container.decode([ValidationEntry].self))
        }
    }

    struct ValidationEntry: Decodable {
        let msg: String
    }
}

struct APIImageDTO: Decodable {
    let imageId: String
    let name: String?
    let category: String?
    let description: String?
    let difficultyLevel: String?
    let imageUrl: String
    let thumbnailUrl: String
    let previewUrl: String
    let estimatedMinutes: Int
    let isPremium: Bool
    let tags: [String]
    let isNewThisWeek: Bool
    let isTrending: Bool
    let isDailyPick: Bool
    let popularity: Int
    let createdAt: Date?
    let shareUrl: String?
    let width: Int?
    let height: Int?
    let paletteEntries: [APIPaletteEntryDTO]

    private enum CodingKeys: String, CodingKey {
        case imageId
        case name
        case category
        case description
        case difficultyLevel
        case imageUrl
        case thumbnailUrl
        case previewUrl
        case estimatedMinutes
        case isPremium
        case tags
        case isNewThisWeek
        case isTrending
        case isDailyPick
        case popularity
        case createdAt
        case shareUrl
        case width
        case height
        case paletteEntries
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        imageId = try container.decode(String.self, forKey: .imageId)
        name = try container.decodeIfPresent(String.self, forKey: .name)
        category = try container.decodeIfPresent(String.self, forKey: .category)
        description = try container.decodeIfPresent(String.self, forKey: .description)
        difficultyLevel = try container.decodeIfPresent(String.self, forKey: .difficultyLevel)
        imageUrl = try container.decode(String.self, forKey: .imageUrl)
        thumbnailUrl = try container.decode(String.self, forKey: .thumbnailUrl)
        previewUrl = try container.decode(String.self, forKey: .previewUrl)
        estimatedMinutes = try container.decodeIfPresent(Int.self, forKey: .estimatedMinutes) ?? 30
        isPremium = try container.decodeIfPresent(Bool.self, forKey: .isPremium) ?? false
        tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        isNewThisWeek = try container.decodeIfPresent(Bool.self, forKey: .isNewThisWeek) ?? false
        isTrending = try container.decodeIfPresent(Bool.self, forKey: .isTrending) ?? false
        isDailyPick = try container.decodeIfPresent(Bool.self, forKey: .isDailyPick) ?? false
        popularity = try container.decodeIfPresent(Int.self, forKey: .popularity) ?? 0
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt)
        shareUrl = try container.decodeIfPresent(String.self, forKey: .shareUrl)
        width = try container.decodeIfPresent(Int.self, forKey: .width)
        height = try container.decodeIfPresent(Int.self, forKey: .height)
        paletteEntries = container.decodeLossyArray(APIPaletteEntryDTO.self, forKey: .paletteEntries)
    }

    func artwork(baseURL: URL) -> Artwork {
        let palette = paletteEntries.map {
            PaletteColor(id: $0.colorIndex, nameKey: "\($0.colorIndex)", hex: $0.hex ?? "#7C5CFF")
        }
        return Artwork(
            id: imageId,
            titleKey: name ?? imageId,
            subtitleKey: description ?? "",
            category: ArtworkCategory.apiValue(category),
            difficulty: ArtworkDifficulty.apiValue(difficultyLevel),
            estimatedMinutes: estimatedMinutes,
            isPremium: isPremium,
            accentHex: palette.first?.hex ?? "#DCEFFF",
            tags: tags,
            palette: palette.isEmpty ? [PaletteColor(id: 1, nameKey: "1", hex: "#7C5CFF")] : palette,
            regions: [],
            isNewThisWeek: isNewThisWeek,
            isTrending: isTrending,
            isDailyPick: isDailyPick,
            popularity: popularity,
            createdAt: createdAt ?? Date(),
            imageURL: APIClient.resolveURL(imageUrl, relativeTo: baseURL),
            thumbnailURL: APIClient.resolveURL(thumbnailUrl, relativeTo: baseURL),
            previewURL: APIClient.resolveURL(previewUrl, relativeTo: baseURL),
            shareURL: APIClient.resolveURL(shareUrl, relativeTo: baseURL),
            imageWidth: width,
            imageHeight: height
        )
    }
}

struct APIPaletteEntryDTO: Decodable {
    let colorIndex: Int
    let hex: String?
    let rgb: [Int]?
}

private struct AnyDecodableValue: Decodable {
    init(from decoder: Decoder) throws {
        if var unkeyedContainer = try? decoder.unkeyedContainer() {
            while !unkeyedContainer.isAtEnd {
                _ = try? unkeyedContainer.decode(AnyDecodableValue.self)
            }
            return
        }

        if let keyedContainer = try? decoder.container(keyedBy: DynamicCodingKey.self) {
            for key in keyedContainer.allKeys {
                _ = try? keyedContainer.decode(AnyDecodableValue.self, forKey: key)
            }
            return
        }

        let singleValueContainer = try decoder.singleValueContainer()
        if singleValueContainer.decodeNil() { return }
        if (try? singleValueContainer.decode(Bool.self)) != nil { return }
        if (try? singleValueContainer.decode(Double.self)) != nil { return }
        if (try? singleValueContainer.decode(String.self)) != nil { return }
    }
}

private struct DynamicCodingKey: CodingKey {
    let stringValue: String
    let intValue: Int?

    init?(stringValue: String) {
        self.stringValue = stringValue
        self.intValue = nil
    }

    init?(intValue: Int) {
        self.stringValue = "\(intValue)"
        self.intValue = intValue
    }
}

private extension KeyedDecodingContainer {
    func decodeLossyArray<Element: Decodable>(_ type: Element.Type, forKey key: Key) -> [Element] {
        guard var container = try? nestedUnkeyedContainer(forKey: key) else {
            return []
        }
        var values: [Element] = []
        while !container.isAtEnd {
            if let value = try? container.decode(Element.self) {
                values.append(value)
            } else {
                _ = try? container.decode(AnyDecodableValue.self)
            }
        }
        return values
    }
}

struct APIDeviceSettingsDTO: Decodable {
    let deviceId: String
    let localeCode: String
    let appearance: String
    let notificationPreference: String
    let hasCompletedOnboarding: Bool
    let recentSearches: [String]
    let favoriteImageIds: [String]
    let selectedLanguageCode: String
    let hintBalance: Int
    let lastHintRefillDate: String?
    let streakCount: Int
    let isPremiumUnlocked: Bool
    let premiumSource: String?

    func appSettings() -> AppSettings {
        AppSettings(
            localeCode: localeCode,
            appearance: AppearanceMode(rawValue: appearance) ?? .light,
            notificationPreference: NotificationPreference(rawValue: notificationPreference) ?? .notDetermined,
            hasCompletedOnboarding: hasCompletedOnboarding,
            recentSearches: recentSearches,
            favoriteArtworkIDs: Set(favoriteImageIds),
            selectedLanguageCode: selectedLanguageCode,
            hintBalance: hintBalance,
            lastHintRefillDate: lastHintRefillDate.flatMap(Self.dateFormatter.date(from:)),
            streakCount: streakCount
        )
    }

    func premiumState() -> PremiumState {
        PremiumState(
            isPremiumUnlocked: isPremiumUnlocked,
            lastSource: premiumSource.flatMap(PremiumSource.init(rawValue:))
        )
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}

struct APIDeviceSettingsPatch: Encodable {
    let localeCode: String?
    let appearance: String?
    let notificationPreference: String?
    let hasCompletedOnboarding: Bool?
    let recentSearches: [String]?
    let favoriteImageIds: [String]?
    let selectedLanguageCode: String?
    let hintBalance: Int?
    let lastHintRefillDate: String?
    let streakCount: Int?
    let isPremiumUnlocked: Bool?
    let premiumSource: String?

    init(settings: AppSettings, premiumState: PremiumState? = nil) {
        localeCode = settings.localeCode
        appearance = settings.appearance.rawValue
        notificationPreference = settings.notificationPreference.rawValue
        hasCompletedOnboarding = settings.hasCompletedOnboarding
        recentSearches = settings.recentSearches
        favoriteImageIds = Array(settings.favoriteArtworkIDs).sorted()
        selectedLanguageCode = settings.selectedLanguageCode
        hintBalance = settings.hintBalance
        lastHintRefillDate = settings.lastHintRefillDate.map(Self.dateFormatter.string(from:))
        streakCount = settings.streakCount
        isPremiumUnlocked = premiumState?.isPremiumUnlocked
        premiumSource = premiumState?.lastSource?.rawValue
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}

struct APIPremiumRequest: Encodable {
    let source: String
}

struct APIDailyRewardDTO: Decodable {
    let awardedHints: Int
    let settings: APIDeviceSettingsDTO
}

private func decodeAPIDate(from string: String) -> Date? {
    let withFractional = ISO8601DateFormatter()
    withFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let date = withFractional.date(from: string) {
        return date
    }
    let standard = ISO8601DateFormatter()
    standard.formatOptions = [.withInternetDateTime]
    return standard.date(from: string)
}

extension JSONDecoder {
    static var api: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            guard let date = decodeAPIDate(from: string) else {
                throw DecodingError.dataCorruptedError(
                    in: container,
                    debugDescription: "Unexpected date format: \(string)"
                )
            }
            return date
        }
        return decoder
    }
}

extension JSONEncoder {
    static var api: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}

extension ArtworkCategory {
    static func apiValue(_ value: String?) -> ArtworkCategory {
        ArtworkCategory(apiValue: value)
    }
}

extension ArtworkDifficulty {
    static func apiValue(_ value: String?) -> ArtworkDifficulty {
        let normalized = (value ?? "").lowercased()
        return allCases.first(where: { normalized.contains($0.rawValue) }) ?? .medium
    }
}
