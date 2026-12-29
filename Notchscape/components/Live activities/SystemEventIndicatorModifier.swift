    //
    //  SystemEventIndicatorModifier.swift
    //  Notchscape
    //
    //  Created by Richard Kunkli on 12/08/2024.
    //

import SwiftUI
import Defaults

struct SystemEventIndicatorModifier: View {
    @Binding var eventType: SneakContentType
    @Binding var value: CGFloat
    @Binding var icon: String
    var sendEventBack: (CGFloat) -> Void
    
    var body: some View {
        HStack(spacing: 14) {
            switch (eventType) {
                case .volume:
                    if icon.isEmpty {
                        Image(systemName: SpeakerSymbol(value))
                            .contentTransition(.interpolate)
                            .symbolVariant(value > 0 ? .none : .slash)
                            .frame(width: 20, height: 15, alignment: .leading)
                    } else {
                        Image(systemName: icon)
                            .contentTransition(.interpolate)
                            .opacity(value.isZero ? 0.6 : 1)
                            .scaleEffect(value.isZero ? 0.85 : 1)
                            .frame(width: 20, height: 15, alignment: .leading)
                    }
                case .brightness:
                    Image(systemName: "sun.max.fill")
                        .contentTransition(.symbolEffect)
                        .frame(width: 20, height: 15)
                        .foregroundStyle(.white)
                case .backlight:
                    Image(systemName: value > 0.5 ? "light.max" : "light.min")
                        .contentTransition(.interpolate)
                        .frame(width: 20, height: 15)
                        .foregroundStyle(.white)
                case .mic:
                    Image(systemName: "mic")
                        .symbolVariant(value > 0 ? .none : .slash)
                        .contentTransition(.interpolate)
                        .frame(width: 20, height: 15)
                        .foregroundStyle(.white)
                default:
                    EmptyView()
            }
            if (eventType != .mic) {
                DraggableProgressBar(value: $value, type: eventType, onChange: sendEventBack)
                if Defaults[.showClosedNotchHUDPercentage] {
                    Text(HorizontalTrack.percentage(value))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .frame(width: 35, alignment: .trailing)
                }
            } else {
                Text("Mic \(value > 0 ? "unmuted" : "muted")")
                    .foregroundStyle(.white.opacity(0.84))
                    .lineLimit(1)
                    .allowsTightening(true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .symbolVariant(.fill)
        .imageScale(.large)
        .respectsNotchscapeMotionPreference()
    }
    
    func SpeakerSymbol(_ value: CGFloat) -> String {
        switch(value) {
            case 0:
                return "speaker.slash"
            case 0...0.3:
                return "speaker.wave.1"
            case 0.3...0.8:
                return "speaker.wave.2"
            case 0.8...1:
                return "speaker.wave.3"
            default:
                return "speaker.wave.2"
        }
    }
}

extension SneakContentType {
    var indicatorLabel: String {
        switch self {
        case .volume: String(localized: "Volume")
        case .brightness: String(localized: "Brightness")
        case .backlight: String(localized: "Backlight")
        case .mic: String(localized: "Mic")
        default: String(localized: "Level")
        }
    }
}

struct DraggableProgressBar: View {
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.colorSchemeContrast) private var contrast
    @Binding var value: CGFloat
    let type: SneakContentType
    var onChange: (CGFloat) -> Void

    @GestureState private var isDragging = false

    private var fraction: CGFloat { HorizontalTrack.boundedLevel(value) }
    private var tint: Color {
        contrast == .increased || !Defaults[.systemEventIndicatorUseAccent] ? .white : .effectiveAccent
    }

    private var fill: AnyShapeStyle {
        guard contrast != .increased && Defaults[.enableGradient] else { return AnyShapeStyle(tint) }
        let end = Defaults[.systemEventIndicatorUseAccent] ? tint.ensureMinimumBrightness(factor: 0.2) : .white.opacity(0.4)
        return AnyShapeStyle(LinearGradient(colors: [tint, end], startPoint: .trailing, endPoint: .leading))
    }

    var body: some View {
        let restingHeight: CGFloat = Defaults[.inlineHUD] ? 5 : 6
        let height = restingHeight + (isDragging ? 3 : 0)
        let glow = contrast != .increased && Defaults[.systemEventIndicatorShadow]
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(contrast == .increased ? 0.35 : 0.24))
                Capsule()
                    .fill(fill)
                    .frame(width: geo.size.width * fraction)
                    .shadow(color: glow ? tint.ensureMinimumBrightness(factor: 0.7) : .clear,
                            radius: glow ? 8 : 0, x: 3)
            }
            .frame(height: height)
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .updating($isDragging) { _, active, _ in active = true }
                .onChanged { gesture in
                    if let position = HorizontalTrack.fraction(at: gesture.location.x, width: geo.size.width,
                                                               rightToLeft: layoutDirection == .rightToLeft) {
                        setLevel(position)
                    }
                })
        }
        // Expand vertically only. Preserve the widths reserved for the camera,
        // percentage and adjacent Home controls, including during a drag.
        .frame(height: 22)
        .frame(height: restingHeight)
        .animation(NotchscapeMotion.feedback, value: isDragging)
        .respectsNotchscapeMotionPreference()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(type.indicatorLabel))
        .accessibilityValue(Text(HorizontalTrack.percentage(value)))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: setLevel(min(1, fraction + 1 / 16))
            case .decrement: setLevel(max(0, fraction - 1 / 16))
            @unknown default: break
            }
        }
    }

    private func setLevel(_ level: CGFloat) {
        value = level
        onChange(level)
    }
}
