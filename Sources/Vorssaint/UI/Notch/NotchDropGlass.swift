// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// The personal island's glass reads as drops of water: it lets what lies
/// behind show through and bends it at the edge (`NotchLens`), and the light
/// runs along every edge, gathers inside the lip, where the glass is
/// thickest, and follows the pointer over a tile.
enum NotchDropGlass {
    /// Light from above and to one side: brightest on the edge that faces it
    /// and again on the far one, where a drop gathers it.
    static func edge(_ strength: Double) -> LinearGradient {
        LinearGradient(stops: [
            .init(color: .white.opacity(0.72 * strength), location: 0),
            .init(color: .white.opacity(0.2 * strength), location: 0.3),
            .init(color: .white.opacity(0.1 * strength), location: 0.62),
            .init(color: .white.opacity(0.5 * strength), location: 1),
        ], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// How far in from the island's outline the glass lets more through.
    static let lip: CGFloat = 20
    /// The share of the island's tint the lip sheds. Increase Contrast keeps
    /// the tint whole, up to the outline.
    static func lipClearing(contrast: ColorSchemeContrast) -> Double { contrast == .increased ? 0 : 0.2 }

    /// What the lens covers: the island's sides, without the shoulders that
    /// join it to the top of the display, and beyond its top, so that only
    /// the sides and the lower edge bend what is behind them.
    static func lensRect(outline box: CGRect) -> CGRect {
        guard box.minY < 0.5 else { return box }
        let shoulder = min(NotchLayout.shoulder(height: box.height), box.width / 2)
        return CGRect(x: box.minX + shoulder, y: box.minY - lensOverhang,
                      width: box.width - shoulder * 2, height: box.height + lensOverhang)
    }

    static let lensOverhang: CGFloat = 60

    /// How far the middle of the glass is blurred for a clarity of 0...1. At
    /// its clearest, just enough for a page's text not to be read.
    static func blur(clarity: Double) -> Double { 4 + 20 * (1 - min(max(clarity, 0), 1)) }

    /// How dark the glass is tinted for a clarity of 0...1: white text has to
    /// stand on it over a white page.
    static func tint(clarity: Double) -> Double { 0.8 - 0.35 * min(max(clarity, 0), 1) }

    /// How open the lip is down the island, from its top to its lower edge.
    /// Nothing opens as far down as the camera's row, which stays black; the
    /// sides open slowly below it, and the lower lip is open whole.
    static func lipStops(strip: Double, clearing: Double) -> [Gradient.Stop] {
        let start = min(max(strip, 0), 0.6)
        return [.init(color: .black.opacity(0), location: min(start + 0.06, 1)),
                .init(color: .black.opacity(clearing * 0.5), location: min(start + 0.3, 1)),
                .init(color: .black.opacity(clearing), location: 1)]
    }
}

/// A control's own drop: a quiet fill, light gathered inside its edge, and
/// the pointer's gleam where it is.
struct NotchDropSurface<Outline: InsettableShape>: View {
    let shape: Outline
    var selected = false
    /// The pointer in the surface's own space, while it is over it.
    var pointer: CGPoint?

    var body: some View {
        ZStack {
            shape.fill(.white.opacity(selected ? 0.15 : 0.07)
                .shadow(.inner(color: .white.opacity(selected ? 0.5 : 0.38), radius: 6)))
            if let pointer {
                GeometryReader { proxy in
                    RadialGradient(colors: [.white.opacity(0.2), .white.opacity(0)],
                                   center: UnitPoint(x: pointer.x / max(1, proxy.size.width),
                                                     y: pointer.y / max(1, proxy.size.height)),
                                   startRadius: 0, endRadius: 64)
                }
                .clipShape(shape)
                .transition(.opacity)
            }
            shape.strokeBorder(NotchDropGlass.edge(selected ? 1 : 0.78), lineWidth: 1)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Lays a drop behind a control, which lights up under the pointer where it
/// answers to it. Reduce Motion keeps the light still.
struct NotchDropPlate<Outline: InsettableShape>: ViewModifier {
    let shape: Outline
    var selected = false
    var interactive = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pointer: CGPoint?

    func body(content: Content) -> some View {
        content
            .background { NotchDropSurface(shape: shape, selected: selected, pointer: pointer) }
            .onContinuousHover(coordinateSpace: .local) { phase in
                guard interactive, !reduceMotion else { return }
                switch phase {
                case .active(let point):
                    if pointer == nil {
                        withAnimation(.easeOut(duration: 0.18)) { pointer = point }
                    } else {
                        pointer = point
                    }
                case .ended:
                    withAnimation(.easeOut(duration: 0.35)) { pointer = nil }
                }
            }
    }
}

/// The dimming over the island's glass. It eases off toward the outline, so
/// the lip lets through more of the colour behind it than the middle, where
/// the text is, and the island looks thick at its edge.
struct NotchDropShade: View {
    let contour: Path
    /// The shade down the island, as planned for its height.
    let stops: [Gradient.Stop]
    /// From the top of the canvas to the island's lower edge.
    let height: CGFloat
    /// The camera's strip as a share of that height.
    let strip: Double
    let openness: Double
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let box = contour.boundingRect
        if !box.isNull, box.width > 0, height > 0 {
            // Only as wide as the island: the canvas spans the display.
            let local = contour.offsetBy(dx: -box.minX, dy: 0)
            let lip = NotchDropGlass.lip
            LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
                .overlay {
                    NotchOutlineLight(outline: local, height: height, lineWidth: lip * 1.5, stops: NotchDropGlass.lipStops(
                        strip: strip, clearing: NotchDropGlass.lipClearing(contrast: contrast) * openness))
                        .blur(radius: lip * 0.3)
                        .blendMode(.destinationOut)
                }
                .compositingGroup()
                .frame(width: box.width, height: height)
                .mask(local)
                .padding(.leading, box.minX)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

/// Light of a changing strength along an outline, from the island's top to
/// its lower edge. Stroking the outline with a gradient gives the same picture,
/// but SwiftUI then paints every pixel of it on the CPU, again on each frame
/// of a resize: most of what opening the island cost. A plain gradient cut to
/// the stroke is left to the graphics processor.
struct NotchOutlineLight: View {
    let outline: Path
    let height: CGFloat
    let lineWidth: CGFloat
    let stops: [Gradient.Stop]

    var body: some View {
        // The outer half of the stroke lies beyond the outline's own frame,
        // and whole points keep the gradient's own frame on the pixels.
        let reach = (lineWidth / 2).rounded(.up)
        let end = reach / (height + reach * 2)
        LinearGradient(stops: stops, startPoint: UnitPoint(x: 0.5, y: end), endPoint: UnitPoint(x: 0.5, y: 1 - end))
            .mask(outline.offsetBy(dx: reach, dy: reach).stroke(.black, lineWidth: lineWidth))
            .padding(-reach)
    }
}

/// The light an open island catches: a bright line along its lower lip,
/// fading out toward the camera, and the glow the lip gathers inside it.
struct NotchGlassRim: View {
    let contour: Path
    let openness: Double

    var body: some View {
        let box = contour.boundingRect
        if !box.isNull, box.width > 0, box.height > 24, openness > 0 {
            let local = contour.offsetBy(dx: -box.minX, dy: -box.minY)
            let lip = NotchDropGlass.lip
            ZStack(alignment: .topLeading) {
                ZStack {
                    NotchOutlineLight(outline: local, height: box.height, lineWidth: lip, stops: [
                        .init(color: .white.opacity(0), location: 0.3),
                        .init(color: .white.opacity(0.12), location: 1),
                    ])
                        .blur(radius: lip * 0.35)
                        .blendMode(.plusLighter)
                    // Centred on the outline and masked to it: the inner half
                    // shows, a point wide, brightest at the lip.
                    NotchOutlineLight(outline: local, height: box.height, lineWidth: 2.2, stops: [
                        .init(color: .white.opacity(0), location: 0.08),
                        .init(color: .white.opacity(0.24), location: 0.5),
                        .init(color: .white.opacity(0.48), location: 0.85),
                        .init(color: .white.opacity(0.9), location: 1),
                    ])
                }
                .frame(width: box.width, height: box.height)
                .mask(local)
                .padding(EdgeInsets(top: box.minY, leading: box.minX, bottom: 0, trailing: 0))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .opacity(openness)
            .allowsHitTesting(false)
        }
    }
}

#if compiler(>=6.2)
/// Glass to see through. The styles macOS offers to apps frost everything
/// behind a window; the lens its loupe is made of frosts nothing and bends
/// what lies under its edge, as a drop does. Inside the edge a short blur
/// keeps the shapes and the colours behind but not their letters, which would
/// run through the island's own. Neither is public: where one is missing the
/// island keeps the frosted glass.
@available(macOS 26, *)
struct NotchLens: View {
    let contour: Path
    /// How far the middle is blurred, in points.
    let blur: Double

    static let isAvailable = NotchLensRimView.isAvailable && NotchLensCoreView.isAvailable

    var body: some View {
        let box = contour.boundingRect
        if !box.isNull, box.width > 0, box.height > 0 {
            let rect = NotchDropGlass.lensRect(outline: box)
            // Laid over the canvas, which the part beyond the top must not
            // stretch, and cut there.
            Color.clear.overlay(alignment: .topLeading) {
                ZStack {
                    NotchLensRim(radius: NotchLayout.surfaceRadius(height: box.height))
                        .mask(NotchBackdropOutline(path: contour.offsetBy(dx: -rect.minX, dy: -rect.minY)))
                    NotchLensCore(blur: blur)
                }
                .frame(width: rect.width, height: rect.height)
                .frame(height: box.height, alignment: .bottom)
                .clipped()
                .offset(x: rect.minX, y: box.minY)
            }
        }
    }
}

private struct NotchBackdropOutline: Shape {
    let path: Path
    func path(in rect: CGRect) -> Path { path }
}

@available(macOS 26, *)
private struct NotchLensRim: NSViewRepresentable {
    let radius: CGFloat

    func makeNSView(context: Context) -> NSGlassEffectView { NotchLensRimView.make() }

    func updateNSView(_ view: NSGlassEffectView, context: Context) {
        if view.cornerRadius != radius { view.cornerRadius = radius }
    }
}

@available(macOS 26, *)
private enum NotchLensRimView {
    private static let selector = NSSelectorFromString("set_variant:")
    /// The loupe's own glass.
    private static let loupe = 20

    static let isAvailable = NSGlassEffectView.instancesRespond(to: selector)

    static func make() -> NSGlassEffectView {
        let view = NSGlassEffectView()
        view.appearance = NSAppearance(named: .darkAqua)
        if let method = view.method(for: selector) {
            typealias Setter = @convention(c) (AnyObject, Selector, Int) -> Void
            unsafeBitCast(method, to: Setter.self)(view, selector, loupe)
        }
        return view
    }
}

private struct NotchLensCore: NSViewRepresentable {
    let blur: Double

    func makeNSView(context: Context) -> NotchLensCoreView { NotchLensCoreView() }

    func updateNSView(_ view: NotchLensCoreView, context: Context) { view.blur = blur }
}

/// A blur of what lies behind the window that fades out toward its edges,
/// where the lens takes over.
private final class NotchLensCoreView: NSView {
    private static let backdropClass = NSClassFromString("CABackdropLayer") as? CALayer.Type
    private static let filterClass = NSClassFromString("CAFilter") as? NSObject.Type
    private static let filterSelector = NSSelectorFromString("filterWithType:")
    /// Colour the blur averages away, given back.
    private static let saturation = 1.5

    static let isAvailable = backdropClass != nil && filter("gaussianBlur") != nil && filter("colorSaturate") != nil

    private let backdrop = NotchLensCoreView.backdropClass?.init() ?? CALayer()
    private let fade = CALayer()

    var blur: Double = 0 {
        didSet { if blur != oldValue { applyFilters() } }
    }

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.addSublayer(backdrop)
        backdrop.setValue(true, forKey: "windowServerAware")
        backdrop.setValue("islet.lens." + UUID().uuidString, forKey: "groupName")
        backdrop.setValue(1.0, forKey: "scale")
        // Stretched from its middle: the fade keeps its width at every size.
        fade.contents = Self.fadeImage
        fade.contentsScale = 2
        fade.contentsCenter = CGRect(x: 0.49, y: 0.49, width: 0.02, height: 0.02)
        backdrop.mask = fade
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        backdrop.frame = bounds
        fade.frame = backdrop.bounds
        CATransaction.commit()
    }

    private func applyFilters() {
        guard let blurring = Self.filter("gaussianBlur"), let colour = Self.filter("colorSaturate") else { return }
        blurring.setValue(blur, forKey: "inputRadius")
        blurring.setValue(true, forKey: "inputNormalizeEdges")
        colour.setValue(Self.saturation, forKey: "inputAmount")
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        backdrop.filters = [blurring, colour]
        CATransaction.commit()
    }

    private static func filter(_ type: String) -> NSObject? {
        guard let filterClass, filterClass.responds(to: filterSelector) else { return nil }
        return filterClass.perform(filterSelector, with: type)?.takeUnretainedValue() as? NSObject
    }

    /// Solid inside, clear at the edge, with the island's corners.
    private static let fadeImage: CGImage? = {
        let edge: CGFloat = 6, soft: CGFloat = 14, radius: CGFloat = 34
        let side = (edge + soft + radius) * 2 + 2
        let renderer = ImageRenderer(content: RoundedRectangle(cornerRadius: radius - edge, style: .continuous)
            .fill(.black)
            .padding(edge + soft / 2)
            .blur(radius: soft / 2)
            .frame(width: side, height: side))
        renderer.scale = 2
        return renderer.cgImage
    }()
}
#endif
