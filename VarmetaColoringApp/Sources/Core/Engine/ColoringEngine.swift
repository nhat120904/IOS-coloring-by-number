import Foundation

enum ColoringFeedback: Equatable {
    case filled(regionID: String)
    case alreadyFilled
    case wrongColor(expected: Int?)
    case missingColorSelection
    case completed
}

struct ColoringActionResult: Equatable {
    let progress: ArtworkProgress
    let feedback: ColoringFeedback
}

enum ColoringEngine {
    static func makeDefaultProgress(for artwork: Artwork) -> ArtworkProgress {
        ArtworkProgress(
            id: artwork.id,
            currentColorNumber: artwork.palette.first?.id,
            lockedColorNumber: nil,
            zoomScale: 1,
            canvasOffsetX: 0,
            canvasOffsetY: 0,
            totalTaps: 0,
            elapsedSeconds: 0,
            lastOpenedAt: Date(),
            startedAt: Date(),
            undoStack: []
        )
    }

    static func applyTap(
        on regionID: String?,
        selectedNumber: Int?,
        artwork: Artwork,
        progress: ArtworkProgress
    ) -> ColoringActionResult {
        var updated = progress
        updated.totalTaps += 1
        updated.lastOpenedAt = Date()

        guard let selectedNumber else {
            return ColoringActionResult(progress: updated, feedback: .missingColorSelection)
        }

        guard let regionID, let region = artwork.regions.first(where: { $0.id == regionID }) else {
            return ColoringActionResult(progress: updated, feedback: .wrongColor(expected: nil))
        }

        if updated.filledRegionIDs.contains(region.id) {
            return ColoringActionResult(progress: updated, feedback: .alreadyFilled)
        }

        guard region.number == selectedNumber else {
            return ColoringActionResult(progress: updated, feedback: .wrongColor(expected: region.number))
        }

        updated.undoStack.append(
            ArtworkProgressSnapshot(
                filledRegionIDs: Array(updated.filledRegionIDs),
                currentColorNumber: updated.currentColorNumber,
                lockedColorNumber: updated.lockedColorNumber
            )
        )
        updated.filledRegionIDs.insert(region.id)

        if isCompleted(artwork: artwork, progress: updated) {
            updated.completedAt = Date()
            return ColoringActionResult(progress: updated, feedback: .completed)
        }

        updated.currentColorNumber = nextSuggestedColorNumber(for: artwork, progress: updated)
        return ColoringActionResult(progress: updated, feedback: .filled(regionID: region.id))
    }

    static func applyFacetTap(
        facetID: String?,
        facetNumber: Int?,
        selectedNumber: Int?,
        artwork: Artwork,
        progress: ArtworkProgress
    ) -> ColoringActionResult {
        var updated = progress
        updated.totalTaps += 1
        updated.lastOpenedAt = Date()

        guard let selectedNumber else {
            return ColoringActionResult(progress: updated, feedback: .missingColorSelection)
        }

        guard let facetID, let facetNumber else {
            return ColoringActionResult(progress: updated, feedback: .wrongColor(expected: nil))
        }

        if updated.filledRegionIDs.contains(facetID) {
            return ColoringActionResult(progress: updated, feedback: .alreadyFilled)
        }

        guard facetNumber == selectedNumber else {
            return ColoringActionResult(progress: updated, feedback: .wrongColor(expected: facetNumber))
        }

        updated.undoStack.append(
            ArtworkProgressSnapshot(
                filledRegionIDs: Array(updated.filledRegionIDs),
                currentColorNumber: updated.currentColorNumber,
                lockedColorNumber: updated.lockedColorNumber
            )
        )
        updated.filledRegionIDs.insert(facetID)
        updated.remainingCounts = remainingCounts(artwork: artwork, progress: updated)
        updated.completionPercentage = completionPercentage(artwork: artwork, progress: updated)

        if isCompleted(artwork: artwork, progress: updated) {
            updated.completedAt = Date()
            return ColoringActionResult(progress: updated, feedback: .completed)
        }

        updated.currentColorNumber = nextSuggestedColorNumber(for: artwork, progress: updated)
        return ColoringActionResult(progress: updated, feedback: .filled(regionID: facetID))
    }

