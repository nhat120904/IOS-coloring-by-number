import Foundation

enum SeedData {
    static let artworks: [Artwork] = {
        let now = Date()

        return [
            makeArtwork(
                id: "moonlit-forest",
                titleKey: "artwork.moonlit.title",
                subtitleKey: "artwork.moonlit.subtitle",
                category: .landscapes,
                difficulty: .medium,
                estimatedMinutes: 45,
                isPremium: false,
                accentHex: "#DCEFFF",
                tags: ["forest", "night", "stars", "zen"],
                palette: paletteMoon,
                regions: moonTemplate,
                isNewThisWeek: false,
                isTrending: true,
                isDailyPick: true,
                popularity: 98,
                createdAt: now.addingTimeInterval(-1 * day)
            ),
            makeArtwork(
                id: "carnival-cat",
                titleKey: "artwork.carnival.title",
                subtitleKey: "artwork.carnival.subtitle",
                category: .animals,
                difficulty: .easy,
                estimatedMinutes: 22,
                isPremium: false,
                accentHex: "#FFE8E8",
                tags: ["cats", "playful", "festival"],
                palette: paletteCarnival,
                regions: catTemplate,
                isNewThisWeek: true,
                isTrending: true,
                isDailyPick: false,
                popularity: 84,
                createdAt: now.addingTimeInterval(-2 * day)
            ),
            makeArtwork(
                id: "kyoto-garden",
                titleKey: "artwork.kyoto.title",
                subtitleKey: "artwork.kyoto.subtitle",
                category: .landscapes,
                difficulty: .medium,
                estimatedMinutes: 36,
                isPremium: false,
                accentHex: "#E2FFE8",
                tags: ["kyoto", "garden", "zen", "bamboo"],
                palette: paletteGarden,
                regions: gardenTemplate,
                isNewThisWeek: true,
                isTrending: false,
                isDailyPick: false,
                popularity: 74,
                createdAt: now.addingTimeInterval(-3 * day)
            ),
            makeArtwork(
                id: "sunflower-field",
                titleKey: "artwork.sunflower.title",
                subtitleKey: "artwork.sunflower.subtitle",
                category: .flowers,
                difficulty: .easy,
                estimatedMinutes: 28,
                isPremium: false,
                accentHex: "#FFF4C7",
                tags: ["flower", "sunflower", "yellow", "summer"],
                palette: paletteSunflower,
                regions: sunflowerTemplate,
                isNewThisWeek: true,
                isTrending: false,
                isDailyPick: false,
                popularity: 69,
                createdAt: now.addingTimeInterval(-4 * day)
            ),
            makeArtwork(
                id: "blue-heron",
                titleKey: "artwork.heron.title",
                subtitleKey: "artwork.heron.subtitle",
                category: .animals,
                difficulty: .easy,
                estimatedMinutes: 24,
                isPremium: false,
                accentHex: "#DAE6FF",
                tags: ["blue heron", "bird", "ocean"],
                palette: paletteHeron,
                regions: heronTemplate,
                isNewThisWeek: false,
                isTrending: true,
                isDailyPick: false,
                popularity: 78,
                createdAt: now.addingTimeInterval(-5 * day)
            ),
            makeArtwork(
                id: "pink-flamingo",
                titleKey: "artwork.flamingo.title",
                subtitleKey: "artwork.flamingo.subtitle",
                category: .animals,
                difficulty: .medium,
                estimatedMinutes: 36,
                isPremium: false,
                accentHex: "#FFDDF6",
                tags: ["flamingo", "pink", "birds"],
                palette: paletteFlamingo,
                regions: flamingoTemplate,
                isNewThisWeek: false,
                isTrending: false,
                isDailyPick: false,
                popularity: 63,
                createdAt: now.addingTimeInterval(-6 * day)
            ),
            makeArtwork(
                id: "ocean-waves",
                titleKey: "artwork.ocean.title",
                subtitleKey: "artwork.ocean.subtitle",
                category: .landscapes,
                difficulty: .hard,
                estimatedMinutes: 40,
                isPremium: false,
                accentHex: "#DFF2FF",
                tags: ["ocean", "sea", "waves"],
                palette: paletteOcean,
                regions: oceanTemplate,
                isNewThisWeek: false,
                isTrending: true,
                isDailyPick: false,
                popularity: 90,
                createdAt: now.addingTimeInterval(-7 * day)
            ),
            makeArtwork(
                id: "mandala-starlight",
                titleKey: "artwork.starlight.title",
                subtitleKey: "artwork.starlight.subtitle",
                category: .mandalas,
                difficulty: .hard,
                estimatedMinutes: 48,
                isPremium: false,
                accentHex: "#ECE7FF",
                tags: ["mandala", "starlight", "meditation"],
                palette: paletteMandala,
                regions: mandalaTemplate,
                isNewThisWeek: false,
                isTrending: true,
                isDailyPick: false,
                popularity: 91,
                createdAt: now.addingTimeInterval(-8 * day)
            ),
            makeArtwork(
                id: "autumn-fox",
                titleKey: "artwork.autumn.title",
                subtitleKey: "artwork.autumn.subtitle",
                category: .animals,
                difficulty: .easy,
                estimatedMinutes: 32,
                isPremium: false,
                accentHex: "#FFE2B8",
                tags: ["fox", "autumn", "animals"],
                palette: paletteAutumn,
                regions: foxTemplate,
                isNewThisWeek: false,
                isTrending: false,
                isDailyPick: false,
                popularity: 72,
                createdAt: now.addingTimeInterval(-9 * day)
            ),
            makeArtwork(
                id: "royal-mandala",
                titleKey: "artwork.royal.title",
                subtitleKey: "artwork.royal.subtitle",
                category: .mandalas,
                difficulty: .hard,
                estimatedMinutes: 64,
                isPremium: true,
                accentHex: "#FFF1BF",
                tags: ["mandala", "premium", "gold", "zen"],
                palette: paletteRoyal,
                regions: mandalaTemplate,
                isNewThisWeek: false,
                isTrending: false,
                isDailyPick: false,
                popularity: 81,
                createdAt: now.addingTimeInterval(-10 * day)
            ),
            makeArtwork(
                id: "desert-fox",
                titleKey: "artwork.desert.title",
                subtitleKey: "artwork.desert.subtitle",
                category: .animals,
                difficulty: .medium,
                estimatedMinutes: 30,
                isPremium: false,
                accentHex: "#FFEACB",
                tags: ["fox", "desert", "sunset"],
                palette: paletteDesert,
                regions: desertTemplate,
                isNewThisWeek: false,
                isTrending: false,
                isDailyPick: false,
                popularity: 66,
                createdAt: now.addingTimeInterval(-11 * day)
            ),
            makeArtwork(
                id: "forest-mandala",
                titleKey: "artwork.forestMandala.title",
                subtitleKey: "artwork.forestMandala.subtitle",
                category: .mandalas,
                difficulty: .easy,
                estimatedMinutes: 24,
                isPremium: true,
                accentHex: "#E5FFE8",
                tags: ["mandala", "forest", "premium"],
                palette: paletteForestMandala,
                regions: mandalaTemplate,
                isNewThisWeek: true,
                isTrending: false,
                isDailyPick: false,
                popularity: 60,
                createdAt: now.addingTimeInterval(-12 * day)
            )
        ]
    }()

