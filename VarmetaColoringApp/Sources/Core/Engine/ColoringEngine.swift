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
            filledRegionIDs: [],
            currentColorNumber: artwork.palette.first?.id,
            lockedColorNumber: nil,
            zoomScale: 1,
            canvasOffsetX: 0,
            canvasOffsetY: 0,
            totalTaps: 0,
            elapsedSeconds: 0,
            lastOpenedAt: Date(),
            startedAt: Date(),
            completedAt: nil,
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
        updated.currentColorNumber = nextSuggestedColorNumber(for: artwork, progress: updated)

        if isCompleted(artwork: artwork, progress: updated) {
            updated.completedAt = Date()
            return ColoringActionResult(progress: updated, feedback: .completed)
        }

        return ColoringActionResult(progress: updated, feedback: .filled(regionID: region.id))
    }

    static func undo(artwork: Artwork, progress: ArtworkProgress) -> ArtworkProgress {
        var updated = progress
        guard let snapshot = updated.undoStack.popLast() else { return updated }
        updated.filledRegionIDs = Set(snapshot.filledRegionIDs)
        updated.currentColorNumber = snapshot.currentColorNumber ?? nextSuggestedColorNumber(for: artwork, progress: updated)
        updated.lockedColorNumber = snapshot.lockedColorNumber
        updated.completedAt = isCompleted(artwork: artwork, progress: updated) ? updated.completedAt : nil
        return updated
    }

    static func reset(artwork: Artwork, progress: ArtworkProgress) -> ArtworkProgress {
        var updated = makeDefaultProgress(for: artwork)
        updated.elapsedSeconds = progress.elapsedSeconds
        updated.totalTaps = progress.totalTaps
        return updated
    }

    static func consumeHint(artwork: Artwork, progress: ArtworkProgress, selectedNumber: Int?) -> String? {
        let remainingRegions = artwork.regions.filter { !progress.filledRegionIDs.contains($0.id) }
        if let selectedNumber {
            return remainingRegions.first(where: { $0.number == selectedNumber })?.id ?? remainingRegions.first?.id
        }
        return remainingRegions.first?.id
    }

    static func remainingCount(for number: Int, artwork: Artwork, progress: ArtworkProgress) -> Int {
        artwork.regions.filter { $0.number == number && !progress.filledRegionIDs.contains($0.id) }.count
    }

    static func nextSuggestedColorNumber(for artwork: Artwork, progress: ArtworkProgress) -> Int? {
        if let locked = progress.lockedColorNumber,
           remainingCount(for: locked, artwork: artwork, progress: progress) > 0 {
            return locked
        }

        return artwork.palette.map(\.id).first(where: { remainingCount(for: $0, artwork: artwork, progress: progress) > 0 })
            ?? artwork.palette.last?.id
    }

    static func isCompleted(artwork: Artwork, progress: ArtworkProgress) -> Bool {
        progress.filledRegionIDs.count == artwork.regions.count
    }
}
