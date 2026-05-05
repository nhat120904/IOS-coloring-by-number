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
        method: HTTPMethod = .get
    ) async throws -> Response {
        try await send(path, method: method, body: Optional<EmptyBody>.none)
    }

    func send<Response: Decodable, Body: Encodable>(
        _ path: String,
        method: HTTPMethod = .get,
        body: Body?
    ) async throws -> Response {
        let normalizedPath = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let url = baseURL.appendingPathComponent(normalizedPath)
        var request = URLRequest(url: url)
        request.httpMethod = method.rawValue
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpBody = try JSONEncoder.api.encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        logColorRequest(request, path: normalizedPath)

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AppError.persistenceFailure
        }
        logColorResponse(data: data, response: httpResponse, path: normalizedPath)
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

    private func logColorRequest(_ request: URLRequest, path: String) {
        guard path.hasSuffix("/color") else { return }
        let headers = request.allHTTPHeaderFields ?? [:]
        let body = request.httpBody.flatMap { String(data: $0, encoding: .utf8) } ?? "<empty>"
        print(
            """
            [Color API] Request
            method: \(request.httpMethod ?? "")
            url: \(request.url?.absoluteString ?? "")
            headers: \(headers)
            body: \(body)
            """
        )
    }

    private func logColorResponse(data: Data, response: HTTPURLResponse, path: String) {
        guard path.hasSuffix("/color") else { return }
        let body = String(data: data, encoding: .utf8) ?? "<non-utf8 body>"
        print(
            """
            [Color API] Response
            status: \(response.statusCode)
            url: \(response.url?.absoluteString ?? "")
            body: \(body)
            """
        )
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

struct APISessionDTO: Decodable {
    let sessionId: String
    let imageId: String
    let currentStep: Int
    let renderUrl: String
    let status: String
    let completenessPercentage: Int
    let width: Int?
    let height: Int?
    let filledSegmentCount: Int
    let totalSegmentCount: Int
    let remainingCounts: [String: Int]
    let currentColorIndex: Int?
    let canvasState: APICanvasStateDTO?

    func progress(baseURL: URL) -> ArtworkProgress {
        var progress = ArtworkProgress(
            id: imageId,
            sessionID: sessionId,
            filledRegionIDs: Set((0 ..< filledSegmentCount).map { "remote-\($0)" }),
            currentColorNumber: currentColorIndex,
            lockedColorNumber: nil,
            zoomScale: canvasState?.zoomScale ?? 1,
            canvasOffsetX: canvasState?.canvasOffsetX ?? 0,
            canvasOffsetY: canvasState?.canvasOffsetY ?? 0,
            renderURL: APIClient.resolveURL(renderUrl, relativeTo: baseURL),
            imageWidth: width,
            imageHeight: height,
            completionPercentage: completenessPercentage,
            remainingCounts: Dictionary(uniqueKeysWithValues: remainingCounts.compactMap { key, value in
                guard let intKey = Int(key) else { return nil }
                return (intKey, value)
            }),
            totalTaps: currentStep,
            elapsedSeconds: 0,
            lastOpenedAt: Date(),
            startedAt: Date(),
            completedAt: status == "Complete" ? Date() : nil,
            undoStack: []
        )
        if progress.currentColorNumber == nil {
            progress.currentColorNumber = progress.remainingCounts?
                .filter { _, value in value > 0 }
                .map(\.key)
                .min()
        }
        return progress
    }
}

struct APICanvasStateDTO: Decodable {
    let zoomScale: Double
    let canvasOffsetX: Double
    let canvasOffsetY: Double
}

struct APISessionStartRequest: Encodable {
    let deviceId: String
    let imageId: String
    var reset = false
}

struct APIColorRequest: Encodable {
    let x: Int
    let y: Int
    let colorIndex: Int
    let fillOriginalColor: Bool
}

struct APISessionStatePatch: Encodable {
    let currentColorIndex: Int?
    let zoomScale: Double?
    let canvasOffsetX: Double?
    let canvasOffsetY: Double?
}

struct APIHintRequest: Encodable {
    let colorIndex: Int?
}

struct APIHintDTO: Decodable {
    let x: Int
    let y: Int
    let colorIndex: Int
    let hintBalance: Int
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

extension JSONDecoder {
    static var api: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .iso8601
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
        let normalized = (value ?? "").lowercased()
        return allCases.first(where: { normalized.contains($0.rawValue) }) ?? .fantasy
    }
}

extension ArtworkDifficulty {
    static func apiValue(_ value: String?) -> ArtworkDifficulty {
        let normalized = (value ?? "").lowercased()
        return allCases.first(where: { normalized.contains($0.rawValue) }) ?? .medium
    }
}
