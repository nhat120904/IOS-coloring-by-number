import SwiftUI
import WebKit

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

struct SVGArtworkStateDelta: Equatable {
    let addedRegionIDs: Set<String>
    let removedRegionIDs: Set<String>

    var isEmpty: Bool {
        addedRegionIDs.isEmpty && removedRegionIDs.isEmpty
    }

    var shouldUseFullSync: Bool {
        addedRegionIDs.count > 1 || removedRegionIDs.count > 1
    }
}

struct SVGArtworkViewport: Equatable {
    let normalizedX: Double
    let normalizedY: Double
    let normalizedWidth: Double
    let normalizedHeight: Double
}

struct SVGArtworkCanvasView: UIViewRepresentable {
    let imageURL: URL
    let sourceImageURL: URL?
    let artworkID: String
    let palette: [PaletteColor]
    let filledRegionIDs: Set<String>
    let fillMode: ColoringFillMode
    let viewport: SVGArtworkViewport
    let currentColorNumber: Int?
    let focusedRegionID: String?
    let focusNonce: Int
    let onFacetTap: (String?, Int?) -> Void
    let onRegionMap: ([String: Int]) -> Void
    let onViewportSync: (SVGArtworkViewport) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let userContentController = WKUserContentController()
        userContentController.add(context.coordinator, name: "facetTap")
        userContentController.add(context.coordinator, name: "facetMetadata")
        userContentController.add(context.coordinator, name: "viewportSync")

