import SwiftUI

func imagePixelCoordinate(
    from location: CGPoint,
    in artRect: CGRect,
    imageWidth width: Int?,
    imageHeight height: Int?
) -> (x: Int, y: Int)? {
    guard let width,
          let height,
          width > 0,
          height > 0,
          artRect.contains(location) else {
        return nil
    }
    let normalizedX = (location.x - artRect.minX) / artRect.width
    let normalizedY = (location.y - artRect.minY) / artRect.height
    return (
        x: min(max(Int(normalizedX * CGFloat(width)), 0), width - 1),
        y: min(max(Int(normalizedY * CGFloat(height)), 0), height - 1)
    )
}

extension RegionShape {
    func path(in rect: CGRect) -> Path {
        switch self {
        case .rectangle(let x, let y, let width, let height, let cornerRadius):
            let regionRect = CGRect(
                x: rect.minX + rect.width * x,
                y: rect.minY + rect.height * y,
                width: rect.width * width,
                height: rect.height * height
            )
            return Path(roundedRect: regionRect, cornerRadius: rect.width * cornerRadius)
        case .ellipse(let cx, let cy, let rx, let ry):
            let regionRect = CGRect(
                x: rect.minX + rect.width * (cx - rx),
                y: rect.minY + rect.height * (cy - ry),
                width: rect.width * rx * 2,
                height: rect.height * ry * 2
            )
            return Path(ellipseIn: regionRect)
        case .polygon(let points):
            var path = Path()
            guard let first = points.first else { return path }
            path.move(to: CGPoint(x: rect.minX + rect.width * first.x, y: rect.minY + rect.height * first.y))
            for point in points.dropFirst() {
                path.addLine(to: CGPoint(x: rect.minX + rect.width * point.x, y: rect.minY + rect.height * point.y))
            }
            path.closeSubpath()
            return path
        }
    }

    func center(in rect: CGRect) -> CGPoint {
        switch self {
        case .rectangle(let x, let y, let width, let height, _):
            return CGPoint(x: rect.minX + rect.width * (x + width / 2), y: rect.minY + rect.height * (y + height / 2))
        case .ellipse(let cx, let cy, _, _):
            return CGPoint(x: rect.minX + rect.width * cx, y: rect.minY + rect.height * cy)
        case .polygon(let points):
            guard !points.isEmpty else { return CGPoint(x: rect.midX, y: rect.midY) }
            let x = points.map(\.x).reduce(0, +) / Double(points.count)
            let y = points.map(\.y).reduce(0, +) / Double(points.count)
            return CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
        }
    }
}

struct ArtworkThumbnailView: View {
    let artwork: Artwork
    let progress: ArtworkProgress?
    var highlightedRegionID: String? = nil

    var body: some View {
        GeometryReader { proxy in
            let rect = proxy.frame(in: .local).insetBy(dx: 10, dy: 10)

            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color(hex: artwork.accentHex).opacity(0.30))

                if let imageURL = progress?.renderURL ?? artwork.thumbnailURL ?? artwork.previewURL {
                    AsyncImage(url: imageURL) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFit()
                        case .failure:
                            Image(systemName: "photo")
                                .foregroundStyle(AppTheme.muted)
                        case .empty:
                            ProgressView()
                        @unknown default:
                            EmptyView()
                        }
                    }
                    .padding(8)
                }

                ForEach(artwork.regions, id: \.id) { region in
                    let paletteColor = artwork.palette.first(where: { $0.id == region.number }).map { Color(hex: $0.hex) } ?? AppTheme.primary
                    let isFilled = progress?.filledRegionIDs.contains(region.id) ?? false
                    let fillColor = isFilled ? paletteColor : Color.white

                    region.shape.path(in: rect)
                        .fill(fillColor)
                        .overlay(
                            region.shape.path(in: rect)
                                .stroke(highlightedRegionID == region.id ? AppTheme.primary : AppTheme.neutral.opacity(0.8), lineWidth: highlightedRegionID == region.id ? 3 : 2)
                        )
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 20))
        }
    }
}