    private static let day: TimeInterval = 86_400

    private static func makeArtwork(
        id: String,
        titleKey: String,
        subtitleKey: String,
        category: ArtworkCategory,
        difficulty: ArtworkDifficulty,
        estimatedMinutes: Int,
        isPremium: Bool,
        accentHex: String,
        tags: [String],
        palette: [PaletteColor],
        regions: [ColorRegion],
        isNewThisWeek: Bool,
        isTrending: Bool,
        isDailyPick: Bool,
        popularity: Int,
        createdAt: Date
    ) -> Artwork {
        Artwork(
            id: id,
            titleKey: titleKey,
            subtitleKey: subtitleKey,
            category: category,
            difficulty: difficulty,
            estimatedMinutes: estimatedMinutes,
            isPremium: isPremium,
            accentHex: accentHex,
            tags: tags,
            palette: palette,
            regions: regions,
            isNewThisWeek: isNewThisWeek,
            isTrending: isTrending,
            isDailyPick: isDailyPick,
            popularity: popularity,
            createdAt: createdAt
        )
    }

    private static func palette(_ entries: [(Int, String, String)]) -> [PaletteColor] {
        entries.map { PaletteColor(id: $0.0, nameKey: $0.1, hex: $0.2) }
    }

    private static func rect(_ id: String, _ number: Int, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ radius: Double = 0.06) -> ColorRegion {
        ColorRegion(id: id, number: number, shape: .rectangle(x: x, y: y, width: w, height: h, cornerRadius: radius))
    }