        let configuration = WKWebViewConfiguration()
        configuration.userContentController = userContentController

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.parent = self
        if context.coordinator.loadedURL != imageURL {
            context.coordinator.loadedURL = imageURL
            context.coordinator.lastAppliedFilledRegionIDs = nil
            context.coordinator.lastAppliedStyleSignature = nil
            context.coordinator.lastAppliedViewport = nil
            context.coordinator.lastAppliedFocusNonce = nil
            context.coordinator.pendingViewport = nil
            context.coordinator.isApplyingViewport = false
            webView.load(URLRequest(url: imageURL))
            return
        }
        context.coordinator.applyViewport(to: webView)
        context.coordinator.applyState(to: webView)
        context.coordinator.applyFocus(to: webView)
    }

    static func applyStateScript(
        filledRegionIDs: Set<String>,
        palette: [PaletteColor],
        fillMode: ColoringFillMode,
        sourceImageURL: URL?,
        currentColorNumber: Int?
    ) -> String {
        let filledIDs = Coordinator.jsonString(Array(filledRegionIDs))
        let paletteMap = Coordinator.jsonString(Dictionary(uniqueKeysWithValues: palette.map { (String($0.id), $0.hex) }))
        let mode = Coordinator.jsonString(fillMode.rawValue)
        let sourceImageURL = Coordinator.jsonString(sourceImageURL?.absoluteString)
        let currentIndex = Coordinator.jsonString(currentColorNumber)
        return "if (window.huelyApplyState) { window.huelyApplyState(\(filledIDs), \(paletteMap), \(mode), \(sourceImageURL), \(currentIndex)); }"
    }

    static func applyDeltaStateScript(
        addedRegionIDs: Set<String>,
        removedRegionIDs: Set<String>,
        palette: [PaletteColor],
        fillMode: ColoringFillMode,
        sourceImageURL: URL?,
        currentColorNumber: Int?
    ) -> String {
        let addedIDs = Coordinator.jsonString(Array(addedRegionIDs))
        let removedIDs = Coordinator.jsonString(Array(removedRegionIDs))
        let paletteMap = Coordinator.jsonString(Dictionary(uniqueKeysWithValues: palette.map { (String($0.id), $0.hex) }))
        let mode = Coordinator.jsonString(fillMode.rawValue)
        let sourceImageURL = Coordinator.jsonString(sourceImageURL?.absoluteString)
        let currentIndex = Coordinator.jsonString(currentColorNumber)
        return "if (window.huelyApplyDeltaState) { window.huelyApplyDeltaState(\(addedIDs), \(removedIDs), \(paletteMap), \(mode), \(sourceImageURL), \(currentIndex)); }"
    }

    static func deltaRegionIDs(previous: Set<String>, current: Set<String>) -> SVGArtworkStateDelta {
        SVGArtworkStateDelta(
            addedRegionIDs: current.subtracting(previous),
            removedRegionIDs: previous.subtracting(current)
        )
    }

    static func applyViewportScript(_ viewport: SVGArtworkViewport) -> String {
        "if (window.huelyApplyViewport) { window.huelyApplyViewport(\(viewport.normalizedX), \(viewport.normalizedY), \(viewport.normalizedWidth), \(viewport.normalizedHeight)); }"
    }

    static func applyFocusScript(regionID: String?) -> String {
        let regionID = Coordinator.jsonString(regionID)
        return "if (window.huelyFocusFacet) { window.huelyFocusFacet(\(regionID)); }"
    }

    static func viewport(in canvasRect: CGRect, for artRect: CGRect) -> SVGArtworkViewport {
        guard artRect.width > 0, artRect.height > 0 else {
            return SVGArtworkViewport(normalizedX: 0, normalizedY: 0, normalizedWidth: 1, normalizedHeight: 1)
        }

        return SVGArtworkViewport(
            normalizedX: Double((canvasRect.minX - artRect.minX) / artRect.width),
            normalizedY: Double((canvasRect.minY - artRect.minY) / artRect.height),
            normalizedWidth: Double(canvasRect.width / artRect.width),
            normalizedHeight: Double(canvasRect.height / artRect.height)
        )
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "facetTap")
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "facetMetadata")
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "viewportSync")
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var parent: SVGArtworkCanvasView
        var loadedURL: URL?
        var lastAppliedFilledRegionIDs: Set<String>?
        var lastAppliedStyleSignature: String?
        var lastAppliedViewport: SVGArtworkViewport?
        var lastAppliedFocusNonce: Int?
        var pendingViewport: SVGArtworkViewport?
        var isApplyingViewport = false

        init(parent: SVGArtworkCanvasView) {
            self.parent = parent
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            configureSVG(in: webView)
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if message.name == "facetTap",
               let body = message.body as? [String: Any] {
                let facetID = body["facetId"].map { String(describing: $0) }
                let colorIndex = Self.intValue(body["colorIndex"])
                parent.onFacetTap(facetID, colorIndex)
            } else if message.name == "facetMetadata",
                      let body = message.body as? [String: Any] {
                let regions = body.reduce(into: [String: Int]()) { result, pair in
                    if let value = Self.intValue(pair.value) {
                        result[pair.key] = value
                    }
                }
                parent.onRegionMap(regions)
            } else if message.name == "viewportSync",
                      let body = message.body as? [String: Any],
                      let x = Self.doubleValue(body["x"]),
                      let y = Self.doubleValue(body["y"]),
                      let width = Self.doubleValue(body["width"]),
                      let height = Self.doubleValue(body["height"]) {
                parent.onViewportSync(
                    SVGArtworkViewport(
                        normalizedX: x,
                        normalizedY: y,
                        normalizedWidth: width,
                        normalizedHeight: height
                    )
                )
            }
        }

        func configureSVG(in webView: WKWebView) {
            let styleSignature = Self.styleSignature(
                palette: parent.palette,
                fillMode: parent.fillMode,
                sourceImageURL: parent.sourceImageURL,
                currentColorNumber: parent.currentColorNumber
            )
            let applyStateScript = SVGArtworkCanvasView.applyStateScript(
                filledRegionIDs: parent.filledRegionIDs,
                palette: parent.palette,
                fillMode: parent.fillMode,
                sourceImageURL: parent.sourceImageURL,
                currentColorNumber: parent.currentColorNumber
            )
            let applyViewportScript = SVGArtworkCanvasView.applyViewportScript(parent.viewport)
            let applyFocusScript = SVGArtworkCanvasView.applyFocusScript(regionID: parent.focusedRegionID)
            let script = """
            (function() {
              const SVG_NS = "http://www.w3.org/2000/svg";
              const XLINK_NS = "http://www.w3.org/1999/xlink";
              const PAINT_UNCOLORED_FILL = "#ffffff";
              // Some backend SVGs emit facet strokes that match the fill color (e.g.
              // a pink region with a pink outline), which would surface as coloured
              // double-borders on top of the separate black lineart paths. Hide them
              // entirely — the non-facet lineart paths already supply the visible outlines.
              const PAINT_FACET_STROKE = "transparent";
              const NO_EFFECT_STYLE_ID = "huely-no-effects";
              const SOURCE_CLIP_PREFIX = "huely-source-clip-";
              function colorIndexFor(path) {
                const raw = path.getAttribute("data-color-index") ||
                  path.getAttribute("data-colorIndex") ||
                  path.getAttribute("data-colorindex") ||
                  path.getAttribute("data-number") ||
                  path.getAttribute("data-palette-index");
                const parsed = parseInt(raw || "", 10);
                return Number.isNaN(parsed) ? null : parsed;
              }
              function svgDocumentBounds(svg) {
                const viewBox = svg.viewBox && svg.viewBox.baseVal ? svg.viewBox.baseVal : null;
                if (viewBox && viewBox.width > 0 && viewBox.height > 0) {
                  return { x: viewBox.x, y: viewBox.y, width: viewBox.width, height: viewBox.height };
                }
                const width = parseFloat(svg.getAttribute("width") || "0");
                const height = parseFloat(svg.getAttribute("height") || "0");
                return { x: 0, y: 0, width: Math.max(1, width), height: Math.max(1, height) };
              }
              function disableVisualEffects(svg) {
                let style = svg.querySelector(`#${NO_EFFECT_STYLE_ID}`);
                if (!style) {
                  style = document.createElementNS(SVG_NS, "style");
                  style.setAttribute("id", NO_EFFECT_STYLE_ID);
                  svg.insertBefore(style, svg.firstChild);
                }
                style.textContent = "* { transition: none !important; animation: none !important; } " +
                  "svg, svg * { shape-rendering: geometricPrecision; image-rendering: -webkit-optimize-contrast; -webkit-tap-highlight-color: transparent; }";
              }
              function fitSvgToFacets(svg, facets) {
                if (!facets.length) { return null; }
                let minX = Infinity;
                let minY = Infinity;
                let maxX = -Infinity;
                let maxY = -Infinity;
                facets.forEach((path) => {
                  try {
                    const box = path.getBBox();
                    if (!box || box.width <= 0 || box.height <= 0) { return; }
                    minX = Math.min(minX, box.x);
                    minY = Math.min(minY, box.y);
                    maxX = Math.max(maxX, box.x + box.width);
                    maxY = Math.max(maxY, box.y + box.height);
                  } catch (_) {}
                });
                if (!Number.isFinite(minX) || !Number.isFinite(minY) || !Number.isFinite(maxX) || !Number.isFinite(maxY)) {
                  return null;
                }
                const width = Math.max(1, maxX - minX);
                const height = Math.max(1, maxY - minY);
                const padding = Math.max(width, height) * 0.015;
                const viewBox = {
                  x: minX - padding,
                  y: minY - padding,
                  width: width + padding * 2,
                  height: height + padding * 2
                };
                svg.setAttribute("viewBox", `${viewBox.x} ${viewBox.y} ${viewBox.width} ${viewBox.height}`);
                svg.setAttribute("preserveAspectRatio", "xMidYMid meet");
                svg.setAttribute("width", "100%");
                svg.setAttribute("height", "100%");
                svg.style.position = "absolute";
                svg.style.left = "0";
                svg.style.top = "0";
                svg.style.width = "100%";
                svg.style.height = "100%";
                svg.style.display = "block";
                svg.style.transform = "none";
                svg.style.transformOrigin = "0 0";
                svg.style.backfaceVisibility = "hidden";
                window.huelyBaseViewBox = viewBox;
                document.documentElement.style.width = "100%";
                document.documentElement.style.height = "100%";
                document.documentElement.style.background = "#ffffff";
                if (document.body) {
                  document.body.style.margin = "0";
                  document.body.style.width = "100%";
                  document.body.style.height = "100%";
                  document.body.style.overflow = "hidden";
                  document.body.style.background = "#ffffff";
                  document.body.style.position = "relative";
                }
                window.huelyContentBounds = viewBox;
                return viewBox;
              }
              function applyViewport(svg, normalizedX, normalizedY, normalizedWidth, normalizedHeight) {
                const base = window.huelyBaseViewBox;
                if (!base) { return; }
                const viewport = {
                  x: Number(normalizedX),
                  y: Number(normalizedY),
                  width: Number(normalizedWidth),
                  height: Number(normalizedHeight)
                };
                if (!Number.isFinite(viewport.x) ||
                    !Number.isFinite(viewport.y) ||
                    !Number.isFinite(viewport.width) ||
                    !Number.isFinite(viewport.height)) {
                  return;
                }
                // Map the normalized viewport (in art-content space) to an SVG viewBox so the
                // browser re-rasterizes vector content at the new zoom level — keeping strokes
                // and labels crisp instead of scaling a cached bitmap via CSS transforms.
                const w = Math.max(0.0001, viewport.width) * base.width;
                const h = Math.max(0.0001, viewport.height) * base.height;
                const x = base.x + viewport.x * base.width;
                const y = base.y + viewport.y * base.height;
                svg.setAttribute("viewBox", `${x} ${y} ${w} ${h}`);
              }
              function focusFacet(svg, facetId) {
                if (!facetId) { return; }
                const facet = window.huelyFacetsById && window.huelyFacetsById[String(facetId)];
                const base = window.huelyBaseViewBox;
                if (!facet || !base) { return; }
                let box = null;
                try {
                  box = facet.path.getBBox();
                } catch (_) {
                  return;
                }
                if (!box || box.width <= 0 || box.height <= 0) { return; }
                const centerX = box.x + box.width / 2;
                const centerY = box.y + box.height / 2;
                const aspect = base.width / Math.max(base.height, 0.0001);
                // Tight zoom: pick the smaller of "3x bbox" or "1/4 of base", so very small
                // facets still get a generous frame and very large facets stay readable.
                const tightDim = Math.min(base.width / 4, base.height / 4);
                let targetWidth = Math.max(box.width * 3, Math.min(box.width * 6, tightDim));
                let targetHeight = Math.max(box.height * 3, Math.min(box.height * 6, tightDim));
                if (targetWidth / Math.max(targetHeight, 0.0001) > aspect) {
                  targetHeight = targetWidth / aspect;
                } else {
                  targetWidth = targetHeight * aspect;
                }
                targetWidth = Math.min(base.width, targetWidth);
                targetHeight = Math.min(base.height, targetHeight);
                const maxX = base.x + base.width - targetWidth;
                const maxY = base.y + base.height - targetHeight;
                const x = Math.min(Math.max(centerX - targetWidth / 2, base.x), maxX);
                const y = Math.min(Math.max(centerY - targetHeight / 2, base.y), maxY);
                // Drop any viewport update still queued for the next animation frame —
                // otherwise its callback runs after this synchronous set and clobbers
                // the hint zoom, leaving the hint with no visible effect.
                if (window.huelyViewportFrame) {
                  cancelAnimationFrame(window.huelyViewportFrame);
                  window.huelyViewportFrame = null;
                }
                window.huelyPendingViewport = null;
                svg.setAttribute("viewBox", `${x} ${y} ${targetWidth} ${targetHeight}`);
                // Report the resulting viewport (in normalized base-space) so native can
                // persist zoom/offset and subsequent pan/pinch gestures continue from here.
                if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.viewportSync) {
                  window.webkit.messageHandlers.viewportSync.postMessage({
                    x: (x - base.x) / base.width,
                    y: (y - base.y) / base.height,
                    width: targetWidth / base.width,
                    height: targetHeight / base.height
                  });
                }
              }
              function ensurePaintDefs(svg) {
                let defs = svg.querySelector("defs[data-huely-paint-defs]");
                if (!defs) {
                  defs = document.createElementNS(SVG_NS, "defs");
                  defs.setAttribute("data-huely-paint-defs", "true");
                  svg.insertBefore(defs, svg.firstChild);
                }
                return defs;
              }
              function ensureSourceImageReady(sourceImageUrl) {
                if (!sourceImageUrl) { return false; }
                if (window.huelySourceImageReady && window.huelySourceImageUrl === sourceImageUrl) {
                  return true;
                }
                if (window.huelySourceImageLoadingUrl !== sourceImageUrl) {
                  window.huelySourceImageLoadingUrl = sourceImageUrl;
                  window.huelySourceImageReady = false;
                  const preload = new Image();
                  preload.onload = function() {
                    window.huelySourceImageReady = true;
                    repaintAllFacets();
                  };
                  preload.onerror = function() {
                    window.huelySourceImageReady = false;
                  };
                  preload.src = sourceImageUrl;
                }
                return false;
              }
              function setSourceImageHref(image, sourceImageUrl) {
                image.setAttribute("href", sourceImageUrl);
                image.setAttributeNS(XLINK_NS, "xlink:href", sourceImageUrl);
              }
              function removeFacetSourceImage(facet) {
                if (facet.sourceImageElement) {
                  facet.sourceImageElement.remove();
                  facet.sourceImageElement = null;
                }
              }
              function ensureFacetSourceImage(svg, facet, sourceImageUrl) {
                if (!sourceImageUrl || !ensureSourceImageReady(sourceImageUrl)) {
                  removeFacetSourceImage(facet);
                  return false;
                }
                const defs = ensurePaintDefs(svg);
                if (!facet.sourceClipElement) {
                  const clipPath = document.createElementNS(SVG_NS, "clipPath");
                  clipPath.setAttribute("id", facet.sourceClipId);
                  clipPath.setAttribute("clipPathUnits", "userSpaceOnUse");
                  const clipShape = facet.path.cloneNode(false);
                  clipShape.removeAttribute("id");
                  clipShape.removeAttribute("class");
                  clipShape.removeAttribute("style");
                  clipShape.setAttribute("pointer-events", "none");
                  clipPath.appendChild(clipShape);
                  defs.appendChild(clipPath);
                  facet.sourceClipElement = clipPath;
                }
                if (!facet.sourceImageElement) {
                  const bounds = window.huelySourceImageBounds || svgDocumentBounds(svg);
                  const sourceImage = document.createElementNS(SVG_NS, "image");
                  sourceImage.setAttribute("x", bounds.x);
                  sourceImage.setAttribute("y", bounds.y);
                  sourceImage.setAttribute("width", bounds.width);
                  sourceImage.setAttribute("height", bounds.height);
                  sourceImage.setAttribute("preserveAspectRatio", "none");
                  sourceImage.setAttribute("clip-path", `url(#${facet.sourceClipId})`);
                  sourceImage.setAttribute("pointer-events", "none");
                  setSourceImageHref(sourceImage, sourceImageUrl);
                  facet.path.parentNode.insertBefore(sourceImage, facet.path);
                  facet.sourceImageElement = sourceImage;
                } else if (facet.sourceImageUrl !== sourceImageUrl) {
                  setSourceImageHref(facet.sourceImageElement, sourceImageUrl);
                }
                facet.sourceImageUrl = sourceImageUrl;
                return true;
              }
              function rememberVisualState(element) {
                if (element.hasAttribute("data-huely-state-ready")) { return; }
                element.setAttribute("data-huely-state-ready", "true");
                element.setAttribute("data-huely-original-display", element.style.display || "");
                element.setAttribute("data-huely-original-stroke", element.style.stroke || element.getAttribute("stroke") || "");
              }
              function setFacetGuideVisibility(facet, isVisible) {
                if (facet.guidesVisible === isVisible) { return; }
                rememberVisualState(facet.path);
                const desiredStroke = isVisible ? facet.path.getAttribute("data-huely-original-stroke") : "transparent";
                if (facet.path.style.stroke !== desiredStroke) {
                  facet.path.style.stroke = desiredStroke;
                }
                facet.guides.forEach((element) => {
                  rememberVisualState(element);
                  const desiredDisplay = isVisible ? element.getAttribute("data-huely-original-display") : "none";
                  if (element.style.display !== desiredDisplay) {
                    element.style.display = desiredDisplay;
                  }
                });
                facet.guidesVisible = isVisible;
              }
              const HIGHLIGHT_FILL = "#E5E7EB";
              function rememberStrokeWidthState(element) {
                if (!element.hasAttribute("data-huely-original-stroke-width")) {
                  element.setAttribute("data-huely-original-stroke-width", element.style.strokeWidth || "");
                }
              }
              function applyHighlightStyle(facet, isHighlighted) {
                if (facet.highlighted === isHighlighted) { return; }
                rememberVisualState(facet.path);
                rememberStrokeWidthState(facet.path);
                const originalStroke = facet.path.getAttribute("data-huely-original-stroke") || "";
                const originalStrokeWidth = facet.path.getAttribute("data-huely-original-stroke-width") || "";
                if (isHighlighted) {
                  facet.path.style.stroke = originalStroke;
                  facet.path.style.strokeWidth = originalStrokeWidth;
                } else {
                  facet.path.style.stroke = facet.painted ? "transparent" : originalStroke;
                  facet.path.style.strokeWidth = originalStrokeWidth;
                }
                facet.highlighted = isHighlighted;
              }
              function paintFacet(svg, facet, isFilled, useSourceImage, palette, sourceImageUrl) {
                const selected = window.huelySelectedColorIndex;
                const isHighlighted = !isFilled &&
                  selected !== null && selected !== undefined &&
                  Number(selected) === Number(facet.colorIndex);
                const shouldUseSourceImage = isFilled && useSourceImage;
                const didUseSourceImage = shouldUseSourceImage && ensureFacetSourceImage(svg, facet, sourceImageUrl);
                const targetFill = isFilled
                  ? (useSourceImage ? (didUseSourceImage ? "none" : PAINT_UNCOLORED_FILL) : (palette[String(facet.colorIndex)] || PAINT_UNCOLORED_FILL))
                  : (isHighlighted ? HIGHLIGHT_FILL : PAINT_UNCOLORED_FILL);
                const stateChanged = facet.painted !== isFilled;
                const highlightChanged = facet.highlighted !== isHighlighted;
                const sourceModeChanged = facet.usesSourceImage !== didUseSourceImage;
                if (!stateChanged && !highlightChanged && !sourceModeChanged && facet.lastFill === targetFill) { return; }
                if (facet.lastFill !== targetFill) {
                  facet.path.style.fill = targetFill;
                  facet.lastFill = targetFill;
                }
                facet.usesSourceImage = didUseSourceImage;
                if (!didUseSourceImage) {
                  removeFacetSourceImage(facet);
                }
                if (stateChanged) {
                  facet.path.setAttribute("data-painted", isFilled ? "true" : "false");
                  facet.painted = isFilled;
                  setFacetGuideVisibility(facet, !isFilled);
                }
                if (isFilled) {
                  applyHighlightStyle(facet, false);
                } else {
                  applyHighlightStyle(facet, isHighlighted);
                }
              }
              function install() {
                const svg = document.querySelector("svg");
                if (!svg) { return false; }
                if (window.huelyColoringReady) { return true; }
                window.huelyColoringReady = true;

                const documentBounds = svgDocumentBounds(svg);
                window.huelySourceImageBounds = documentBounds;
                const facetPaths = Array.from(svg.querySelectorAll("path[data-facetId]"));
                disableVisualEffects(svg);
                const fittedViewBox = fitSvgToFacets(svg, facetPaths);
                const backgroundBounds = fittedViewBox || documentBounds;
                if (!window.huelyBaseViewBox) {
                  window.huelyBaseViewBox = backgroundBounds;
                }
                if (!window.huelyContentBounds) {
                  window.huelyContentBounds = backgroundBounds;
                }
                const background = document.createElementNS(SVG_NS, "rect");
                background.classList.add("paint-background");
                background.setAttribute("x", backgroundBounds.x);
                background.setAttribute("y", backgroundBounds.y);
                background.setAttribute("width", backgroundBounds.width);
                background.setAttribute("height", backgroundBounds.height);
                background.setAttribute("fill", PAINT_UNCOLORED_FILL);
                background.setAttribute("pointer-events", "none");
                const firstNonDefsChild = Array.from(svg.childNodes).find((node) => node.nodeName.toLowerCase() !== "defs") || null;
                svg.insertBefore(background, firstNonDefsChild);

                const regions = {};
                const labels = Array.from(svg.querySelectorAll(".label"));
                const borderPathsByD = new Map();
                function normalizedPathData(pathData) {
                  return (pathData || "").replace(/\\s+/g, " ").trim();
                }
                Array.from(svg.querySelectorAll("path:not([data-facetId])")).forEach((borderPath) => {
                  const pathData = normalizedPathData(borderPath.getAttribute("d"));
                  if (!pathData) { return; }
                  if (!borderPathsByD.has(pathData)) { borderPathsByD.set(pathData, []); }
                  borderPathsByD.get(pathData).push(borderPath);
                });
                window.huelyFacetsById = {};
                facetPaths.forEach((path, index) => {
                  const facetId = path.getAttribute("data-facetId");
                  const colorIndex = colorIndexFor(path);
                  const guides = [];
                  if (facetId != null) {
                    const label = labels[index];
                    if (label && !label.hasAttribute("data-label-facetId")) {
                      label.setAttribute("data-label-facetId", String(facetId));
                    }
                    if (label) { guides.push(label); }
                    const pathData = normalizedPathData(path.getAttribute("d"));
                    if (pathData) {
                      (borderPathsByD.get(pathData) || []).forEach((borderPath) => {
                        if (!borderPath.hasAttribute("data-border-facetId") && normalizedPathData(borderPath.getAttribute("d")) === pathData) {
                          borderPath.setAttribute("data-border-facetId", String(facetId));
                        }
                        guides.push(borderPath);
                      });
                    }
                  }
                  path.classList.add("paint-facet");
                  path.style.fill = PAINT_UNCOLORED_FILL;
                  path.style.stroke = PAINT_FACET_STROKE;
                  // Cache the normalized stroke so rememberVisualState() captures the
                  // overridden value rather than the SVG's original (often coloured) one.
                  path.setAttribute("data-huely-original-stroke", PAINT_FACET_STROKE);
                  path.style.pointerEvents = "all";
                  path.style.cursor = "pointer";
                  path.setAttribute("data-painted", "false");
                  if (facetId != null && colorIndex != null) { regions[String(facetId)] = colorIndex; }
                  if (facetId != null) {
                    window.huelyFacetsById[String(facetId)] = {
                      path: path,
                      colorIndex: colorIndex,
                      guides: guides,
                      painted: false,
                      sourceClipId: `${SOURCE_CLIP_PREFIX}${index}`,
                      sourceClipElement: null,
                      sourceImageElement: null,
                      sourceImageUrl: null,
                      usesSourceImage: false
                    };
                  }
                  let touchStart = null;
                  path.addEventListener("touchstart", function(event) {
                    if (event.touches && event.touches[0]) {
                      touchStart = { x: event.touches[0].clientX, y: event.touches[0].clientY };
                    }
                  }, { passive: true });
                  const optimisticPaint = function() {
                    const facet = window.huelyFacetsById && window.huelyFacetsById[String(facetId)];
                    const selected = window.huelySelectedColorIndex;
                    if (facet && !facet.painted &&
                        selected !== null && selected !== undefined &&
                        Number(selected) === Number(colorIndex)) {
                      const useSourceImage = window.huelyFillMode === "sourceImage" &&
                        ensureSourceImageReady(window.huelySourceImageUrl);
                      paintFacet(svg, facet, true, useSourceImage, window.huelyPalette || {}, window.huelySourceImageUrl);
                    }
                  };
                  path.addEventListener("touchend", function(event) {
                    let isDrag = false;
                    const t = event.changedTouches && event.changedTouches[0];
                    if (touchStart && t) {
                      const dx = t.clientX - touchStart.x;
                      const dy = t.clientY - touchStart.y;
                      touchStart = null;
                      if ((dx * dx + dy * dy) > 100) { isDrag = true; }
                    }
                    event.preventDefault();
                    event.stopPropagation();
                    if (isDrag) { return; }
                    optimisticPaint();
                    window.webkit.messageHandlers.facetTap.postMessage({ facetId: facetId, colorIndex: colorIndex });
                  }, { passive: false });
                  path.addEventListener("touchcancel", function() { touchStart = null; }, { passive: true });
                  path.addEventListener("click", function(event) {
                    event.preventDefault();
                    event.stopPropagation();
                    optimisticPaint();
                    window.webkit.messageHandlers.facetTap.postMessage({ facetId: facetId, colorIndex: colorIndex });
                  });
                });

                function rememberStyleContext(palette, fillMode, sourceImageUrl, currentColorIndex) {
                  window.huelyPalette = palette || {};
                  window.huelyFillMode = fillMode || "palette";
                  window.huelySourceImageUrl = sourceImageUrl || null;
                  window.huelySelectedColorIndex = (currentColorIndex === null || currentColorIndex === undefined) ? null : Number(currentColorIndex);
                  if (sourceImageUrl) { ensureSourceImageReady(sourceImageUrl); }
                }

                function repaintAllFacets() {
                  Object.entries(window.huelyFacetsById || {}).forEach(([facetId, facet]) => {
                    paintFacet(
                      svg,
                      facet,
                      facet.painted,
                      window.huelyFillMode === "sourceImage",
                      window.huelyPalette || {},
                      window.huelySourceImageUrl
                    );
                  });
                }

                window.huelyApplyState = function(filledIds, palette, fillMode, sourceImageUrl, currentColorIndex) {
                  rememberStyleContext(palette, fillMode, sourceImageUrl, currentColorIndex);
                  const filled = new Set((filledIds || []).map(String));
                  const useSourceImage = fillMode === "sourceImage";
                  Object.entries(window.huelyFacetsById || {}).forEach(([facetId, facet]) => {
                    paintFacet(svg, facet, filled.has(facetId), useSourceImage, palette || {}, sourceImageUrl);
                  });
                };

                window.huelyApplyDeltaState = function(addedIds, removedIds, palette, fillMode, sourceImageUrl, currentColorIndex) {
                  rememberStyleContext(palette, fillMode, sourceImageUrl, currentColorIndex);
                  const useSourceImage = fillMode === "sourceImage";
                  (addedIds || []).map(String).forEach((facetId) => {
                    const facet = window.huelyFacetsById && window.huelyFacetsById[facetId];
                    if (facet) { paintFacet(svg, facet, true, useSourceImage, palette || {}, sourceImageUrl); }
                  });
                  (removedIds || []).map(String).forEach((facetId) => {
                    const facet = window.huelyFacetsById && window.huelyFacetsById[facetId];
                    if (facet) { paintFacet(svg, facet, false, useSourceImage, palette || {}, sourceImageUrl); }
                  });
                };

                window.huelyApplyViewport = function(normalizedX, normalizedY, normalizedWidth, normalizedHeight) {
                  window.huelyPendingViewport = { normalizedX, normalizedY, normalizedWidth, normalizedHeight };
                  if (window.huelyViewportFrame) { return; }
                  window.huelyViewportFrame = requestAnimationFrame(function() {
                    const viewport = window.huelyPendingViewport;
                    window.huelyViewportFrame = null;
                    if (!viewport) { return; }
                    applyViewport(svg, viewport.normalizedX, viewport.normalizedY, viewport.normalizedWidth, viewport.normalizedHeight);
                  });
                };

                window.huelyFocusFacet = function(facetId) {
                  focusFacet(svg, facetId);
                };

                window.webkit.messageHandlers.facetMetadata.postMessage(regions);
                return true;
              }
              if (install() && window.huelyApplyState) {
                \(applyStateScript)
                \(applyViewportScript)
                \(applyFocusScript)
              }
            })();
            """
            webView.evaluateJavaScript(script) { [weak self] _, error in
                guard error == nil, let self else {
                    return
                }
                self.lastAppliedFilledRegionIDs = self.parent.filledRegionIDs
                self.lastAppliedStyleSignature = styleSignature
                self.lastAppliedViewport = self.parent.viewport
                self.lastAppliedFocusNonce = self.parent.focusNonce
                self.pendingViewport = nil
                self.isApplyingViewport = false
            }
        }

        func applyViewport(to webView: WKWebView) {
            let viewport = parent.viewport
            guard viewport != lastAppliedViewport, viewport != pendingViewport else {
                return
            }
            pendingViewport = viewport
            drainViewportQueue(webView)
        }

        private func drainViewportQueue(_ webView: WKWebView) {
            guard !isApplyingViewport, let viewport = pendingViewport else {
                return
            }
            pendingViewport = nil
            isApplyingViewport = true
            let script = SVGArtworkCanvasView.applyViewportScript(viewport)
            webView.evaluateJavaScript(script) { [weak self] _, error in
                guard let self else {
                    return
                }
                self.isApplyingViewport = false
                if error == nil {
                    self.lastAppliedViewport = viewport
                }
                if self.pendingViewport != nil {
                    self.drainViewportQueue(webView)
                }
            }
        }

        func applyState(to webView: WKWebView) {
            let snapshotFilled = parent.filledRegionIDs
            let styleSignature = Self.styleSignature(
                palette: parent.palette,
                fillMode: parent.fillMode,
                sourceImageURL: parent.sourceImageURL,
                currentColorNumber: parent.currentColorNumber
            )
            guard styleSignature != lastAppliedStyleSignature || snapshotFilled != lastAppliedFilledRegionIDs else {
                return
            }

            let script: String
            if styleSignature == lastAppliedStyleSignature,
               let lastAppliedFilledRegionIDs {
                let delta = SVGArtworkCanvasView.deltaRegionIDs(previous: lastAppliedFilledRegionIDs, current: snapshotFilled)
                script = delta.shouldUseFullSync
                    ? SVGArtworkCanvasView.applyStateScript(
                        filledRegionIDs: snapshotFilled,
                        palette: parent.palette,
                        fillMode: parent.fillMode,
                        sourceImageURL: parent.sourceImageURL,
                        currentColorNumber: parent.currentColorNumber
                    )
                    : SVGArtworkCanvasView.applyDeltaStateScript(
                        addedRegionIDs: delta.addedRegionIDs,
                        removedRegionIDs: delta.removedRegionIDs,
                        palette: parent.palette,
                        fillMode: parent.fillMode,
                        sourceImageURL: parent.sourceImageURL,
                        currentColorNumber: parent.currentColorNumber
                    )
            } else {
                script = SVGArtworkCanvasView.applyStateScript(
                    filledRegionIDs: snapshotFilled,
                    palette: parent.palette,
                    fillMode: parent.fillMode,
                    sourceImageURL: parent.sourceImageURL,
                    currentColorNumber: parent.currentColorNumber
                )
            }

            webView.evaluateJavaScript(script) { [weak self] _, error in
                guard error == nil, let self else {
                    return
                }
                self.lastAppliedFilledRegionIDs = snapshotFilled
                self.lastAppliedStyleSignature = styleSignature
            }
        }

        func applyFocus(to webView: WKWebView) {
            guard parent.focusNonce != lastAppliedFocusNonce else {
                return
            }
            lastAppliedFocusNonce = parent.focusNonce
            let script = SVGArtworkCanvasView.applyFocusScript(regionID: parent.focusedRegionID)
            webView.evaluateJavaScript(script)
        }

        private static func styleSignature(
            palette: [PaletteColor],
            fillMode: ColoringFillMode,
            sourceImageURL: URL?,
            currentColorNumber: Int?
        ) -> String {
            let paletteIDs = palette.map { "\($0.id):\($0.hex)" }.joined(separator: ",")
            return "\(paletteIDs)|\(fillMode.rawValue)|\(sourceImageURL?.absoluteString ?? "")|\(currentColorNumber.map(String.init) ?? "nil")"
        }

        private static func intValue(_ value: Any?) -> Int? {
            if let value = value as? Int { return value }
            if let value = value as? Double { return Int(value) }
            if let value = value as? String { return Int(value) }
            return nil
        }

        fileprivate static func doubleValue(_ value: Any?) -> Double? {
            if let value = value as? Double { return value }
            if let value = value as? Int { return Double(value) }
            if let value = value as? String { return Double(value) }
            return nil
        }

        static func jsonString<T: Encodable>(_ value: T) -> String {
            guard let data = try? JSONEncoder().encode(value),
                  let string = String(data: data, encoding: .utf8) else {
                return "null"
            }
            return string
        }
    }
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
        let total = progress.totalRegionCount(for: artwork)
        guard total > 0 else {
            return 0
        }
        return Int((Double(progress.filledRegionIDs.count) / Double(total)) * 100)
    }
}