struct ArtworkCardView: View {
    let artwork: Artwork
    let progress: ArtworkProgress?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack(alignment: .topTrailing) {
                    ArtworkThumbnailView(artwork: artwork, progress: progress)
                        .frame(height: 122)
                    if artwork.isPremium {
                        Text("label.premium".localized)
                            .font(AppTextStyle.label())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(AppTheme.primary)
                            .clipShape(Capsule())
                            .padding(8)
                    } else if let progress, !progress.filledRegionIDs.isEmpty, !progress.isCompleted {
                        Text("\(completionPercentage(progress: progress))%")
                            .font(AppTextStyle.label())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(AppTheme.neutral.opacity(0.82))
                            .clipShape(Capsule())
                            .padding(8)
                    }
                }

                Text(artwork.titleKey.localized)
                    .font(AppTextStyle.bodyMedium())
                    .foregroundStyle(AppTheme.neutral)
                    .multilineTextAlignment(.leading)

                HStack(spacing: 8) {
                    Label("\(artwork.colorCount) " + "artwork.colors".localized.lowercased(), systemImage: "paintpalette")
                    Text(artwork.difficulty.titleKey.localized)
                }
                .font(AppTextStyle.bodySmall())
                .foregroundStyle(AppTheme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
    }

    private func completionPercentage(progress: ArtworkProgress) -> Int {
        guard artwork.regions.count > 0 else {
            return 0
        }
        return Int((Double(progress.filledRegionIDs.count) / Double(artwork.regions.count)) * 100)
    }
}

