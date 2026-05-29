import Foundation

protocol ArtworkRepository {
    func homeSections(isOnline: Bool) async throws -> HomeSections
    func categories() -> [ArtworkCategory]
    func representativeArtwork(for category: ArtworkCategory) -> Artwork?
    func artworks(for category: ArtworkCategory, filter: FilterState) -> [Artwork]
    func artworks(filter: FilterState) -> [Artwork]
    func search(query: String, filter: FilterState) async throws -> [Artwork]
    func artwork(id: String) throws -> Artwork
}

final class RemoteArtworkRepository: ArtworkRepository {
    private let apiClient: APIClient
    private var cachedArtworks: [Artwork] = []

    init(apiClient: APIClient) {
        self.apiClient = apiClient
    }

    func homeSections(isOnline: Bool) async throws -> HomeSections {
        guard isOnline else {
            throw AppError.offline
        }
        let images: [APIImageDTO] = try await apiClient.send("api/images")
        cachedArtworks = images.map { $0.artwork(baseURL: apiClient.baseURL) }
        let source = cachedArtworks
        guard let first = source.first else {
            throw AppError.artworkNotFound
        }
        return HomeSections(
            dailyPick: source.first(where: \.isDailyPick) ?? first,
            newThisWeek: Array(source.filter(\.isNewThisWeek).sorted { $0.createdAt > $1.createdAt }.prefix(8)),
            trending: Array(source.filter(\.isTrending).sorted { $0.popularity > $1.popularity }.prefix(8))
        )
    }

    func categories() -> [ArtworkCategory] {
        var seen = Set<String>()
        var ordered: [ArtworkCategory] = []
        for artwork in cachedArtworks where seen.insert(artwork.category.id).inserted {
            ordered.append(artwork.category)
        }
        return ordered.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    func representativeArtwork(for category: ArtworkCategory) -> Artwork? {
        currentArtworks()
            .filter { $0.category == category }
            .max { $0.createdAt < $1.createdAt }
    }

    func artworks(for category: ArtworkCategory, filter: FilterState) -> [Artwork] {
        applyFilters(to: currentArtworks().filter { $0.category == category }, filter: filter)
    }

    func artworks(filter: FilterState) -> [Artwork] {
        applyFilters(to: currentArtworks(), filter: filter)
    }

    func search(query: String, filter: FilterState) async throws -> [Artwork] {
        let normalized = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return [] }
        let images: [APIImageDTO] = try await apiClient.send(
            "api/images",
            queryItems: [
                URLQueryItem(name: "search", value: normalized),
                URLQueryItem(name: "sort", value: filter.sort.apiValue)
            ]
        )
        let artworks = images.map { $0.artwork(baseURL: apiClient.baseURL) }
        mergeCachedArtworks(artworks)
        return applyFilters(to: artworks, filter: filter)
    }

    func artwork(id: String) throws -> Artwork {
        if let artwork = currentArtworks().first(where: { $0.id == id }) {
            return artwork
        }
        throw AppError.artworkNotFound
    }

    private func currentArtworks() -> [Artwork] {
        cachedArtworks
    }

    private func mergeCachedArtworks(_ artworks: [Artwork]) {
        var merged = Dictionary(uniqueKeysWithValues: cachedArtworks.map { ($0.id, $0) })
        for artwork in artworks {
            merged[artwork.id] = artwork
        }
        cachedArtworks = merged.values.sorted(by: sortComparator(.mostPopular))
    }

    private func applyFilters(to artworks: [Artwork], filter: FilterState) -> [Artwork] {
        artworks
            .filter { filter.selectedDifficulties.contains($0.difficulty) }
            .filter { artwork in filter.selectedColorRanges.contains(where: { $0.contains(artwork.colorCount) }) }
            .sorted(by: sortComparator(filter.sort))
    }

    private func sortComparator(_ sort: ArtworkSort) -> (Artwork, Artwork) -> Bool {
        switch sort {
        case .mostPopular:
            { $0.popularity > $1.popularity }
        case .newest:
            { $0.createdAt > $1.createdAt }
        case .mostColorful:
            { $0.colorCount > $1.colorCount }
        }
    }
}

struct InMemoryArtworkRepository: ArtworkRepository {
    private let artworks: [Artwork]
    private let cachedHomeSections: HomeSections