    private static func ellipse(_ id: String, _ number: Int, _ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double) -> ColorRegion {
        ColorRegion(id: id, number: number, shape: .ellipse(cx: cx, cy: cy, rx: rx, ry: ry))
    }

    private static func polygon(_ id: String, _ number: Int, _ points: [(Double, Double)]) -> ColorRegion {
        ColorRegion(
            id: id,
            number: number,
            shape: .polygon(points: points.map { NormalizedPoint(x: $0.0, y: $0.1) })
        )
    }

    private static let paletteMoon = palette([
        (1, "color.skyBlue", "#2794F8"),
        (2, "color.lavender", "#8E67FF"),
        (3, "color.rose", "#E84A9A"),
        (4, "color.sun", "#F7A319"),
        (5, "color.lime", "#8BCB1F"),
        (6, "color.teal", "#21B7A8"),
        (7, "color.orange", "#FF8B3D"),
        (8, "color.blush", "#F3A9C3")
    ])

    private static let paletteCarnival = palette([
        (1, "color.confettiPink", "#FF8BB9"),
        (2, "color.confettiBlue", "#72B6FF"),
        (3, "color.confettiYellow", "#FFD45B"),
        (4, "color.confettiMint", "#8EE4D1"),
        (5, "color.confettiOrange", "#FF9F4B"),
        (6, "color.confettiPurple", "#B189FF")
    ])

    private static let paletteGarden = palette([
        (1, "color.moss", "#5CB85C"),
        (2, "color.sand", "#F5D77B"),
        (3, "color.skyBlue", "#77C4FF"),
        (4, "color.blossom", "#FFB3C7"),
        (5, "color.pond", "#46A6FF"),
        (6, "color.stone", "#CBD4E1")
    ])

    private static let paletteSunflower = palette([
        (1, "color.sun", "#F7C948"),
        (2, "color.honey", "#F0A202"),
        (3, "color.olive", "#9CCB3B"),
        (4, "color.skyBlue", "#7DCCFF"),
        (5, "color.soil", "#9C6B30"),
        (6, "color.cream", "#FFF2C2")
    ])

    private static let paletteHeron = palette([
        (1, "color.featherBlue", "#7DB8FF"),
        (2, "color.featherDeep", "#4C89D9"),
        (3, "color.skyBlue", "#CBE4FF"),
        (4, "color.reed", "#B8D879"),
        (5, "color.water", "#68C1F7"),
        (6, "color.sun", "#F6D265")
    ])

    private static let paletteFlamingo = palette([
        (1, "color.flamingoPink", "#FF7EAD"),
        (2, "color.flamingoLight", "#FFC2D7"),
        (3, "color.seafoam", "#89E0D1"),
        (4, "color.coral", "#FF9A6E"),
        (5, "color.skyBlue", "#7DC9FF"),
        (6, "color.sun", "#F6D86B")
    ])

    private static let paletteOcean = palette([
        (1, "color.deepSea", "#2167D9"),
        (2, "color.wave", "#2C97F8"),
        (3, "color.spray", "#87D3FF"),
        (4, "color.shell", "#F4D5A1"),
        (5, "color.reef", "#5BC9AB"),
        (6, "color.sunset", "#FF9F4B")
    ])

    private static let paletteMandala = palette([
        (1, "color.indigo", "#7067F5"),
        (2, "color.lilac", "#B89EFF"),
        (3, "color.skyBlue", "#8AD5FF"),
        (4, "color.sun", "#FFD25A"),
        (5, "color.rose", "#FF88B4"),
        (6, "color.mint", "#89E7C2")
    ])