struct InteractiveArtworkCanvas: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    let artwork: Artwork
    let progress: ArtworkProgress

    fileprivate struct DragSession {
        let startScale: CGFloat
        let startOffset: CGSize
        let baseRect: CGRect
        let canvasRect: CGRect
    }

    fileprivate struct PinchSession {
        let startScale: CGFloat
        let startOffset: CGSize
        let focalPoint: CGPoint
        let baseRect: CGRect
        let canvasRect: CGRect
    }

    @State private var pinchSession: PinchSession? = nil
    @State private var pinchMultiplier: CGFloat = 1
    @State private var dragSession: DragSession? = nil
    @State private var dragOffset: CGSize = .zero
    @State private var dragWasSuppressedByPinch = false

    var body: some View {
        GeometryReader { proxy in
            let canvasRect = canvasRect(in: proxy.size)
            let baseRect = imageRect(in: canvasRect)
            let transform = activeTransform(canvasRect: canvasRect, baseRect: baseRect)
            let totalScale = transform.scale
            let totalOffset = transform.offset
            let artRect = scaledRect(from: baseRect, scale: totalScale, offset: totalOffset)

            ZStack {
                RoundedRectangle(cornerRadius: 28)
                    .fill(Color.white)

                if let svgURL = artwork.imageURL {
                    SVGArtworkCanvasView(
                        imageURL: svgURL,
                        sourceImageURL: artwork.thumbnailURL,
                        artworkID: artwork.id,
                        palette: artwork.palette,
                        filledRegionIDs: progress.filledRegionIDs,
                        fillMode: progress.fillMode,
                        viewport: SVGArtworkCanvasView.viewport(in: canvasRect, for: artRect),
                        currentColorNumber: progress.currentColorNumber,
                        focusedRegionID: coordinator.highlightedRegionID,
                        focusNonce: coordinator.hintFocusNonce,
                        onFacetTap: { facetID, colorIndex in
                            coordinator.applySVGFacetTap(facetID: facetID, colorIndex: colorIndex, artworkID: artwork.id)
                        },
                        onRegionMap: { regionMap in
                            coordinator.updateSVGRegionMap(regionMap, artworkID: artwork.id)
                        },
                        onViewportSync: { viewport in
                            applySVGViewportSync(viewport, canvasRect: canvasRect, baseRect: baseRect)
                        }
                    )
                    .frame(width: canvasRect.width, height: canvasRect.height)
                    .position(x: canvasRect.midX, y: canvasRect.midY)
                } else if let renderURL = progress.renderURL ?? artwork.previewURL {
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

                if artwork.imageURL == nil {
                    ForEach(artwork.regions, id: \.id) { region in
                        let paletteColor = artwork.palette.first(where: { $0.id == region.number }).map { Color(hex: $0.hex) } ?? AppTheme.primary
                        let isFilled = progress.filledRegionIDs.contains(region.id)
                        let isHighlighted = !isFilled && progress.currentColorNumber == region.number
                        let fillColor: Color = isFilled ? paletteColor : (isHighlighted ? AppTheme.inactive : Color.white)
                        let strokeColor: Color = isFilled
                            ? Color.clear
                            : (coordinator.highlightedRegionID == region.id ? AppTheme.primary : AppTheme.neutral)
                        let strokeWidth: CGFloat = isFilled
                            ? 0
                            : (coordinator.highlightedRegionID == region.id ? 4 : 3)

                        region.shape.path(in: artRect)
                            .fill(fillColor)
                            .overlay(
                                region.shape.path(in: artRect)
                                    .stroke(strokeColor, lineWidth: strokeWidth)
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
                        guard artwork.imageURL == nil else { return }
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
                        guard pinchSession == nil, !dragWasSuppressedByPinch else {
                            dragSession = nil
                            dragOffset = .zero
                            dragWasSuppressedByPinch = true
                            return
                        }

                        let session = dragSession ?? DragSession(
                            startScale: progress.zoomScale,
                            startOffset: CGSize(
                                width: progress.canvasOffsetX,
                                height: progress.canvasOffsetY
                            ),
                            baseRect: baseRect,
                            canvasRect: canvasRect
                        )
                        dragSession = session

                        let nextOffset = clampedOffset(
                            CGSize(
                                width: session.startOffset.width + value.translation.width,
                                height: session.startOffset.height + value.translation.height
                            ),
                            scale: session.startScale,
                            baseRect: session.baseRect,
                            bounds: session.canvasRect
                        )
                        dragOffset = CGSize(
                            width: nextOffset.width - session.startOffset.width,
                            height: nextOffset.height - session.startOffset.height
                        )
                    }
                    .onEnded { value in
                        defer {
                            dragSession = nil
                            dragOffset = .zero
                            dragWasSuppressedByPinch = false
                        }
                        guard pinchSession == nil, !dragWasSuppressedByPinch else {
                            return
                        }
                        let session = dragSession ?? DragSession(
                            startScale: progress.zoomScale,
                            startOffset: CGSize(
                                width: progress.canvasOffsetX,
                                height: progress.canvasOffsetY
                            ),
                            baseRect: baseRect,
                            canvasRect: canvasRect
                        )
                        let proposedOffset = CGSize(
                            width: session.startOffset.width + value.translation.width,
                            height: session.startOffset.height + value.translation.height
                        )
                        let committedOffset = clampedOffset(
                            proposedOffset,
                            scale: session.startScale,
                            baseRect: session.baseRect,
                            bounds: session.canvasRect
                        )
                        coordinator.updateCanvasState(for: artwork.id, zoomScale: session.startScale, offset: committedOffset)
                    }
            )
            .modifier(
                FocalPinchGestureModifier(
                    startSession: { unitFocal in
                        let shouldSuppressDrag = dragSession != nil || dragOffset != .zero
                        dragSession = nil
                        dragOffset = .zero
                        dragWasSuppressedByPinch = shouldSuppressDrag
                        let focal = CGPoint(
                            x: canvasRect.minX + unitFocal.x * canvasRect.width,
                            y: canvasRect.minY + unitFocal.y * canvasRect.height
                        )
                        pinchSession = PinchSession(
                            startScale: progress.zoomScale,
                            startOffset: CGSize(
                                width: progress.canvasOffsetX,
                                height: progress.canvasOffsetY
                            ),
                            focalPoint: focal,
                            baseRect: baseRect,
                            canvasRect: canvasRect
                        )
                    },
                    updateMultiplier: { multiplier in
                        pinchMultiplier = multiplier
                    },
                    commit: { multiplier in
                        finalizePinch(multiplier: multiplier)
                    }
                )
            )
            .onChange(of: coordinator.hintFocusNonce) { _ in
                focusHintRegion(canvasRect: canvasRect, baseRect: baseRect)
            }
        }
    }

    private func activeTransform(canvasRect: CGRect, baseRect: CGRect) -> (scale: CGFloat, offset: CGSize) {
        if let session = pinchSession {
            let scale = clampedScale(session.startScale * pinchMultiplier)
            let effectiveMultiplier = scale / max(session.startScale, 0.0001)
            let offset = focalAnchoredOffset(
                session: session,
                multiplier: effectiveMultiplier,
                clampScale: scale
            )
            return (scale, offset)
        }
        if let session = dragSession {
            let proposed = CGSize(
                width: session.startOffset.width + dragOffset.width,
                height: session.startOffset.height + dragOffset.height
            )
            let offset = clampedOffset(proposed, scale: session.startScale, baseRect: session.baseRect, bounds: session.canvasRect)
            return (session.startScale, offset)
        }
        let scale = clampedScale(progress.zoomScale)
        let proposed = CGSize(
            width: progress.canvasOffsetX + dragOffset.width,
            height: progress.canvasOffsetY + dragOffset.height
        )
        let offset = clampedOffset(proposed, scale: scale, baseRect: baseRect, bounds: canvasRect)
        return (scale, offset)
    }

    private func finalizePinch(multiplier: CGFloat) {
        guard let session = pinchSession else {
            pinchMultiplier = 1
            return
        }
        let nextScale = clampedScale(session.startScale * multiplier)
        let effectiveMultiplier = nextScale / max(session.startScale, 0.0001)
        let nextOffset = focalAnchoredOffset(
            session: session,
            multiplier: effectiveMultiplier,
            clampScale: nextScale
        )
        coordinator.updateCanvasState(
            for: artwork.id,
            zoomScale: nextScale,
            offset: nextOffset
        )
        pinchSession = nil
        pinchMultiplier = 1
        dragSession = nil
        dragOffset = .zero
    }

    private func focalAnchoredOffset(session: PinchSession, multiplier: CGFloat, clampScale: CGFloat) -> CGSize {
        let dx = session.focalPoint.x - session.baseRect.midX
        let dy = session.focalPoint.y - session.baseRect.midY
        let raw = CGSize(
            width: dx * (1 - multiplier) + session.startOffset.width * multiplier,
            height: dy * (1 - multiplier) + session.startOffset.height * multiplier
        )
        return clampedOffset(raw, scale: clampScale, baseRect: session.baseRect, bounds: session.canvasRect)
    }

    fileprivate func applySVGViewportSync(_ viewport: SVGArtworkViewport, canvasRect: CGRect, baseRect: CGRect) {
        guard artwork.imageURL != nil,
              viewport.normalizedWidth > 0,
              viewport.normalizedHeight > 0,
              baseRect.width > 0,
              baseRect.height > 0 else { return }
        // The SVG webview reports the normalized base-content viewport it just painted (a
        // hint zoom). Invert SVGArtworkCanvasView.viewport() to recover the matching
        // zoom/offset so subsequent pan/pinch gestures continue from the hinted location.
        //
        //   artRect.width = canvasRect.width / viewport.normalizedWidth
        //   scale         = artRect.width / baseRect.width
        //   offset.x      = canvasRect.minX - baseRect.midX
        //                 + baseRect.width * scale * (0.5 - viewport.normalizedX)
        let scaleFromWidth = canvasRect.width / (CGFloat(viewport.normalizedWidth) * baseRect.width)
        let scaleFromHeight = canvasRect.height / (CGFloat(viewport.normalizedHeight) * baseRect.height)
        let proposedScale = min(scaleFromWidth, scaleFromHeight)
        let scale = max(1, min(proposedScale, maximumZoomScale))
        let proposedOffset = CGSize(
            width: canvasRect.minX - baseRect.midX + baseRect.width * scale * (0.5 - CGFloat(viewport.normalizedX)),
            height: canvasRect.minY - baseRect.midY + baseRect.height * scale * (0.5 - CGFloat(viewport.normalizedY))
        )
        let offset = clampedOffset(proposedOffset, scale: scale, baseRect: baseRect, bounds: canvasRect)
        let scaleDelta = abs(scale - CGFloat(progress.zoomScale))
        let offsetDelta = hypot(offset.width - CGFloat(progress.canvasOffsetX), offset.height - CGFloat(progress.canvasOffsetY))
        guard scaleDelta > 0.01 || offsetDelta > 0.5 else { return }
        coordinator.updateCanvasState(for: artwork.id, zoomScale: Double(scale), offset: offset)
    }

    private func focusHintRegion(canvasRect: CGRect, baseRect: CGRect) {
        guard artwork.imageURL == nil,
              let regionID = coordinator.highlightedRegionID,
              let region = artwork.regions.first(where: { $0.id == regionID }) else {
            return
        }
        let targetScale = clampedScale(max(CGFloat(progress.zoomScale), 2.6))
        let center = region.shape.center(in: baseRect)
        let targetOffset = clampedOffset(
            CGSize(
                width: canvasRect.midX - (baseRect.midX + (center.x - baseRect.midX) * targetScale),
                height: canvasRect.midY - (baseRect.midY + (center.y - baseRect.midY) * targetScale)
            ),
            scale: targetScale,
            baseRect: baseRect,
            bounds: canvasRect
        )
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            coordinator.updateCanvasState(for: artwork.id, zoomScale: targetScale, offset: targetOffset)
        }
    }

    private func clampedScale(_ scale: CGFloat) -> CGFloat {
        min(max(1, scale), maximumZoomScale)
    }

    private func canvasRect(in size: CGSize) -> CGRect {
        CGRect(origin: .zero, size: CGSize(width: max(1, size.width), height: max(1, size.height)))
    }

    private var maximumZoomScale: CGFloat {
        artwork.imageURL == nil ? 3 : 8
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

private struct FocalPinchGestureModifier: ViewModifier {
    let startSession: (UnitPoint) -> Void
    let updateMultiplier: (CGFloat) -> Void
    let commit: (CGFloat) -> Void

    @State private var isActive = false

    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.simultaneousGesture(
                MagnifyGesture()
                    .onChanged { value in
                        if !isActive {
                            isActive = true
                            startSession(value.startAnchor)
                        }
                        updateMultiplier(value.magnification)
                    }
                    .onEnded { value in
                        commit(value.magnification)
                        isActive = false
                    }
            )
        } else {
            content.simultaneousGesture(
                MagnificationGesture()
                    .onChanged { value in
                        if !isActive {
                            isActive = true
                            startSession(.center)
                        }
                        updateMultiplier(value)
                    }
                    .onEnded { value in
                        commit(value)
                        isActive = false
                    }
            )
        }
    }
}