    init(artworks: [Artwork] = SeedData.artworks) {
        self.artworks = artworks
        guard let dailyPick = artworks.first(where: \.isDailyPick) else {
            fatalError("Seed data must include a daily pick artwork.")
        }
        self.cachedHomeSections = HomeSections(
            dailyPick: dailyPick,
            newThisWeek: artworks.filter(\.isNewThisWeek).sorted(by: { $0.createdAt > $1.createdAt }),
            trending: artworks.filter(\.isTrending).sorted(by: { $0.popularity > $1.popularity })
        )
    }

    func homeSections(isOnline: Bool) async throws -> HomeSections {
        if !isOnline {
            throw AppError.offline
        }
        return cachedHomeSections
    }

    func categories() -> [ArtworkCategory] {
        var seen = Set<String>()
        var ordered: [ArtworkCategory] = []
        for artwork in artworks where seen.insert(artwork.category.id).inserted {
            ordered.append(artwork.category)
        }
        return ordered
    }

    func representativeArtwork(for category: ArtworkCategory) -> Artwork? {
        artworks
            .filter { $0.category == category }
            .max { $0.createdAt < $1.createdAt }
    }

    func artworks(for category: ArtworkCategory, filter: FilterState) -> [Artwork] {
        applyFilters(to: artworks.filter { $0.category == category }, filter: filter)
    }

    func artworks(filter: FilterState) -> [Artwork] {
        applyFilters(to: artworks, filter: filter)
    }

    func search(query: String, filter: FilterState) async throws -> [Artwork] {
        let normalized = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else { return [] }
        let matched = artworks.filter { artwork in
            artwork.searchTokens().contains(where: { $0.contains(normalized) })
        }
        return applyFilters(to: matched, filter: filter)
    }

    func artwork(id: String) throws -> Artwork {
        guard let artwork = artworks.first(where: { $0.id == id }) else {
            throw AppError.artworkNotFound
        }
        return artwork
    }

    private func applyFilters(to artworks: [Artwork], filter: FilterState) -> [Artwork] {
        artworks
            .filter { filter.selectedDifficulties.contains($0.difficulty) }
            .filter { artwork in filter.selectedColorRanges.contains(where: { range in range.contains(artwork.colorCount) }) }
            .sorted(by: sortComparator(filter.sort))
    }

    private func sortComparator(_ sort: ArtworkSort) -> (Artwork, Artwork) -> Bool {
        switch sort {
        case .mostPopular:
            { lhs, rhs in lhs.popularity > rhs.popularity }
        case .newest:
            { lhs, rhs in lhs.createdAt > rhs.createdAt }
        case .mostColorful:
            { lhs, rhs in lhs.colorCount > rhs.colorCount }
        }
    }
}

extension ArtworkSort {
    var apiValue: String {
        switch self {
        case .mostPopular:
            "popular"
        case .newest:
            "newest"
        case .mostColorful:
            "colorful"
        }
    }
}

protocol ProgressRepository {
    func loadProgress() async throws -> [String: ArtworkProgress]
    func saveProgress(_ progress: [String: ArtworkProgress]) async throws
}

actor FileProgressRepository: ProgressRepository {
    private let fileURL: URL

    init(baseDirectory: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? URL(fileURLWithPath: NSTemporaryDirectory())) {
        let directory = baseDirectory.appendingPathComponent("Huely", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        self.fileURL = directory.appendingPathComponent("progress.json")
    }

    func loadProgress() async throws -> [String: ArtworkProgress] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [:] }
        let data = try Data(contentsOf: fileURL)
        return try JSONDecoder.iso8601.decode([String: ArtworkProgress].self, from: data)
    }

    func saveProgress(_ progress: [String: ArtworkProgress]) async throws {
        do {
            let data = try JSONEncoder.prettyPrinted.encode(progress)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            throw AppError.persistenceFailure
        }
    }
}

protocol SettingsRepository {
    func loadSettings() -> AppSettings
    func saveSettings(_ settings: AppSettings)
}

final class UserDefaultsSettingsRepository: SettingsRepository {
    private let defaults: UserDefaults
    private let key = "huely.settings"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func loadSettings() -> AppSettings {
        guard let data = defaults.data(forKey: key),
              let settings = try? JSONDecoder.iso8601.decode(AppSettings.self, from: data) else {
            return .default
        }
        return settings
    }

    func saveSettings(_ settings: AppSettings) {
        defaults.set(try? JSONEncoder.prettyPrinted.encode(settings), forKey: key)
    }
}

extension JSONEncoder {
    static var prettyPrinted: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}

extension JSONDecoder {
    static var iso8601: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
