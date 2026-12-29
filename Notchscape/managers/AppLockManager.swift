import AppKit
import Combine
import Defaults
import LocalAuthentication

/// A local privacy gate for app activation. macOS still owns process access.
@MainActor
final class AppLockManager {
    static let shared = AppLockManager()
    private var observations = Set<AnyCancellable>()
    private var context: LAContext?
    private var alert: NSAlert?
    private var approvedPID: pid_t?
    private var generation = UUID()

    private init() {}

    static func canProtect(_ identifier: String) -> Bool {
        AppActivationLockPolicy.canProtect(identifier, ownBundleIdentifier: Bundle.main.bundleIdentifier)
    }

    func start() {
        guard observations.isEmpty else { return }
        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didActivateApplicationNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] notification in
                MainActor.assumeIsolated {
                    if let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication {
                        self?.activated(app)
                    }
                }
            }
            .store(in: &observations)
        Defaults.publisher(keys: .privacyProtectionEnabled, .appLockEnabled, .protectedAppIDs)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.cancel()
                    if let app = NSWorkspace.shared.frontmostApplication { self?.activated(app) }
                }
            }
            .store(in: &observations)
    }

    func cancel() {
        generation = UUID()
        approvedPID = nil
        context?.invalidate()
        context = nil
        if let alert, alert.window.isVisible { NSApp.abortModal(); alert.window.orderOut(nil) }
    }

    private func activated(_ app: NSRunningApplication) {
        guard app.processIdentifier == NSWorkspace.shared.frontmostApplication?.processIdentifier else { return }
        if approvedPID != app.processIdentifier { approvedPID = nil }
        guard app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
        guard approvedPID == nil, WorkspaceAccess.unlocked,
              Defaults[.privacyProtectionEnabled], Defaults[.appLockEnabled],
              app.activationPolicy == .regular,
              let identifier = app.bundleIdentifier, Self.canProtect(identifier),
              Defaults[.protectedAppIDs].contains(identifier), app.hide() else { return }
        guard context == nil, alert == nil else { return }

        let request = UUID()
        generation = request
        let name = app.localizedName ?? identifier
        let prompt = NSAlert()
        prompt.messageText = "Open \(name)?"
        prompt.informativeText = "Authenticate with macOS to open this protected app."
        prompt.addButton(withTitle: "Unlock")
        prompt.addButton(withTitle: "Cancel")
        prompt.buttons.last?.keyEquivalent = "\u{1b}"
        alert = prompt
        NSApp.activate()
        let result = prompt.runModal()
        alert = nil
        guard result == .alertFirstButtonReturn, generation == request, WorkspaceAccess.unlocked else { return }

        let authentication = LAContext()
        context = authentication
        authentication.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Open \(name)") { [weak self] success, _ in
            Task { @MainActor in
                guard let self else { return }
                let sameRequest = self.generation == request
                if sameRequest { self.context = nil }
                guard AppActivationLockPolicy.canReopen(
                    authenticated: success, sameRequest: sameRequest, desktopUnlocked: WorkspaceAccess.unlocked,
                    protectionEnabled: Defaults[.privacyProtectionEnabled] && Defaults[.appLockEnabled],
                    appStillProtected: Defaults[.protectedAppIDs].contains(identifier), appRunning: !app.isTerminated
                ) else { return }
                self.approvedPID = app.processIdentifier
                app.unhide()
                if !app.activate() { self.approvedPID = nil }
            }
        }
    }
}