    private static let paletteAutumn = palette([
        (1, "color.maple", "#FF8B3D"),
        (2, "color.peach", "#FFB37B"),
        (3, "color.sun", "#FFD25A"),
        (4, "color.sage", "#9FBC6D"),
        (5, "color.berry", "#E35B7F"),
        (6, "color.soil", "#8B5A2B")
    ])

    private static let paletteRoyal = palette([
        (1, "color.royalBlue", "#3365FF"),
        (2, "color.gold", "#F7C948"),
        (3, "color.plum", "#8357E5"),
        (4, "color.blush", "#F2A0D0"),
        (5, "color.ice", "#CBE8FF"),
        (6, "color.pearl", "#FFF7DA")
    ])

    private static let paletteDesert = palette([
        (1, "color.sunset", "#FF9545"),
        (2, "color.sand", "#F4C77D"),
        (3, "color.cactus", "#77B255"),
        (4, "color.skyBlue", "#8AD5FF"),
        (5, "color.clay", "#C97B4B"),
        (6, "color.dune", "#EAD29A")
    ])

    private static let paletteForestMandala = palette([
        (1, "color.forest", "#4C9B63"),
        (2, "color.mint", "#8FE4BE"),
        (3, "color.skyBlue", "#A4D9FF"),
        (4, "color.sun", "#F6D86B"),
        (5, "color.blossom", "#FFA6C9"),
        (6, "color.stone", "#D7E0E9")
    ])

    private static let moonTemplate: [ColorRegion] = [
        rect("m-1", 1, 0.08, 0.60, 0.24, 0.22),
        rect("m-2", 2, 0.36, 0.60, 0.24, 0.22),
        rect("m-3", 3, 0.64, 0.60, 0.24, 0.22),
        ellipse("m-4", 4, 0.25, 0.33, 0.13, 0.13),
        ellipse("m-5", 5, 0.50, 0.28, 0.10, 0.10),
        ellipse("m-6", 6, 0.74, 0.35, 0.11, 0.11),
        polygon("m-7", 7, [(0.16, 0.10), (0.30, 0.18), (0.24, 0.34), (0.08, 0.22)]),
        polygon("m-8", 8, [(0.70, 0.14), (0.86, 0.20), (0.80, 0.36), (0.64, 0.28)])
    ]

    private static let catTemplate: [ColorRegion] = [
        ellipse("c-1", 1, 0.50, 0.55, 0.24, 0.26),
        polygon("c-2", 2, [(0.31, 0.28), (0.42, 0.12), (0.47, 0.30)]),
        polygon("c-3", 3, [(0.53, 0.30), (0.58, 0.12), (0.69, 0.28)]),
        ellipse("c-4", 4, 0.40, 0.54, 0.07, 0.07),
        ellipse("c-5", 5, 0.60, 0.54, 0.07, 0.07),
        rect("c-6", 6, 0.22, 0.72, 0.16, 0.12),
        rect("c-7", 1, 0.42, 0.74, 0.16, 0.12),
        rect("c-8", 3, 0.62, 0.72, 0.16, 0.12)
    ]

    private static let gardenTemplate: [ColorRegion] = [
        rect("g-1", 1, 0.10, 0.60, 0.26, 0.22),
        rect("g-2", 2, 0.38, 0.60, 0.26, 0.22),
        rect("g-3", 3, 0.66, 0.60, 0.18, 0.22),
        ellipse("g-4", 4, 0.22, 0.28, 0.12, 0.12),
        ellipse("g-5", 5, 0.50, 0.28, 0.12, 0.12),
        ellipse("g-6", 6, 0.78, 0.28, 0.10, 0.10)
    ]

    private static let sunflowerTemplate: [ColorRegion] = [
        ellipse("s-1", 1, 0.50, 0.26, 0.14, 0.14),
        rect("s-2", 2, 0.46, 0.40, 0.08, 0.25, 0.03),
        ellipse("s-3", 3, 0.28, 0.58, 0.12, 0.08),
        ellipse("s-4", 3, 0.72, 0.58, 0.12, 0.08),
        rect("s-5", 4, 0.10, 0.72, 0.28, 0.14),
        rect("s-6", 5, 0.40, 0.72, 0.20, 0.14),
        rect("s-7", 6, 0.62, 0.72, 0.28, 0.14)
    ]

