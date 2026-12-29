//
//  OnboardingFinishView.swift
//  Notchscape
//
//  Created by Alexander on 2025-06-23.
//


import SwiftUI

struct OnboardingFinishView: View {
    let onFinish: () -> Void
    let onOpenSettings: () -> Void
    var onOptionalAccess: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 16) {
            Spacer()

            Image(systemName: "sparkles")
                .font(.system(size: 52, weight: .medium))
                .foregroundColor(.effectiveAccent)
                .accessibilityHidden(true)

            Text("You’re All Set")
                .font(.largeTitle.weight(.semibold))
                .accessibilityAddTraits(.isHeader)

            Text("You can change your layout and manage optional access in Settings at any time.")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 340)
                .padding(.horizontal, 24)

            Spacer()

            VStack(spacing: 12) {
                if let onOptionalAccess {
                    Button("Set Up Optional Access…", action: onOptionalAccess)
                }
                Button(action: onOpenSettings) {
                    Label("Customize in Settings", systemImage: "gearshape")
                }

                Button("Finish", action: onFinish)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
            .padding(24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            VisualEffectView(material: .underWindowBackground, blendingMode: .behindWindow)
                .ignoresSafeArea()
        )
    }
}

#Preview {
    OnboardingFinishView(onFinish: { }, onOpenSettings: { })
}