struct InteractiveArtworkCanvas: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    let artwork: Artwork
    let progress: ArtworkProgress

    @State private var gestureScale: CGFloat = 1
    @State private var dragOffset: CGSize = .zero

    var body: some View {
        GeometryReader { proxy in
            let canvasRect = canvasRect(in: proxy.size)
            let baseRect = imageRect(in: canvasRect)
            let totalScale = max(1, progress.zoomScale * gestureScale)
            let proposedOffset = CGSize(
                width: progress.canvasOffsetX + dragOffset.width,
                height: progress.canvasOffsetY + dragOffset.height
            )
            let totalOffset = clampedOffset(proposedOffset, scale: totalScale, baseRect: baseRect, bounds: canvasRect)
            let artRect = scaledRect(from: baseRect, scale: totalScale, offset: totalOffset)

            ZStack {
                RoundedRectangle(cornerRadius: 28)
                    .fill(Color.white)

                if let renderURL = progress.renderURL ?? artwork.previewURL {
                    AsyncImage(url: renderURL) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFit()
                                .frame(width: artRect.width, height: artRect.height)
                        case .failure:
                            Image(systemName: "photo")
                                .font(.system(size: 48))
                                .foregroundStyle(AppTheme.muted)
                        case .empty:
                            ProgressView()
                        @unknown default:
                            EmptyView()
                        }
                    }
                    .frame(width: artRect.width, height: artRect.height)
                    .position(x: artRect.midX, y: artRect.midY)
                }

                ForEach(artwork.regions, id: \.id) { region in
                    let paletteColor = artwork.palette.first(where: { $0.id == region.number }).map { Color(hex: $0.hex) } ?? AppTheme.primary
                    let isFilled = progress.filledRegionIDs.contains(region.id)
                    let fillColor = isFilled ? paletteColor : Color.white
                    let strokeColor = coordinator.highlightedRegionID == region.id ? AppTheme.primary : AppTheme.neutral

                    region.shape.path(in: artRect)
                        .fill(fillColor)
                        .overlay(
                            region.shape.path(in: artRect)
                                .stroke(strokeColor, lineWidth: coordinator.highlightedRegionID == region.id ? 4 : 3)
                        )

                    if !isFilled {
                        let center = region.shape.center(in: artRect)
                        Text("\(region.number)")
                            .font(.system(size: max(11, artRect.width * 0.045), weight: .semibold, design: .rounded))
                            .foregroundStyle(AppTheme.neutral)
                            .position(center)
                    }
                }
            }
            .frame(width: canvasRect.width, height: canvasRect.height)
            .clipShape(RoundedRectangle(cornerRadius: 28))
            .overlay {
                RoundedRectangle(cornerRadius: 28)
                    .stroke(AppTheme.outline, lineWidth: 1)
            }
            .contentShape(Rectangle())
            .gesture(
                SpatialTapGesture()
                    .onEnded { value in
                        if let pixel = pixelCoordinate(from: value.location, in: artRect) {
                            coordinator.applyColorTap(x: pixel.x, y: pixel.y, artworkID: artwork.id)
                        } else {
                            let tappedRegion = artwork.regions.reversed().first(where: { $0.shape.path(in: artRect).contains(value.location) })
                            coordinator.applyColorTap(on: tappedRegion?.id, artworkID: artwork.id)
                        }
                    }
            )
            .simultaneousGesture(
                DragGesture()
                    .onChanged { value in
                        dragOffset = clampedOffset(
                            CGSize(
                                width: progress.canvasOffsetX + value.translation.width,
                                height: progress.canvasOffsetY + value.translation.height
                            ),
                            scale: totalScale,
                            baseRect: baseRect,
                            bounds: canvasRect
                        )
                        dragOffset.width -= progress.canvasOffsetX
                        dragOffset.height -= progress.canvasOffsetY
                    }
                    .onEnded { value in
                        let proposedOffset = CGSize(
                            width: progress.canvasOffsetX + value.translation.width,
                            height: progress.canvasOffsetY + value.translation.height
                        )
                        let committedOffset = clampedOffset(proposedOffset, scale: progress.zoomScale, baseRect: baseRect, bounds: canvasRect)
                        coordinator.updateCanvasState(for: artwork.id, zoomScale: progress.zoomScale, offset: committedOffset)
                        dragOffset = .zero
                    }
            )
            .simultaneousGesture(
                MagnificationGesture()
                    .onChanged { value in
                        gestureScale = value
                    }
                    .onEnded { value in
                        let nextScale = min(max(1, progress.zoomScale * value), 3)
                        let nextOffset = clampedOffset(
                            CGSize(width: progress.canvasOffsetX, height: progress.canvasOffsetY),
                            scale: nextScale,
                            baseRect: baseRect,
                            bounds: canvasRect
                        )
                        coordinator.updateCanvasState(
                            for: artwork.id,
                            zoomScale: nextScale,
                            offset: nextOffset
                        )
                        gestureScale = 1
                    }
            )
        }
    }

    private func canvasRect(in size: CGSize) -> CGRect {
        CGRect(origin: .zero, size: CGSize(width: max(1, size.width), height: max(1, size.height)))
    }

    private func imageRect(in bounds: CGRect) -> CGRect {
        let imageWidth = CGFloat(progress.imageWidth ?? artwork.imageWidth ?? 1)
        let imageHeight = CGFloat(progress.imageHeight ?? artwork.imageHeight ?? 1)
        guard imageWidth > 0, imageHeight > 0 else {
            return bounds
        }

        let horizontalPadding: CGFloat = 10
        let verticalPadding: CGFloat = 10
        let available = bounds.insetBy(dx: horizontalPadding, dy: verticalPadding)
        let imageAspect = imageWidth / imageHeight
        let boundsAspect = available.width / available.height

        let fittedSize: CGSize
        if imageAspect > boundsAspect {
            fittedSize = CGSize(width: available.width, height: available.width / imageAspect)
        } else {
            fittedSize = CGSize(width: available.height * imageAspect, height: available.height)
        }

        return CGRect(
            x: bounds.midX - fittedSize.width / 2,
            y: bounds.midY - fittedSize.height / 2,
            width: fittedSize.width,
            height: fittedSize.height
        )
    }

    private func scaledRect(from rect: CGRect, scale: CGFloat, offset: CGSize) -> CGRect {
        let scaledWidth = rect.width * scale
        let scaledHeight = rect.height * scale
        return CGRect(
            x: rect.midX - scaledWidth / 2 + offset.width,
            y: rect.midY - scaledHeight / 2 + offset.height,
            width: scaledWidth,
            height: scaledHeight
        )
    }

    private func clampedOffset(_ offset: CGSize, scale: CGFloat, baseRect: CGRect, bounds: CGRect) -> CGSize {
        let scaledWidth = baseRect.width * scale
        let scaledHeight = baseRect.height * scale
        let maxX = max(0, (scaledWidth - bounds.width) / 2)
        let maxY = max(0, (scaledHeight - bounds.height) / 2)
        return CGSize(
            width: min(max(offset.width, -maxX), maxX),
            height: min(max(offset.height, -maxY), maxY)
        )
    }

    private func pixelCoordinate(from location: CGPoint, in artRect: CGRect) -> (x: Int, y: Int)? {
        imagePixelCoordinate(
            from: location,
            in: artRect,
            imageWidth: progress.imageWidth ?? artwork.imageWidth,
            imageHeight: progress.imageHeight ?? artwork.imageHeight
        )
    }
}