    private static let heronTemplate: [ColorRegion] = [
        rect("h-1", 1, 0.16, 0.68, 0.68, 0.14),
        polygon("h-2", 2, [(0.48, 0.20), (0.62, 0.32), (0.54, 0.64), (0.40, 0.50)]),
        rect("h-3", 3, 0.46, 0.62, 0.08, 0.18, 0.03),
        ellipse("h-4", 4, 0.26, 0.50, 0.11, 0.11),
        ellipse("h-5", 5, 0.74, 0.50, 0.11, 0.11),
        polygon("h-6", 6, [(0.66, 0.18), (0.82, 0.22), (0.72, 0.34)])
    ]

    private static let flamingoTemplate: [ColorRegion] = [
        ellipse("f-1", 1, 0.48, 0.48, 0.16, 0.20),
        ellipse("f-2", 2, 0.62, 0.28, 0.08, 0.08),
        rect("f-3", 3, 0.44, 0.66, 0.04, 0.18, 0.02),
        rect("f-4", 3, 0.54, 0.66, 0.04, 0.18, 0.02),
        ellipse("f-5", 4, 0.22, 0.74, 0.10, 0.08),
        ellipse("f-6", 5, 0.78, 0.72, 0.10, 0.08),
        polygon("f-7", 6, [(0.66, 0.26), (0.80, 0.30), (0.72, 0.40)])
    ]

    private static let oceanTemplate: [ColorRegion] = [
        rect("o-1", 1, 0.08, 0.66, 0.84, 0.18),
        rect("o-2", 2, 0.08, 0.48, 0.84, 0.12),
        rect("o-3", 3, 0.08, 0.30, 0.84, 0.12),
        ellipse("o-4", 4, 0.20, 0.18, 0.10, 0.10),
        ellipse("o-5", 5, 0.50, 0.16, 0.10, 0.10),
        ellipse("o-6", 6, 0.80, 0.18, 0.10, 0.10)
    ]

    private static let mandalaTemplate: [ColorRegion] = [
        ellipse("ma-1", 1, 0.50, 0.50, 0.16, 0.16),
        ellipse("ma-2", 2, 0.50, 0.22, 0.11, 0.11),
        ellipse("ma-3", 3, 0.78, 0.50, 0.11, 0.11),
        ellipse("ma-4", 4, 0.50, 0.78, 0.11, 0.11),
        ellipse("ma-5", 5, 0.22, 0.50, 0.11, 0.11),
        ellipse("ma-6", 6, 0.30, 0.30, 0.09, 0.09),
        ellipse("ma-7", 1, 0.70, 0.30, 0.09, 0.09),
        ellipse("ma-8", 2, 0.70, 0.70, 0.09, 0.09),
        ellipse("ma-9", 3, 0.30, 0.70, 0.09, 0.09)
    ]

    private static let foxTemplate: [ColorRegion] = [
        ellipse("x-1", 1, 0.50, 0.52, 0.20, 0.22),
        polygon("x-2", 2, [(0.34, 0.30), (0.42, 0.12), (0.48, 0.32)]),
        polygon("x-3", 2, [(0.52, 0.32), (0.58, 0.12), (0.66, 0.30)]),
        ellipse("x-4", 3, 0.50, 0.64, 0.11, 0.08),
        ellipse("x-5", 4, 0.24, 0.74, 0.12, 0.08),
        ellipse("x-6", 5, 0.76, 0.74, 0.12, 0.08),
        rect("x-7", 6, 0.40, 0.80, 0.20, 0.08, 0.03)
    ]

    private static let desertTemplate: [ColorRegion] = [
        rect("d-1", 1, 0.10, 0.68, 0.80, 0.16),
        rect("d-2", 2, 0.10, 0.50, 0.80, 0.10),
        rect("d-3", 3, 0.30, 0.28, 0.08, 0.26, 0.03),
        rect("d-4", 3, 0.60, 0.26, 0.08, 0.30, 0.03),
        ellipse("d-5", 4, 0.18, 0.22, 0.12, 0.12),
        ellipse("d-6", 5, 0.82, 0.22, 0.12, 0.12),
        ellipse("d-7", 6, 0.50, 0.34, 0.14, 0.08)
    ]
}
