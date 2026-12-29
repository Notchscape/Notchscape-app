//
//  WelcomeView.swift
//  Notchscape
//
//  Created by Richard Kunkli on 2024. 09. 26..
//

import SwiftUI
import Defaults

struct WelcomeView: View {
    @Default(.appIconVariant) private var appIconVariant
    var onGetStarted: (() -> Void)? = nil
    var onSkip: (() -> Void)? = nil
    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(appIconVariant.assetName)
                .resizable().scaledToFit().frame(width: 88, height: 88)
                .accessibilityHidden(true)
            Text("Notchscape").font(.largeTitle.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Text("A quick tour helps you choose what belongs in your notch. Everything can be changed later.")
                .font(.body).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if !AccountFeaturePolicy.enabled {
                Text("No account needed. Your settings are saved on this Mac.")
                    .font(.callout).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button("Take a Quick Tour") { onGetStarted?() }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
            if let onSkip {
                Button("Skip Setup", action: onSkip)
                    .controlSize(.large)
                    .keyboardShortcut(.cancelAction)
            }
            Text("You can replay the tour from General settings or Help.")
                .font(.caption).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background {
            VisualEffectView(material: .underWindowBackground, blendingMode: .behindWindow)
                .ignoresSafeArea()
        }
    }
}

#Preview {
    WelcomeView()
}
