//
//  MarqueeTextView.swift
//  Notchscape
//
//  Created by Richard Kunkli on 08/08/2024.
//

import SwiftUI

struct MarqueeText: View {
    @ObservedObject private var performance = AppPerformanceManager.shared
    @Binding var text: String
    let font: Font
    let nsFont: NSFont.TextStyle
    let textColor: Color
    let backgroundColor: Color
    let minDuration: Double
    let frameWidth: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var contentWidth: CGFloat = 0

    init(_ text: Binding<String>, font: Font = .body, nsFont: NSFont.TextStyle = .body, textColor: Color = .primary, backgroundColor: Color = .clear, minDuration: Double = 3.0, frameWidth: CGFloat = 200) {
        _text = text
        self.font = font
        self.nsFont = nsFont
        self.textColor = textColor
        self.backgroundColor = backgroundColor
        self.minDuration = minDuration
        self.frameWidth = frameWidth
    }

    var body: some View {
        let width = frameWidth.isFinite ? max(0, frameWidth) : 0
        let scrolls = width > 0 && contentWidth > width && !reduceMotion && !performance.suppressAnimations
        // Measure the single, untruncated title. Its natural line height keeps
        // the following scrubber in place before the first measurement arrives.
        Text(text)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { contentWidth = $0 }
            .frame(width: width, alignment: .leading)
            .hidden()
            .overlay(alignment: .leading) {
                if scrolls {
                    ScrollingTitle(text: text, contentWidth: contentWidth, delay: minDuration)
                        .id(text)
                } else {
                    Text(text).lineLimit(1).truncationMode(.tail)
                }
            }
            .font(font)
            .foregroundStyle(textColor)
            .frame(minHeight: NSFont.preferredFont(forTextStyle: nsFont).pointSize * 1.3)
            .background(backgroundColor)
            .clipped()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: text))
    }
}

private struct ScrollingTitle: View {
    let text: String
    let contentWidth: CGFloat
    let delay: Double
    @State private var moving = false
    private let spacing: CGFloat = 20

    var body: some View {
        let distance = contentWidth + spacing
        HStack(spacing: spacing) {
            Text(text)
            Text(text)
        }
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
        .offset(x: moving ? -distance : 0)
        .animation(.linear(duration: Double(distance) / 30).delay(delay).repeatForever(autoreverses: false),
                   value: moving)
        .onAppear { moving = true }
    }
}