    static func undo(artwork: Artwork, progress: ArtworkProgress) -> ArtworkProgress {
        var updated = progress
        guard let snapshot = updated.undoStack.popLast() else { return updated }
        updated.filledRegionIDs = Set(snapshot.filledRegionIDs)
        updated.currentColorNumber = snapshot.currentColorNumber ?? nextSuggestedColorNumber(for: artwork, progress: updated)
        updated.lockedColorNumber = snapshot.lockedColorNumber
        updated.remainingCounts = remainingCounts(artwork: artwork, progress: updated)
        updated.completionPercentage = completionPercentage(artwork: artwork, progress: updated)
        updated.completedAt = isCompleted(artwork: artwork, progress: updated) ? updated.completedAt : nil
        return updated
    }

    static func reset(artwork: Artwork, progress: ArtworkProgress) -> ArtworkProgress {
        var updated = makeDefaultProgress(for: artwork)
        updated.elapsedSeconds = progress.elapsedSeconds
        updated.totalTaps = progress.totalTaps
        updated.fillMode = progress.fillMode
        updated.regionColorNumbers = progress.regionColorNumbers
        updated.remainingCounts = remainingCounts(artwork: artwork, progress: updated)
        updated.completionPercentage = 0
        return updated
    }

    static func consumeHint(artwork: Artwork, progress: ArtworkProgress, selectedNumber: Int?) -> String? {
        if let regionColorNumbers = progress.regionColorNumbers {
            let remaining = regionColorNumbers
                .filter { !progress.filledRegionIDs.contains($0.key) }
                .sorted { lhs, rhs in lhs.key.localizedStandardCompare(rhs.key) == .orderedAscending }
            if let selectedNumber {
                return remaining.first(where: { $0.value == selectedNumber })?.key
            }
            return remaining.first?.key
        }

        let remainingRegions = artwork.regions.filter { !progress.filledRegionIDs.contains($0.id) }
        if let selectedNumber {
            return remainingRegions.first(where: { $0.number == selectedNumber })?.id
        }
        return remainingRegions.first?.id
    }

    static func remainingCount(for number: Int, artwork: Artwork, progress: ArtworkProgress) -> Int {
        if let regionColorNumbers = progress.regionColorNumbers {
            return regionColorNumbers.filter { $0.value == number && !progress.filledRegionIDs.contains($0.key) }.count
        }
        return artwork.regions.filter { $0.number == number && !progress.filledRegionIDs.contains($0.id) }.count
    }

    static func nextSuggestedColorNumber(for artwork: Artwork, progress: ArtworkProgress) -> Int? {
        if let locked = progress.lockedColorNumber,
           remainingCount(for: locked, artwork: artwork, progress: progress) > 0 {
            return locked
        }

        if let current = progress.currentColorNumber,
           remainingCount(for: current, artwork: artwork, progress: progress) > 0 {
            return current
        }

        return artwork.palette.map(\.id).first(where: { remainingCount(for: $0, artwork: artwork, progress: progress) > 0 })
            ?? artwork.palette.last?.id
    }

    static func isCompleted(artwork: Artwork, progress: ArtworkProgress) -> Bool {
        let total = progress.totalRegionCount(for: artwork)
        return total > 0 && progress.filledRegionIDs.count == total
    }

    static func completionPercentage(artwork: Artwork, progress: ArtworkProgress) -> Int {
        let total = progress.totalRegionCount(for: artwork)
        guard total > 0 else { return 0 }
        return Int((Double(progress.filledRegionIDs.count) / Double(total)) * 100)
    }

    static func remainingCounts(artwork: Artwork, progress: ArtworkProgress) -> [Int: Int] {
        Dictionary(uniqueKeysWithValues: artwork.palette.map { color in
            (color.id, remainingCount(for: color.id, artwork: artwork, progress: progress))
        })
    }
}
