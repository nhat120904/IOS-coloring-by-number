import CoreGraphics
import Foundation

protocol ColoringSessionService {
    func startSession(deviceID: String, artworkID: String, reset: Bool) async throws -> ArtworkProgress
    func color(sessionID: String, x: Int, y: Int, colorIndex: Int) async throws -> ArtworkProgress
    func undo(sessionID: String) async throws -> ArtworkProgress
    func redo(sessionID: String) async throws -> ArtworkProgress
    func updateState(sessionID: String, currentColorIndex: Int?, zoomScale: Double, offset: CGSize) async throws -> ArtworkProgress
    func hint(sessionID: String, colorIndex: Int?) async throws -> APIHintDTO
    func delete(sessionID: String) async throws
}

struct RemoteColoringSessionService: ColoringSessionService {
    let apiClient: APIClient

    func startSession(deviceID: String, artworkID: String, reset: Bool = false) async throws -> ArtworkProgress {
        let response: APISessionDTO = try await apiClient.send(
            "api/sessions",
            method: .post,
            body: APISessionStartRequest(deviceId: deviceID, imageId: artworkID, reset: reset)
        )
        return response.progress(baseURL: apiClient.baseURL)
    }

    func color(sessionID: String, x: Int, y: Int, colorIndex: Int) async throws -> ArtworkProgress {
        let response: APISessionDTO = try await apiClient.send(
            "api/sessions/\(sessionID)/color",
            method: .post,
            body: APIColorRequest(
                x: x,
                y: y,
                colorIndex: colorIndex,
                fillOriginalColor: false
            )
        )
        return response.progress(baseURL: apiClient.baseURL)
    }

    func undo(sessionID: String) async throws -> ArtworkProgress {
        let response: APISessionDTO = try await apiClient.send(
            "api/sessions/\(sessionID)/backward",
            method: .post,
            body: Optional<EmptyBody>.none
        )
        return response.progress(baseURL: apiClient.baseURL)
    }

    func redo(sessionID: String) async throws -> ArtworkProgress {
        let response: APISessionDTO = try await apiClient.send(
            "api/sessions/\(sessionID)/forward",
            method: .post,
            body: Optional<EmptyBody>.none
        )
        return response.progress(baseURL: apiClient.baseURL)
    }

    func updateState(sessionID: String, currentColorIndex: Int?, zoomScale: Double, offset: CGSize) async throws -> ArtworkProgress {
        let response: APISessionDTO = try await apiClient.send(
            "api/sessions/\(sessionID)/state",
            method: .patch,
            body: APISessionStatePatch(
                currentColorIndex: currentColorIndex,
                zoomScale: zoomScale,
                canvasOffsetX: offset.width,
                canvasOffsetY: offset.height
            )
        )
        return response.progress(baseURL: apiClient.baseURL)
    }

    func hint(sessionID: String, colorIndex: Int?) async throws -> APIHintDTO {
        try await apiClient.send(
            "api/sessions/\(sessionID)/hint",
            method: .post,
            body: APIHintRequest(colorIndex: colorIndex)
        )
    }

    func delete(sessionID: String) async throws {
        let _: EmptyResponse = try await apiClient.send(
            "api/sessions/\(sessionID)",
            method: .delete,
            body: Optional<EmptyBody>.none
        )
    }
}

struct LocalColoringSessionService: ColoringSessionService {
    func startSession(deviceID: String, artworkID: String, reset: Bool) async throws -> ArtworkProgress {
        throw AppError.offline
    }

    func color(sessionID: String, x: Int, y: Int, colorIndex: Int) async throws -> ArtworkProgress {
        throw AppError.offline
    }

    func undo(sessionID: String) async throws -> ArtworkProgress {
        throw AppError.offline
    }

    func redo(sessionID: String) async throws -> ArtworkProgress {
        throw AppError.offline
    }

    func updateState(sessionID: String, currentColorIndex: Int?, zoomScale: Double, offset: CGSize) async throws -> ArtworkProgress {
        throw AppError.offline
    }

    func hint(sessionID: String, colorIndex: Int?) async throws -> APIHintDTO {
        throw AppError.offline
    }

    func delete(sessionID: String) async throws {}
}
