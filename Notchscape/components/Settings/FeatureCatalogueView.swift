import SwiftUI
import Defaults
import AppKit

struct FeatureCatalogueView: View {
    @Default(.clipboardHistoryEnabled) private var clipboard
    @Default(.quickNotesEnabled) private var notes
    @Default(.deviceControlsEnabled) private var devices
    @Default(.textCaptureEnabled) private var textCapture
    @Default(.enableDownloadListener) private var downloads
    @Default(.systemDashboardEnabled) private var system
    @ObservedObject private var modes = WorkspaceModeManager.shared
    var body: some View {
        Form {
            Section {
                LabeledContent("Workspace Tools", value: "Calculator, snippets, Quicklinks, clocks and events")
                LabeledContent("File Encryption", value: "Protect a copy with a passphrase")
                VStack(alignment: .leading, spacing: 5) {
                    Button("Capture Studio…") { CaptureStudioController.shared.show() }
                    Text("Mark up images, search selected captures, record silent video, trim clips and convert files. Closing the studio stops recording and clears its search cache.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 5) {
                    Button("Windows & Workspaces…") { WindowToolsController.shared.show() }
                    Text("Switch apps without extra permissions. Moving windows requires Accessibility. Window previews use Screen Recording only when requested.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            } header: {
                Text("Tools on Demand")
            } footer: {
                Text("Turning on a tool never starts a screen or microphone recording.")
            }
            Section("Background Activity") {
                feature("Clipboard history", enabled: $clipboard,
                        detail: "Pauses when you lock your Mac or present. Turning it off keeps saved copies until you clear them.")
                feature("Quick Notes", enabled: $notes,
                        detail: "Turning this off closes the scratchpad and keeps your encrypted notes.")
                feature("Bluetooth and audio controls", enabled: $devices,
                        detail: "Updates open device controls every 30 seconds and checks optional battery alerts every two minutes. Turning this off stops device monitoring.")
                feature("Text and QR recognition", enabled: $textCapture,
                        detail: "Runs only when requested. Turning this off cancels pending results.")
                feature("Download watching", enabled: $downloads,
                        detail: "Checks active downloads every two seconds. Stops watching folders when disabled, locked or presenting.")
                feature("System tab", enabled: $system,
                        detail: "Checks CPU, memory, network and disk usage only while the tab is visible.")
            }
            Section("Privacy") {
                LabeledContent("Current Mode", value: modes.active?.title ?? "None")
                Text("Private tools close when you lock your Mac or present. Keep Awake ends when its timer expires, you lock or quit, or you switch to Travel or Presentation mode.")
                Text("Stopwatch and focus timers last for this session. Capture search text stays in memory.")
                    .foregroundStyle(.secondary)
                Button("Tools Settings…") { SettingsWindowController.shared.showWindow(section: "Tools") }
            }
            Section("Finder & Shortcuts") {
                Text("In Finder, choose Services to add files to Shelf, convert images to PNG, JPEG or HEIC, or create PDFs. Your original files stay intact.")
                Text("Enable missing services in System Settings → Keyboard → Keyboard Shortcuts → Services.")
                    .font(.callout).foregroundStyle(.secondary)
                Text("In Shortcuts, look for Open Notchscape Commands or Open Notchscape Workspace Tools.")
                Text("The notchscape://open/commands, /tools and /settings links open the corresponding page. They can’t run commands or start recording.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }.formStyle(.grouped)
    }

    private func feature(_ title: LocalizedStringKey, enabled: Binding<Bool>, detail: LocalizedStringKey) -> some View {
        Toggle(isOn: enabled) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.body)
                Text(detail).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct MusicQueueCapabilityView: View {
    @ObservedObject private var music = MusicManager.shared
    var body: some View {
        Form {
            Section("Up Next") {
                Label("Up Next is unavailable", systemImage: "list.bullet")
                Text("Open the current player to see its queue. Apple Music, Spotify and Now Playing don’t share the full queue with Notchscape.").foregroundStyle(.secondary)
                if let id = music.bundleIdentifier, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
                    Button("Open Current Player") { NSWorkspace.shared.openApplication(at: url, configuration: .init()) }
                }
                if !music.isPlayerIdle { LabeledContent("Now Playing", value: music.songTitle) }
            }
        }.formStyle(.grouped)
    }
}
