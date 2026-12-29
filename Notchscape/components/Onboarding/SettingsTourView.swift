import SwiftUI
import AppKit
import Defaults

@MainActor
final class SettingsTourWindowController {
    static let shared = SettingsTourWindowController()

    func show() {
        guard WorkspaceAccess.unlocked else { return }
        SettingsWindowController.shared.showPanel(.tour)
    }
}

struct SettingsTourView: View {
    @Default(.privacyProtectionEnabled) private var privacyProtectionEnabled
    @State private var progress = SettingsTourProgress()
    let onFinish: () -> Void
    let onSkip: () -> Void
    let onOpenSection: (String) -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Settings Tour").font(.headline)
                Spacer()
                Button("Skip Tour") { progress.skip(); onSkip() }
                    .help("Close the tour without changing any settings")
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 24).padding(.top, 20).padding(.bottom, 12)

            ProgressView(value: Double(progress.index + 1), total: Double(SettingsTourChapter.allCases.count))
                .accessibilityLabel("Step \(progress.index + 1) of \(SettingsTourChapter.allCases.count)")
                .padding(.horizontal, 24)

            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            Image(systemName: progress.chapter.symbol)
                                .font(.system(size: 26, weight: .medium)).foregroundStyle(Color.effectiveAccent)
                                .frame(width: 32)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(progress.chapter.title).font(.title2.bold())
                                    .accessibilityAddTraits(.isHeader)
                                Text(progress.chapter.subtitle).font(.callout).foregroundStyle(.secondary)
                            }
                        }

                        ForEach(progress.chapter.topics(accountsEnabled: AccountFeaturePolicy.enabled)
                            .filter { $0.sectionID != "FaceUnlock" || FaceUnlockManager.featureEnabled }, id: \.sectionID) { topic in
                            if let destination = NotchSettingsDestination.all.first(where: { $0.id == topic.sectionID }) {
                                Divider()
                                topicRow(topic, destination: destination)
                            }
                        }

                        Text("Taking this tour won’t change any settings.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 24).padding(.vertical, 20)
                    .id("chapterTop")
                }
                .onChange(of: progress.index) { _, _ in reader.scrollTo("chapterTop", anchor: .top) }
            }

            Divider()
            HStack {
                Button("Back") { progress.back() }.disabled(progress.isFirst)
                Spacer()
                Text("\(progress.index + 1) of \(SettingsTourChapter.allCases.count)")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button(progress.isLast ? "Done" : "Next") {
                    progress.next()
                    if progress.isFinished { onFinish() }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 24).padding(.vertical, 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .tint(.effectiveAccent)
        .controlSize(.regular)
        .respectsNotchscapeMotionPreference()
    }

    private func topicRow(_ topic: SettingsTourTopic, destination: NotchSettingsDestination) -> some View {
        let target = destination.id == "PrivacyProtection" && !privacyProtectionEnabled ? "Store" : destination.id
        let title = target == destination.id ? "Open \(destination.title) Settings" : "Browse Add-ons"
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: destination.symbol)
                .font(.body.weight(.medium)).foregroundStyle(.secondary)
                .frame(width: 18).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(destination.title).font(.headline).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 4)
                    Button(target == destination.id ? "Open" : "Browse Add-ons") { onOpenSection(target) }
                        .accessibilityLabel(title)
                        .accessibilityHint("Leaves the tour and opens this settings page")
                }
                Text(topic.summary).font(.callout)
                Text(topic.suggestion).font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}
