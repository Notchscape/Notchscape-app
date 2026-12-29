//
//  FileShareView.swift
//  Notchscape
//
//  Created by Alexander on 2025-09-24.
//

import AppKit
import Defaults
import SwiftUI
import UniformTypeIdentifiers

struct FileShareView: View {
    var animateAirDropArrival = false
    @EnvironmentObject private var vm: NotchscapeViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @ObservedObject private var performance = AppPerformanceManager.shared
    @StateObject private var quickShare = QuickShareService.shared
    @Default(.quickShareProvider) var quickShareProvider: String

    @State private var hostView: NSView?
    @State private var interactionNonce: UUID = .init()
    @State private var isProcessing = false
    @State private var dashPhase: CGFloat = 0
    @State private var borderHighlight = false
    
    private var selectedProvider: QuickShareProvider {
        quickShare.availableProviders.first(where: { $0.id == quickShareProvider }) ?? QuickShareProvider(id: "System Share Menu", imageData: nil, supportsRawText: true)
    }

    var body: some View {
        Button {
            Task { await handleClick() }
        } label: {
            dropArea
        }
            .buttonStyle(.plain)
            .accessibilityLabel("Choose files to share using \(selectedProvider.id)")
            .accessibilityValue(isProcessing || quickShare.isPickerOpen ? "Preparing to share" : "")
            .help("Choose files to share using \(selectedProvider.id)")
            .background(NSViewHost(view: $hostView))
            .onDrop(of: [.fileURL, .url, .utf8PlainText, .plainText, .data, .image], isTargeted: $vm.dropZoneTargeting) { providers in
                interactionNonce = .init()
                vm.dropEvent = true
                Task { await handleDrop(providers) }
                return true
            }
            .task(id: animateAirDropArrival && selectedProvider.id == "AirDrop" &&
                  !reduceMotion && !performance.suppressAnimations) {
                dashPhase = 0
                borderHighlight = false
                guard animateAirDropArrival, selectedProvider.id == "AirDrop",
                      !reduceMotion, !performance.suppressAnimations else { return }
                borderHighlight = true
                do { try await Task.sleep(for: .milliseconds(45)) }
                catch { return }
                guard !Task.isCancelled else { return }
                withAnimation(.smooth(duration: 0.56)) {
                    dashPhase = -24
                    borderHighlight = false
                }
            }
    }

    private var dropArea: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let active = vm.dropZoneTargeting
        let canAnimate = !reduceMotion && !performance.suppressAnimations
        let idleBorder = Color.primary.opacity(contrast == .increased ? 0.72 : borderHighlight ? 0.55 : 0.28)
        return ZStack {
            shape.strokeBorder(
                active ? Color.accentColor : idleBorder,
                style: StrokeStyle(lineWidth: active ? 2 : 1, lineCap: .round,
                                   dash: active ? [] : [6], dashPhase: dashPhase)
            )
            .allowsHitTesting(false)
            .accessibilityHidden(true)

            // Content
            VStack(spacing: 5) {
                ZStack {
                    Circle()
                        .fill(active ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.08))
                        .frame(width: 55, height: 55)
                    Group {
                        if let imgData = selectedProvider.imageData, let nsImg = NSImage(data: imgData) {
                            Image(nsImage: nsImg)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                        } else {
                            Image(systemName: "square.and.arrow.up")
                        }
                    }
                    .frame(width: 34, height: 34)
                    .foregroundStyle(active ? Color.accentColor : .primary)
                    .scaleEffect(active && canAnimate ? 1.05 : 1)
                    .animation(canAnimate ? NotchscapeMotion.feedback : nil, value: active)
                }

                Text(selectedProvider.id)
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(.primary)
                    .lineLimit(2).multilineTextAlignment(.center)

            }
            .padding(18)
            
            // Loading overlay
            if isProcessing || quickShare.isPickerOpen {
                shape.fill(.black.opacity(0.45))
                    .overlay(
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .controlSize(.small)
                    )
            }
        }
        .standardMaterialPanel(tint: .clear, cornerRadius: 14)
        .contentShape(shape)
        .respectsNotchscapeMotionPreference()
    }

    // MARK: - Actions

    private func handleDrop(_ providers: [NSItemProvider]) async {
        isProcessing = true
        defer { isProcessing = false }
        await quickShare.shareDroppedFiles(providers, using: selectedProvider, from: hostView)
    }
    
    private func handleClick() async {
        await quickShare.showFilePicker(for: selectedProvider, from: hostView)
    }
}

// MARK: - Host NSView extractor for anchoring share sheet

private struct NSViewHost: NSViewRepresentable {
    @Binding var view: NSView?
    
    func makeNSView(context: Context) -> NSView {
        let v = NSView(frame: .zero)
        DispatchQueue.main.async { self.view = v }
        return v
    }
    
    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { self.view = nsView }
    }
}
