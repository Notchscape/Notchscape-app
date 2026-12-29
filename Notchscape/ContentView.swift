//
//  ContentView.swift
//  NotchscapeApp
//
//  Created by Harsh Vardhan Goswami  on 02/08/24
//  Modified by Richard Kunkli on 24/08/2024.
//

import AVFoundation
import Combine
import Defaults
import KeyboardShortcuts
import SwiftUI
import SwiftUIIntrospect

@MainActor
struct ContentView: View {
    private enum ClosedActivityPage: Int, CaseIterable {
        case combined
        case music
        case agent
    }

    @ObservedObject private var audioRouting = AudioRoutingManager.shared
    @ObservedObject private var audioDevices = DeviceControlsManager.shared

    private var airPodsActivity: AudioRoutingManager.AirPodsActivity? {
        guard Defaults[.airPodsActivityEnabled], liveActivitiesEnabled, activityProfile != .minimal,
              modes.active?.hidesPrivateContent != true else { return nil }
        return audioRouting.airPodsActivity
    }

    @ObservedObject private var homeLayouts = HomeLayouts.shared
    private var homeLayout: HomeLayoutConfiguration? { vm.customHomeLayout }

    @EnvironmentObject var vm: NotchscapeViewModel
    @ObservedObject var webcamManager = WebcamManager.shared

    @ObservedObject var coordinator = NotchscapeCoordinator.shared
    @ObservedObject var musicManager = MusicManager.shared
    @ObservedObject var batteryModel = BatteryStatusViewModel.shared
    @ObservedObject var brightnessManager = BrightnessManager.shared
    @ObservedObject var volumeManager = VolumeManager.shared
    @ObservedObject private var agentStatusManager = AgentStatusManager.shared
    @ObservedObject private var calendarManager = CalendarManager.shared
    @ObservedObject private var weatherManager = WeatherManager.shared
    @ObservedObject private var sportsManager = SportsActivityManager.shared
    @ObservedObject private var downloadWatcher = DownloadWatcher.shared
    @ObservedObject private var notchTimer = NotchTimerManager.shared
    @ObservedObject private var privacyMonitor = PrivacyActivityMonitor.shared
    @ObservedObject private var modes = WorkspaceModeManager.shared
    @ObservedObject private var computerConnect = ScreenBridgeManager.shared
    @State private var hoverTask: Task<Void, Never>?
    @State private var isHovering: Bool = false
    @State private var anyDropDebounceTask: Task<Void, Never>?
    @State private var closedActivityPage: ClosedActivityPage = .combined
    @State private var agentDetailExpanded = false
    @State private var animateAirDropArrival = false

    @State private var gestureProgress: CGFloat = .zero

    @State private var haptics: Bool = false

    @Namespace var albumArtNamespace

    @Default(.useMusicVisualizer) var useMusicVisualizer

    @Default(.showNotHumanFace) var showNotHumanFace

    @Default(.weatherEnabled) private var weatherEnabled
    @Default(.weatherOnLiveTab) private var weatherOnLiveTab
    @Default(.agentUsageEnabled) private var agentUsageEnabled
    @Default(.liveActivitiesEnabled) private var liveActivitiesEnabled
    @Default(.musicActivityOverride) private var musicActivityOverride
    @Default(.agentStatusEnabled) private var agentStatusEnabled
    @Default(.liveActivityPriority) private var savedLiveActivityPriority
    private var liveActivityPriority: LiveActivityPriority {
        modes.active?.preferredActivity.flatMap(LiveActivityPriority.init(rawValue:)) ?? savedLiveActivityPriority
    }
    private func modeAllows(_ activity: WorkspaceActivity) -> Bool { modes.active?.allows(activity) ?? true }
    @Default(.activityProfile) private var activityProfile
    @Default(.privacyActivitiesEnabled) private var privacyActivitiesEnabled
    @Default(.weatherAlertsEnabled) private var weatherAlertsEnabled
    @Default(.timerActivitiesEnabled) private var timerActivitiesEnabled
    @Default(.sportsActivitiesEnabled) private var sportsActivitiesEnabled
    @Default(.nonNotchPresentation) private var nonNotchPresentation
    @Default(.appTheme) private var appTheme
    @Default(.focusedHomeMusic) private var focusedHomeMusic

    private var wantsFocusedPlayer: Bool {
        showsFocusedHomeMusic(on: coordinator.currentView, isPlaying: musicManager.isPlaying,
                              musicAllowed: modes.active?.hidesPrivateContent != true && modeAllows(.music))
    }
    private var showsFocusedPlayer: Bool {
        wantsFocusedPlayer && !vm.showsFullHomeDuringPlayback && (homeLayout?.panel ?? HomeLayoutConfiguration.Panel.none) == .none
    }
    @Default(.homeTileTransparency) private var homeTileTransparency
    @Environment(\.accessibilityReduceTransparency) private var reduceGlassTransparency
    @Default(.starWarsVaderArtwork) private var starWarsVaderArtwork
    @Default(.useCustomAccentColor) private var useCustomAccentColor
    @Default(.customAccentColorData) private var customAccentColorData
    @Default(.hiddenHomeWidgets) private var hiddenHomeWidgets
    @Default(.quickActions) private var quickActions
    @ObservedObject private var performance = AppPerformanceManager.shared

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var motionEnabled: Bool { !reduceMotion && !performance.suppressAnimations }
    private var surfaceMotion: Animation? {
        motionEnabled ? NotchscapeMotion.surface(open: vm.notchState == .open) : nil
    }
    private var settleMotion: Animation? { motionEnabled ? NotchscapeMotion.selection : nil }
    private var menuBarRevealMotion: Animation? {
        guard motionEnabled else { return nil }
        let curve = ExternalMenuBarRevealPolicy.transitionControlPoints
        return .timingCurve(curve.x1, curve.y1, curve.x2, curve.y2,
                            duration: ExternalMenuBarRevealPolicy.transitionDuration)
    }
    private var activityMotion: Animation? {
        motionEnabled && modes.active?.hidesPrivateContent != true ? NotchscapeMotion.activity : nil
    }

    private struct SurfaceState: Equatable {
        let open: Bool
        let size: CGSize
        let menuBarRevealed: Bool
    }

    private struct ActivityVisibility: Equatable {
        let calendar, timer, privacy, sports, weather, download, completedDownload, music, connected, airPods: Bool
    }

    private var activityVisibility: ActivityVisibility {
        ActivityVisibility(
            calendar: upcomingCalendarActivity != nil, timer: timerActivityIsVisible,
            privacy: privacyActivityIsVisible, sports: activeSportsGame != nil,
            weather: activeWeatherAlert != nil, download: activeDownload != nil,
            completedDownload: downloadWatcher.recentlyCompletedName != nil && allowsDownloadActivity,
            music: hasMusicActivity, connected: computerConnectActivityVisible, airPods: airPodsActivity != nil
        )
    }

    private struct AgentMotionState: Equatable {
        let id: String
        let state: AgentActivityState
    }

    private let extendedHoverPadding: CGFloat = 30
    private let zeroHeightHoverPadding: CGFloat = 10
    private let closedActivityDetailWidth: CGFloat = 154
    private let closedActivitySpacing: CGFloat = 8

    private var agentActivityTransition: AnyTransition {
        .asymmetric(
            insertion: .scale(scale: 0.92, anchor: .top).combined(with: .opacity),
            removal: .offset(y: -4)
                .combined(with: .scale(scale: 0.88, anchor: .top))
                .combined(with: .opacity)
        )
    }

    private var topCornerRadius: CGFloat {
       ((vm.notchState == .open) && Defaults[.cornerRadiusScaling])
                ? cornerRadiusInsets.opened.top
                : cornerRadiusInsets.closed.top
    }

    private var currentNotchShape: NotchShape {
        NotchShape(
            topCornerRadius: topCornerRadius,
            bottomCornerRadius: ((vm.notchState == .open) && Defaults[.cornerRadiusScaling])
                ? expandedBottomCornerRadius
                : cornerRadiusInsets.closed.bottom,
            detached: vm.menuBarRevealed || overflowMusicOffset > 0 ? 1 : 0,
            revealRounding: vm.menuBarRevealed ? 1 : 0
        )
    }

    // Round only the expanded lower shoulders. Top attachment, outer size and
    // every closed/HUD geometry stay on the existing measured values.
    private var expandedBottomCornerRadius: CGFloat { cornerRadiusInsets.opened.bottom + 6 }

    private var displayGeometry: DisplayGeometrySnapshot? {
        guard let screen = vm.screenUUID.flatMap({ NSScreen.screen(withUUID: $0) }) else { return nil }
        return NSScreenDisplayGeometryAdapter.snapshot(for: screen)
    }

    private var sportsUsesPhysicalNotchLayout: Bool { displayGeometry?.usesLegacyNotchLayout == true }

    private var usesNotchlessIslandPresentation: Bool {
        !sportsUsesPhysicalNotchLayout && nonNotchPresentation == .dynamicIsland
    }

    private var cameraGap: CGFloat {
        guard let geometry = displayGeometry, geometry.usesLegacyNotchLayout else { return 0 }
        return CompactActivityLayout.centeredGap(
            width: geometry.reportedTopGap?.width ?? vm.closedNotchSize.width,
            centerOffset: geometry.reportedTopGap?.centerOffset ?? 0
        )
    }

    private var floatingIslandTopInset: CGFloat { 3 }

    private var floatingIslandHeight: CGFloat {
        let screen = vm.screenUUID.flatMap { NSScreen.screen(withUUID: $0) }
        let menuBarHeight = screen.map { $0.frame.maxY - $0.visibleFrame.maxY }
            ?? vm.closedNotchSize.height
        return max(18, min(vm.closedNotchSize.height, menuBarHeight - 6))
    }

    private var visibleScoreBanner: SportsScoreBanner? {
        guard vm.notchState == .closed, !vm.hideOnClosed, usesNotchlessIslandPresentation,
              !coordinator.helloAnimationRunning, !coordinator.expandingView.show, !coordinator.sneakPeek.show,
              upcomingCalendarActivity == nil, !timerActivityIsVisible, !privacyActivityIsVisible else { return nil }
        return activeSportsBanner
    }

    private var closedIslandHeight: CGFloat {
        visibleScoreBanner == nil ? floatingIslandHeight : SportsScorePopdown.height
    }

    private var closedIslandRadius: CGFloat {
        visibleScoreBanner == nil ? floatingIslandHeight / 2 : SportsScorePopdown.cornerRadius
    }

    private var activeAgentActivity: AgentActivity? {
        guard modeAllows(.agent), liveActivitiesEnabled, agentStatusEnabled, activityProfile != .entertainment else { return nil }
        return agentStatusManager.activities.first
    }

    private var upcomingCalendarActivity: EventModel? {
        guard modeAllows(.calendar), liveActivitiesEnabled,
              activityProfile == .everything || activityProfile == .focus else { return nil }
        return calendarManager.upcomingAlertEvent ?? calendarManager.upcomingReminderEvent
    }

    private var allowsDownloadActivity: Bool {
        guard liveActivitiesEnabled, Defaults[.enableDownloadListener] else { return false }
        let normal = modeAllows(.download) && (activityProfile == .everything || activityProfile == .entertainment)
        let override = homeLayout?.allowFocusDownloads == true && activityProfile == .focus
            && modes.active?.hidesPrivateContent != true
        return normal || override
    }

    private var activeDownload: DownloadFile? {
        allowsDownloadActivity ? downloadWatcher.downloadFiles.first : nil
    }

    private var activeWeatherAlert: WeatherSnapshot? {
        guard modeAllows(.weather), liveActivitiesEnabled,
              activityProfile == .everything,
              weatherAlertsEnabled,
              let weather = weatherManager.weather,
              weather.isAlertWorthy else { return nil }
        return weather
    }

    private var activeSportsGame: SportsGame? {
        guard modeAllows(.sports), liveActivitiesEnabled,
              sportsActivitiesEnabled,
              activityProfile == .everything || activityProfile == .entertainment else { return nil }
        return sportsManager.currentGame
    }

    private var activeSportsBanner: SportsScoreBanner? {
        guard modeAllows(.sports), liveActivitiesEnabled, sportsActivitiesEnabled,
              activityProfile == .everything || activityProfile == .entertainment else { return nil }
        return sportsManager.scoreBanner
    }

    private var privacyActivityIsVisible: Bool {
        modeAllows(.privacy) && liveActivitiesEnabled
            && privacyActivitiesEnabled
            && activityProfile != .entertainment
            && privacyMonitor.shouldShowActivity
            && (privacyMonitor.microphoneInUse || privacyMonitor.cameraInUse)
    }

    private var timerActivityIsVisible: Bool {
        modeAllows(.timer) && liveActivitiesEnabled
            && timerActivitiesEnabled
            && (activityProfile == .everything || activityProfile == .focus)
            && (notchTimer.endDate != nil || notchTimer.justFinished)
    }

    private var hasMusicActivity: Bool {
        MusicPresentationPolicy.isAllowed(
            musicEnabled: coordinator.musicLiveActivityEnabled,
            overrideEnabled: musicActivityOverride,
            liveActivitiesEnabled: liveActivitiesEnabled,
            profileAllowsMusic: activityProfile == .everything || activityProfile == .entertainment
        )
            && modeAllows(.music)
            && (!coordinator.expandingView.show || coordinator.expandingView.type == .music)
            && (musicManager.isPlaying || !musicManager.isPlayerIdle)
            && !vm.hideOnClosed
    }

    private var overflowMusicOffset: CGFloat {
        guard vm.menuBarOverflowExpanded, vm.notchState == .closed, hasMusicActivity,
              !coordinator.sneakPeek.show || coordinator.sneakPeek.type == .music,
              let screen = vm.screenUUID.flatMap({ NSScreen.screen(withUUID: $0) }) else { return 0 }
        return max(NSStatusBar.system.thickness, screen.safeAreaInsets.top) + 4
    }

    private var computerConnectActivityVisible: Bool {
        computerConnect.connected && computerConnect.showConnectionActivity && liveActivitiesEnabled &&
        modes.active?.hidesPrivateContent != true && !vm.hideOnClosed
    }
    private var computedChinWidth: CGFloat {
        var chinWidth: CGFloat = vm.closedNotchSize.width

        if coordinator.expandingView.type == .battery && coordinator.expandingView.show
            && vm.notchState == .closed && Defaults[.showPowerStatusNotifications]
        {
            chinWidth = batteryNotificationLanes.map {
                CGFloat($0.totalWidth) + 2 * cornerRadiusInsets.closed.bottom
            } ?? 640 // Keep the existing notchless chin width.
        } else if visibleScoreBanner != nil {
            chinWidth = SportsScorePopdown.width + 2 * cornerRadiusInsets.closed.bottom
        } else if (upcomingCalendarActivity != nil || timerActivityIsVisible
            || (!privacyActivityIsVisible && activeSportsGame == nil && activeAgentActivity == nil
                && (activeDownload != nil || activityVisibility.completedDownload || activeWeatherAlert != nil || airPodsActivity != nil)))
            && vm.notchState == .closed && !vm.hideOnClosed {
            chinWidth = compactActivityLayout.width + 2 * cornerRadiusInsets.closed.bottom
        } else if privacyActivityIsVisible && vm.notchState == .closed && !vm.hideOnClosed {
            chinWidth = privacyActivityWidth + 2 * cornerRadiusInsets.closed.bottom
        } else if activeSportsGame != nil && vm.notchState == .closed && !vm.hideOnClosed {
            let scoreWidth = usesNotchlessIslandPresentation
                ? IslandScoreRow.width : activityCenterSpace + 2 * InlineScoreRow.wing
            chinWidth = scoreWidth + 2 * cornerRadiusInsets.closed.bottom
        } else if activeAgentActivity != nil && vm.notchState == .closed && !vm.hideOnClosed {
            chinWidth += agentDetailExpanded
                ? 2 * (closedActivityDetailWidth + closedActivitySpacing)
                : (2 * max(0, vm.effectiveClosedNotchHeight - 12) + 20)
        } else if vm.notchState == .closed && hasMusicActivity
        {
            chinWidth += (2 * max(0, vm.effectiveClosedNotchHeight - 12) + 20)
        } else if computerConnectActivityVisible && vm.notchState == .closed {
            chinWidth = privacyActivityWidth + 2 * cornerRadiusInsets.closed.bottom
        } else if !coordinator.expandingView.show && vm.notchState == .closed
            && (!musicManager.isPlaying && musicManager.isPlayerIdle) && Defaults[.showNotHumanFace]
            && !vm.hideOnClosed
        {
            chinWidth += (2 * max(0, vm.effectiveClosedNotchHeight - 12) + 20)
        }

        return chinWidth
    }

    var body: some View {
        // Render the selected page and its frame together. The view model's
        // size can still update separately for pointer routing.
        let expandedSize = vm.expandedNotchSize
        let isOpen = vm.notchState == .open
        // Calculate scale based on gesture progress only
        let gestureScale: CGFloat = {
            guard gestureProgress != 0 else { return 1.0 }
            let scaleFactor = 1.0 + gestureProgress * 0.01
            return max(0.6, scaleFactor)
        }()
        
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                let mainLayout = NotchLayout()
                    // The notch is a nonactivating panel. Its controls must remain
                    // legible while the user keeps keyboard focus in another app.
                    .environment(\.appearsActive, isOpen)
                    .frame(alignment: .top)
                    .padding(
                        .horizontal,
                        vm.notchState == .open
                        ? Defaults[.cornerRadiusScaling]
                        ? (cornerRadiusInsets.opened.top) : (cornerRadiusInsets.opened.bottom)
                        : cornerRadiusInsets.closed.bottom
                    )
                    .padding([.horizontal, .bottom], vm.notchState == .open ? 12 : 0)
                    .padding(
                        .bottom,
                        vm.effectiveClosedNotchHeight == 0 ? 10 : 0
                    )

                mainLayout
                    .frame(
                        width: isOpen ? expandedSize.width : nil,
                        height: isOpen ? expandedSize.height : nil,
                        alignment: isOpen || !sportsUsesPhysicalNotchLayout ? .top : .center
                    )
                    .background {
                        ZStack(alignment: .top) {
                            if isOpen && (showsFocusedPlayer || (appTheme == .glass && coordinator.currentView == .home)) {
                                Group {
                                    if showsFocusedPlayer {
                                        Color.black
                                    } else {
                                        Color.clear
                                            .notchGlassSurface(in: Rectangle(), interactive: false,
                                                               overArtwork: true, opaqueFill: .black)
                                            .environment(\.colorScheme, .dark)
                                    }
                                }
                                    .overlay {
                                        if appTheme.hasHomeScene {
                                            ExpandedMenuThemeBackground(theme: appTheme, vaderArtwork: starWarsVaderArtwork,
                                                size: expandedSize, isExpanded: true, isHome: true)
                                        }
                                    }
                                    .overlay {
                                        GeometryReader { geometry in
                                            let height = max(1, geometry.size.height)
                                            let capHeight = displayGeometry?.reportedTopGap?.height
                                                ?? vm.closedNotchSize.height
                                            let darkEnd = min(1, max(0, capHeight / height))
                                            let fadeLength = min(1 - darkEnd, 48 / height)
                                            let transparency = HomeTileSurfacePolicy.boundedTransparency(homeTileTransparency)
                                            let glassShadeOpacity: Double = if showsFocusedPlayer {
                                                0.60
                                            } else if reduceGlassTransparency || performance.reduceTransparency {
                                                1
                                            } else {
                                                0.30 * (1 - transparency)
                                            }
                                            let glassShade = Color.black.opacity(glassShadeOpacity)
                                            LinearGradient(stops: [
                                                .init(color: .black, location: 0),
                                                .init(color: .black, location: darkEnd),
                                                .init(color: .black.opacity(0.9 + 0.1 * glassShadeOpacity), location: darkEnd + fadeLength * 0.2),
                                                .init(color: .black.opacity(0.5 + 0.5 * glassShadeOpacity), location: darkEnd + fadeLength * 0.5),
                                                .init(color: .black.opacity(0.1 + 0.9 * glassShadeOpacity), location: darkEnd + fadeLength * 0.8),
                                                .init(color: glassShade, location: darkEnd + fadeLength),
                                                .init(color: glassShade, location: 1)
                                            ], startPoint: .top, endPoint: .bottom)
                                        }
                                    }
                            } else {
                                Color.black
                                if appTheme.hasHomeScene {
                                    ExpandedMenuThemeBackground(theme: appTheme, vaderArtwork: starWarsVaderArtwork,
                                        size: expandedSize, isExpanded: isOpen, isHome: coordinator.currentView == .home)
                                }
                            }
                        }
                        .padding(.bottom, vm.notchState == .closed && vm.effectiveClosedNotchHeight == 0 ? 10 : 0)
                        .allowsHitTesting(false)
                    }
                    // Apply the mask after the final frame. Flexible Home/Live
                    // content can otherwise grow beyond the earlier mask and
                    // expose a rectangular outer edge.
                    .conditionalModifier(usesNotchlessIslandPresentation) { view in
                        view
                            .frame(
                                height: vm.notchState == .closed ? closedIslandHeight : nil,
                                alignment: .top
                            )
                            .clipShape(
                                RoundedRectangle(
                                    cornerRadius: vm.notchState == .closed
                                        ? closedIslandRadius
                                        : expandedBottomCornerRadius,
                                    style: .continuous
                                )
                            )
                            .offset(y: floatingIslandTopInset)
                    }
                    .conditionalModifier(!usesNotchlessIslandPresentation) { view in
                        view.clipShape(currentNotchShape)
                    }
                    .shadow(
                        color: !vm.menuBarRevealed && (isOpen || isHovering) && Defaults[.enableShadow]
                            ? .black.opacity(0.7) : .clear,
                        radius: Defaults[.cornerRadiusScaling] ? 6 : 4
                    )
                    // Revealing the bar also changes the Bartender clearance.
                    // Animate that resize, the mask and the shadow on the window's curve.
                    .animation(
                        vm.isMenuBarTransitioning ? menuBarRevealMotion : surfaceMotion,
                        value: SurfaceState(open: isOpen, size: isOpen ? expandedSize : vm.notchSize,
                                            menuBarRevealed: vm.menuBarRevealed)
                    )
                    .conditionalModifier(usesNotchlessIslandPresentation) { view in
                        view.contentShape(
                            RoundedRectangle(
                                cornerRadius: vm.notchState == .closed
                                    ? closedIslandRadius
                                    : expandedBottomCornerRadius,
                                style: .continuous
                            )
                        )
                    }
                    .conditionalModifier(!usesNotchlessIslandPresentation) { view in
                        view.contentShape(currentNotchShape)
                    }
                    .onGeometryChange(for: CGSize.self, of: { $0.size }) { size in
                        vm.pointerSurfaceSize = size
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Notch menu")
                    .accessibilityAction(named: Text(vm.notchState == .open ? "Close menu" : "Open menu")) {
                        if vm.notchState == .open { vm.close() }
                        else { doOpen() }
                    }
                    .onHover { hovering in
                        handleHover(hovering)
                    }
                    .onTapGesture {
                        doOpen()
                    }
                    .conditionalModifier(Defaults[.enableGestures]) { view in
                        view
                            .panGesture(direction: .down) { translation, phase in
                                handleDownGesture(translation: translation, phase: phase)
                            }
                    }
                    .conditionalModifier(Defaults[.closeGestureEnabled] && Defaults[.enableGestures]) { view in
                        view
                            .panGesture(direction: .up) { translation, phase in
                                handleUpGesture(translation: translation, phase: phase)
                            }
                    }
                    .onReceive(NotificationCenter.default.publisher(for: .sharingDidFinish)) { _ in
                        if vm.notchState == .open && !vm.menuBarRevealed && !isHovering && !vm.isBatteryPopoverActive {
                            hoverTask?.cancel()
                            hoverTask = Task {
                                try? await Task.sleep(for: .milliseconds(100))
                                guard !Task.isCancelled else { return }
                                await MainActor.run {
                                    if self.vm.notchState == .open && !self.vm.menuBarRevealed && !self.isHovering && !self.vm.isBatteryPopoverActive && !SharingStateManager.shared.preventNotchClose {
                                        self.vm.close()
                                    }
                                }
                            }
                        }
                    }
                    .onChange(of: vm.notchState) { _, newState in
                        computerConnect.updateNotchProtection(width: vm.notchSize.width, open: newState == .open)
                        if newState == .closed { isHovering = false }
                    }
                    .onChange(of: vm.isBatteryPopoverActive) {
                        if !vm.isBatteryPopoverActive && !isHovering && vm.notchState == .open && !SharingStateManager.shared.preventNotchClose {
                            hoverTask?.cancel()
                            hoverTask = Task {
                                try? await Task.sleep(for: .milliseconds(100))
                                guard !Task.isCancelled else { return }
                                await MainActor.run {
                                    if !self.vm.isBatteryPopoverActive && !self.isHovering && self.vm.notchState == .open && !SharingStateManager.shared.preventNotchClose {
                                        self.vm.close()
                                    }
                                }
                            }
                        }
                    }
                    .sensoryFeedback(.alignment, trigger: haptics)
                    .contextMenu {
                        WorkspaceModeMenu()
                        Divider()
                        if coordinator.currentView == .home {
                            Button(vm.isEditingHomeLayout ? "Done Editing Home" : "Edit Home…", systemImage: "square.grid.2x2") {
                                Defaults[.homeWidgetOrder] = HomeLayoutPolicy.normalized(Defaults[.homeWidgetOrder],
                                    legacyWeatherPosition: Defaults[.weatherTilePosition].rawValue)
                                withAnimation(settleMotion) { vm.isEditingHomeLayout.toggle() }
                            }.disabled(homeLayout != nil || showsFocusedPlayer || modes.active?.homePriority.isEmpty == false || modes.active?.hidesPrivateContent == true)
                            HomeFavoritesMenu(display: vm.screenUUID)
                            Divider()
                        }
                        Button("Settings") {
                            DispatchQueue.main.async {
                                SettingsWindowController.shared.showWindow()
                            }
                        }
                        .keyboardShortcut(KeyEquivalent(","), modifiers: .command)
                        //                    Button("Edit") { // Doesnt work....
                        //                        let dn = DynamicNotch(content: EditPanelView())
                        //                        dn.toggle()
                        //                    }
                        //                    .keyboardShortcut("E", modifiers: .command)
                    }
                    .offset(y: overflowMusicOffset)
                    .overlay(alignment: .top) {
                        if overflowMusicOffset > 0 {
                            Color.clear
                                .frame(width: vm.closedNotchSize.width, height: vm.closedNotchSize.height)
                                .contentShape(Rectangle())
                                .onHover(perform: handleHover)
                                .onTapGesture(perform: doOpen)
                                .accessibilityHidden(true)
                        }
                    }
                    .animation(settleMotion, value: overflowMusicOffset)
                if vm.chinHeight > 0 {
                    Rectangle()
                        .fill(Color.black.opacity(0.01))
                        .frame(width: computedChinWidth, height: vm.chinHeight)
                }
            }
        }
        .padding(.bottom, 8)
        .onChange(of: overflowMusicOffset, initial: true) { _, offset in
            vm.pointerSurfaceOffset = offset
        }
        .frame(maxWidth: windowSize.width, maxHeight: windowSize.height, alignment: .top)
        .compositingGroup()
        .scaleEffect(
            x: CGFloat(NotchGestureLayoutPolicy.horizontalScale(
                requested: Double(gestureScale), hasPhysicalNotch: sportsUsesPhysicalNotchLayout)),
            y: gestureScale,
            anchor: .top
        )
        .animation(activityMotion, value: activityVisibility)
        .animation(activityMotion, value: activeAgentActivity.map { AgentMotionState(id: $0.id, state: $0.state) })
        .animation(activityMotion, value: activeSportsBanner?.id)
        .background(dragDetector)
        .preferredColorScheme(.dark)
        .tint(Color(nsColor: NSColor.resolvedAccent(theme: appTheme, customEnabled: useCustomAccentColor, customData: customAccentColorData)))
        .transaction { if !motionEnabled { $0.animation = nil; $0.disablesAnimations = true } }
        .environmentObject(vm)
        .task {
            computerConnect.updateNotchProtection(width: vm.notchSize.width, open: vm.notchState == .open)
            computerConnect.nowPlayingProvider = {
                let music=MusicManager.shared
                return (music.isPlayerIdle ? "" : music.songTitle,music.isPlayerIdle ? "" : music.artistName,music.isPlaying)
            }
            if sportsActivitiesEnabled { sportsManager.start() }
        }
        .onChange(of: sportsActivitiesEnabled) { _, _ in
            sportsManager.configurationChanged()
        }
        .onChange(of: coordinator.currentView) { previous, next in
            animateAirDropArrival = motionEnabled && previous == .live && next == .shelf && vm.notchState == .open
            vm.refreshOpenNotchSize()
        }
        .onChange(of: agentUsageEnabled) { _, _ in vm.refreshOpenNotchSize() }
        .onChange(of: weatherOnLiveTab) { _, _ in vm.refreshOpenNotchSize() }
        .onChange(of: vm.showsFullHomeDuringPlayback) { _, _ in vm.refreshOpenNotchSize() }
        .onChange(of: focusedHomeMusic) { _, _ in vm.refreshOpenNotchSize() }
        .onChange(of: wantsFocusedPlayer) { _, shows in
            vm.showsFullHomeDuringPlayback = false
            if shows {
                vm.isEditingHomeLayout = false
                vm.draggedHomeWidget = nil
            }
            vm.refreshOpenNotchSize()
        }
        .onChange(of: appTheme) { _, theme in
            vm.showsFullHomeDuringPlayback = false
            if theme == .glass {
                vm.isEditingHomeLayout = false
                vm.draggedHomeWidget = nil
            }
            vm.refreshOpenNotchSize()
        }
        .onChange(of: homeLayout) { _, _ in vm.refreshOpenNotchSize() }
        .onChange(of: hiddenHomeWidgets) { _, _ in vm.refreshOpenNotchSize() }
        .onChange(of: modes.session) { _, session in
            hoverTask?.cancel(); hoverTask = nil
            vm.isEditingHomeLayout = false; vm.draggedHomeWidget = nil
            if session?.mode.hidesPrivateContent == true {
                vm.isCameraExpanded = false
            }
        }
        .onChange(of: quickActions) { _, _ in vm.refreshOpenNotchSize() }
        .onChange(of: weatherEnabled) { _, _ in vm.refreshOpenNotchSize() }
        .onChange(of: vm.anyDropZoneTargeting) { _, isTargeted in
            anyDropDebounceTask?.cancel()

            if isTargeted {
                if vm.notchState == .closed {
                    coordinator.currentView = .shelf
                    doOpen()
                }
                return
            }

            anyDropDebounceTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled else { return }

                if vm.dropEvent {
                    vm.dropEvent = false
                    return
                }

                vm.dropEvent = false
                if !SharingStateManager.shared.preventNotchClose {
                    vm.close()
                }
            }
        }
        .onDisappear {
            // The lock-screen window replaces, rather than overlays, this tree.
            // Cancel pending hover/drop work when private Home content detaches.
            hoverTask?.cancel()
            anyDropDebounceTask?.cancel()
        }
    }

    @ViewBuilder
    func NotchLayout() -> some View {
        VStack(alignment: .leading) {
            VStack(alignment: .leading) {
                if coordinator.helloAnimationRunning {
                    Spacer()
                    HelloAnimation(onFinish: {
                        vm.closeHello()
                    }).frame(
                        width: getClosedNotchSize().width,
                        height: 80
                    )
                    .padding(.top, 40)
                    Spacer()
                } else {
                    if coordinator.expandingView.type == .battery && coordinator.expandingView.show
                        && vm.notchState == .closed && Defaults[.showPowerStatusNotifications]
                    {
                        batteryNotification()
                      } else if coordinator.sneakPeek.show && Defaults[.inlineHUD] && (coordinator.sneakPeek.type != .music) && (coordinator.sneakPeek.type != .battery) && vm.notchState == .closed {
                          InlineHUD(type: $coordinator.sneakPeek.type, value: $coordinator.sneakPeek.value, icon: $coordinator.sneakPeek.icon, hoverAnimation: $isHovering, gestureProgress: $gestureProgress)
                              .transition(.opacity)
                      } else if let event = upcomingCalendarActivity,
                                vm.notchState == .closed,
                                !vm.hideOnClosed {
                          CalendarLiveActivity(event: event)
                              .transition(.opacity)
                      } else if timerActivityIsVisible,
                                vm.notchState == .closed,
                                !vm.hideOnClosed {
                          TimerLiveActivity()
                              .transition(.opacity)
                      } else if privacyActivityIsVisible,
                                vm.notchState == .closed,
                                !vm.hideOnClosed {
                          PrivacyLiveActivity()
                              .transition(.opacity)
                      } else if let banner = visibleScoreBanner {
                          SportsScorePopdown(banner: banner)
                              .transition(.opacity)
                      } else if let game = activeSportsGame,
                                vm.notchState == .closed,
                                !vm.hideOnClosed {
                          if usesNotchlessIslandPresentation {
                              IslandScoreRow(game: game, height: floatingIslandHeight, motion: activityMotion)
                                  .transition(.opacity)
                          } else {
                              InlineScoreRow(game: game, gap: activityCenterSpace,
                                             height: vm.effectiveClosedNotchHeight, motion: activityMotion)
                                  .transition(.opacity)
                          }
                      } else if let activity = activeAgentActivity,
                                vm.notchState == .closed,
                                !vm.hideOnClosed,
                                hasMusicActivity {
                          ConcurrentLiveActivity(activity: activity)
                              .transition(agentActivityTransition)
                      } else if let activity = activeAgentActivity,
                                vm.notchState == .closed,
                                !vm.hideOnClosed {
                          AgentLiveActivity(activity: activity)
                              .transition(agentActivityTransition)
                      } else if (activeDownload != nil || activityVisibility.completedDownload),
                                vm.notchState == .closed, !vm.hideOnClosed {
                          DownloadLiveActivity(download: activeDownload, completedName: downloadWatcher.recentlyCompletedName)
                              .transition(.opacity)
                      } else if let weather = activeWeatherAlert,
                                vm.notchState == .closed,
                                !vm.hideOnClosed {
                          WeatherAlertLiveActivity(weather: weather)
                              .transition(.opacity)
                      } else if let airPodsActivity, vm.notchState == .closed, !vm.hideOnClosed {
                          AirPodsLiveActivity(airPodsActivity)
                              .transition(.opacity)
                      } else if vm.notchState == .closed && hasMusicActivity {
                          MusicLiveActivity()
                              .frame(alignment: .center)
                              .transition(.opacity)
                      } else if computerConnectActivityVisible && vm.notchState == .closed {
                          HStack(spacing: 4) {
                              Image(systemName: "desktopcomputer")
                                  .font(.system(size: 13, weight: .semibold))
                                  .frame(width: activitySymbolSize)
                              Color.clear.frame(width: activityCenterSpace)
                              Image(systemName: "link")
                                  .font(.system(size: 12, weight: .medium))
                                  .frame(width: activitySymbolSize)
                          }
                          .foregroundStyle(.green)
                          .frame(height: usesNotchlessIslandPresentation ? floatingIslandHeight : vm.effectiveClosedNotchHeight)
                          .transition(.opacity)
                          .accessibilityElement(children: .ignore)
                          .accessibilityLabel("Computer Connect connected")
                      } else if !coordinator.expandingView.show && vm.notchState == .closed && (!musicManager.isPlaying && musicManager.isPlayerIdle) && Defaults[.showNotHumanFace] && !vm.hideOnClosed  {
                          NotchscapeFaceAnimation()
                       } else if vm.notchState == .open && showsFocusedPlayer {
                           Color.clear.frame(height: max(8, vm.effectiveClosedNotchHeight))
                               .accessibilityHidden(true)
                       } else if vm.notchState == .open {
                           NotchscapeHeader()
                               // Glass extends beyond its label's bounds. All
                               // expanded controls need the same safe top inset,
                               // including beside a physical notch. Closed island
                               // and hardware-notch geometry remain untouched.
                               .frame(height: CGFloat(NotchHeaderLayoutPolicy.rowHeight(
                                   closedHeight: Double(vm.effectiveClosedNotchHeight),
                                   hasPhysicalNotch: sportsUsesPhysicalNotchLayout)))
                               .padding(.top, NotchHeaderMetrics.topInset + vm.headerClearance)
                               .opacity(gestureProgress != 0 ? 1.0 - min(abs(gestureProgress) * 0.1, 0.3) : 1.0)
                       } else {
                           Rectangle().fill(.clear).frame(width: vm.closedNotchSize.width - 20, height: vm.effectiveClosedNotchHeight)
                       }

                      if coordinator.sneakPeek.show {
                          if (coordinator.sneakPeek.type != .music) && (coordinator.sneakPeek.type != .battery) && !Defaults[.inlineHUD] && vm.notchState == .closed {
                              SystemEventIndicatorModifier(
                                  eventType: $coordinator.sneakPeek.type,
                                  value: $coordinator.sneakPeek.value,
                                  icon: $coordinator.sneakPeek.icon,
                                  sendEventBack: { newVal in
                                      switch coordinator.sneakPeek.type {
                                      case .volume:
                                          VolumeManager.shared.setAbsolute(Float32(newVal))
                                      case .brightness:
                                          BrightnessManager.shared.setAbsolute(value: Float32(newVal))
                                      default:
                                          break
                                      }
                                  }
                              )
                              .padding(.bottom, 10)
                              .padding(.leading, 4)
                              .padding(.trailing, 8)
                          }
                          // Old sneak peek music
                          else if coordinator.sneakPeek.type == .music && modeAllows(.music) {
                              if vm.notchState == .closed && !vm.hideOnClosed && Defaults[.sneakPeekStyles] == .standard {
                                  HStack(alignment: .center) {
                                      Image(systemName: "music.note")
                                      GeometryReader { geo in
                                          MarqueeText(.constant(musicManager.songTitle + " - " + musicManager.artistName),  textColor: Defaults[.playerColorTinting] ? Color(nsColor: musicManager.avgColor).ensureMinimumBrightness(factor: 0.6) : .gray, minDuration: 1, frameWidth: geo.size.width)
                                      }
                                  }
                                  .foregroundStyle(.gray)
                                  .padding(.bottom, 10)
                              }
                          }
                      }
                  }
              }
              .conditionalModifier((coordinator.sneakPeek.show && (coordinator.sneakPeek.type == .music) && vm.notchState == .closed && !vm.hideOnClosed && Defaults[.sneakPeekStyles] == .standard) || (coordinator.sneakPeek.show && (coordinator.sneakPeek.type != .music) && (vm.notchState == .closed))) { view in
                  view
                      .fixedSize()
              }
              .layoutPriority(vm.notchState == .open && (coordinator.currentView == .computerConnect || coordinator.currentView == .homeAssistant) ? 1 : 0)
              .zIndex(2)
            if vm.notchState == .open {
                ZStack(alignment: .top) {
                    if modes.active?.hidesPrivateContent == true {
                        PresentationModePlaceholder()
                    } else {
                        Group {
                            switch coordinator.currentView {
                            case .home:
                                NotchHomeView(albumArtNamespace: albumArtNamespace, showsFocusedPlayer: showsFocusedPlayer, layout: homeLayout)
                            case .live:
                                LiveDashboardView()
                            case .shelf:
                                ShelfView(animateAirDropArrival: animateAirDropArrival)
                            case .system:
                                SystemDashboardView()
                            case .tools:
                                ProductivityHubView()
                            case .computerConnect:
                                ComputerConnectNotchView()
                            case .homeAssistant:
                                HomeAssistantNotchView()
                            case .wallpapers:
                                WallpaperBrowserView()
                            }
                        }
                        .id(coordinator.currentView)
                        .transition(motionEnabled ? .asymmetric(
                            insertion: .offset(y: 4).combined(with: .opacity),
                            removal: .opacity
                        ) : .identity)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .animation(motionEnabled ? NotchscapeMotion.navigation : nil, value: coordinator.currentView)
                .transaction {
                    if modes.active?.hidesPrivateContent == true {
                        $0.animation = nil
                        $0.disablesAnimations = true
                    }
                }
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .scale(scale: 0.985, anchor: .top)),
                    removal: .opacity
                ))
                .zIndex(1)
                .allowsHitTesting(vm.notchState == .open)
                .opacity(gestureProgress != 0 ? 1.0 - min(abs(gestureProgress) * 0.1, 0.3) : 1.0)
            }
        }
        .onDrop(of: [.fileURL, .url, .utf8PlainText, .plainText, .data], delegate: GeneralDropTargetDelegate(isTargeted: $vm.generalDropTargeting))
    }

    private var batteryNotificationPresentation: BatteryNotificationPresentation {
        .resolve(lowAlert: batteryModel.statusText == BatteryAlertKind.low20.title,
                 criticalAlert: batteryModel.statusText == BatteryAlertKind.low10.title,
                 pluggedIn: batteryModel.isPluggedIn, charging: batteryModel.isCharging,
                 fullyCharged: batteryModel.isFullyCharged)
    }

    private var batteryNotificationLanes: BatteryNotificationLanes? {
        let screen = vm.screenUUID.flatMap { NSScreen.screen(withUUID: $0) } ?? NSScreen.main
        guard let screen, let geometry = NSScreenDisplayGeometryAdapter.snapshot(for: screen),
              geometry.usesLegacyNotchLayout else { return nil }
        let gap = geometry.reportedTopGap
        return BatteryNotificationLayoutPolicy.compactLanes(
            presentation: batteryNotificationPresentation, level: Double(batteryModel.levelBattery),
            physicalNotchWidth: gap?.width ?? Double(vm.closedNotchSize.width),
            centerOffset: gap?.centerOffset ?? 0)
    }

    private func batteryNotification() -> some View {
        let lanes = batteryNotificationLanes
        return BatteryNotificationView(
            statusText: batteryModel.statusText,
            closedNotchWidth: vm.closedNotchSize.width,
            height: vm.effectiveClosedNotchHeight,
            physicalLanes: lanes,
            presentation: batteryNotificationPresentation,
            level: Double(batteryModel.levelBattery)
        ) {
            NotchscapeBatteryView(
                batteryWidth: 30,
                isCharging: batteryModel.isCharging,
                isInLowPowerMode: batteryModel.isInLowPowerMode,
                isPluggedIn: batteryModel.isPluggedIn,
                levelBattery: batteryModel.levelBattery,
                isForNotification: true,
                notificationPercentageOnly: lanes != nil,
                notificationStatusText: lanes != nil ? batteryModel.statusText : nil
            )
        }
    }

    @ViewBuilder
    func ConcurrentLiveActivity(activity: AgentActivity) -> some View {
        switch liveActivityPriority {
        case .combined:
            DualActivitySwitcher(activity: activity)
        case .musicOnly:
            MusicLiveActivity()
        case .agentOnly:
            AgentLiveActivity(activity: activity)
        }
    }

    @ViewBuilder
    func DualActivitySwitcher(activity: AgentActivity) -> some View {
        Group {
            switch closedActivityPage {
            case .combined:
                CombinedLiveActivity(activity: activity)
            case .music:
                MusicLiveActivity()
            case .agent:
                AgentLiveActivity(activity: activity)
            }
        }
        .id(closedActivityPage)
        .transition(.asymmetric(
            insertion: .move(edge: .trailing).combined(with: .opacity),
            removal: .move(edge: .leading).combined(with: .opacity)
        ))
        .contentShape(Rectangle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 18)
                .onEnded { value in
                    guard abs(value.translation.width) > abs(value.translation.height),
                          abs(value.translation.width) > 24 else { return }

                    let pages = ClosedActivityPage.allCases
                    guard let currentIndex = pages.firstIndex(of: closedActivityPage) else { return }
                    let delta = value.translation.width < 0 ? 1 : -1
                    let nextIndex = (currentIndex + delta + pages.count) % pages.count
                    withAnimation(motionEnabled ? NotchscapeMotion.selection : nil) {
                        closedActivityPage = pages[nextIndex]
                    }
                }
        )
        .accessibilityHint("Swipe left or right to switch between combined, music, and agent activity")
    }

    @ViewBuilder
    func CombinedLiveActivity(activity: AgentActivity) -> some View {
        let side = max(0, vm.effectiveClosedNotchHeight - 12)

        HStack(spacing: 8) {
            Image(nsImage: musicManager.albumArt)
                .resizable()
                .scaledToFill()
                .clipShape(RoundedRectangle(
                    cornerRadius: MusicPlayerImageSizes.cornerRadiusInset.closed,
                    style: .continuous
                ))
                .frame(width: side, height: side)
                .shadow(color: Color(nsColor: musicManager.avgColor).opacity(0.35), radius: 5)
                .accessibilityLabel("Music: \(musicManager.songTitle) by \(musicManager.artistName)")
                .frame(
                    width: agentDetailExpanded ? closedActivityDetailWidth : side,
                    alignment: .trailing
                )

            Rectangle()
                .fill(.black)
                .frame(width: vm.closedNotchSize.width - cornerRadiusInsets.closed.top)

            AgentActivityBadge(activity: activity, providerSymbol: true)
                .frame(
                    width: agentDetailExpanded ? closedActivityDetailWidth : nil,
                    alignment: .leading
                )
        }
        .frame(height: vm.effectiveClosedNotchHeight, alignment: .center)
    }

    @ViewBuilder
    func AgentActivityBadge(activity: AgentActivity, providerSymbol: Bool) -> some View {
        let isClaude = activity.provider.localizedCaseInsensitiveContains("claude")
        let side = max(0, vm.effectiveClosedNotchHeight - 12)
        let symbolOverride = activity.state == .working && !providerSymbol
            ? "waveform.path"
            : nil

        Button {
            withAnimation(motionEnabled ? NotchscapeMotion.activity : nil) {
                agentDetailExpanded.toggle()
            }
        } label: {
            HStack(spacing: 7) {
                AgentProviderMark(
                    provider: activity.provider,
                    state: activity.state,
                    size: side,
                    symbolOverride: symbolOverride
                )

                if agentDetailExpanded {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(activity.title)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(activity.detail)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .frame(width: 112, alignment: .leading)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .padding(.trailing, agentDetailExpanded ? 7 : 0)
            .liquidGlassCapsule()
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(activity.title), \(activity.provider), \(activity.state.label), \(activity.detail)")
        .accessibilityHint("Click to show or hide agent details")
        .contextMenu {
            Button("Open \(activity.provider)") {
                let bundleID = isClaude ? "com.anthropic.claudefordesktop" : "com.openai.codex"
                if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
                    NSWorkspace.shared.open(appURL)
                }
            }
            Divider()
            ForEach(LiveActivityPriority.allCases) { priority in
                Button(priority.title) { Defaults[.liveActivityPriority] = priority }
            }
        }
    }

    private var compactActivityLayout: CompactActivityLayout {
        let kind: CompactActivityLayout.Kind
        if upcomingCalendarActivity != nil { kind = .calendar }
        else if timerActivityIsVisible { kind = .timer }
        else if activeDownload != nil || activityVisibility.completedDownload { kind = .download }
        else if activeWeatherAlert != nil { kind = .weather }
        else { kind = .airPods }
        return CompactActivityLayout(kind: kind, gap: cameraGap,
                                     height: usesNotchlessIslandPresentation ? floatingIslandHeight : vm.effectiveClosedNotchHeight)
    }

    private func CalendarLiveActivity(event: EventModel) -> some View {
        let destination = event.meetingURL ?? event.calendarAppURL()
        let icon = event.type.isReminder ? "checklist" : "calendar"
        return Button {
            if let destination { NSWorkspace.shared.open(destination) }
        } label: {
            CompactActivityRow(layout: compactActivityLayout, symbol: icon, tint: .white,
                               title: event.title, detail: Text(event.start, style: .time))
        }
        .buttonStyle(.plain)
        .disabled(destination == nil)
        .help(event.meetingURL == nil ? event.title : "Join \(event.title)")
    }

    private func AirPodsLiveActivity(_ activity: AudioRoutingManager.AirPodsActivity) -> some View {
        let device = audioDevices.devices.filter { $0.connected && $0.name == activity.name }
        let battery = device.count == 1 ? device.first?.battery : nil
        return Button {
            if let url = URL(string: "x-apple.systempreferences:com.apple.Sound-Settings.extension") {
                NSWorkspace.shared.open(url)
            }
        } label: {
            CompactActivityRow(layout: compactActivityLayout, symbol: activity.symbol, tint: .white,
                               title: "AirPods", detail: Text(battery.map { "\($0)%" } ?? "Connected"))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(battery.map { "\(activity.name) connected, \($0) percent battery" } ?? "\(activity.name) connected")
        .help("Open Sound Settings")
    }

    private func TimerLiveActivity() -> some View {
        let finished = notchTimer.justFinished
        let time = finished ? "Done" : timerText(notchTimer.remainingSeconds)
        return Button { notchTimer.cancel() } label: {
            CompactActivityRow(layout: compactActivityLayout, symbol: finished ? "checkmark.circle.fill" : "timer",
                               tint: finished ? .green : .orange, title: notchTimer.label == "Focus timer" ? "Focus" : "Timer",
                               detail: Text(time),
                               numericValue: finished ? nil : time,
                               countsDown: true, motion: activityMotion,
                               fraction: finished ? nil : notchTimer.fractionRemaining)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(notchTimer.label), \(time)")
        .help(finished ? "Dismiss timer" : "Cancel \(notchTimer.label)")
    }

    private func timerText(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    private var activityCenterSpace: CGFloat {
        let measuredGap = cameraGap
        if measuredGap > 0 { return measuredGap }
        return usesNotchlessIslandPresentation ? 0 : vm.closedNotchSize.width
    }

    private var activitySymbolSize: CGFloat {
        min(24, max(16, vm.effectiveClosedNotchHeight - 12))
    }

    private var privacyActivityWidth: CGFloat {
        activityCenterSpace + 2 * (activitySymbolSize + 4)
    }

    @ViewBuilder
    func PrivacyLiveActivity() -> some View {
        let side = activitySymbolSize
        let camera = privacyMonitor.cameraInUse
        let both = camera && privacyMonitor.microphoneInUse
        let color: Color = camera ? .green : .orange
        HStack(spacing: 4) {
            ZStack {
                Image(systemName: both ? "video.badge.waveform.fill" : camera ? "video.fill" : "mic.fill")
                    .font(.system(size: max(10, side * 0.55), weight: .semibold)).foregroundStyle(color)
            }
            .frame(width: side, height: side)
            Color.clear.frame(width: activityCenterSpace)
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
                .frame(width: side, height: side)
        }
        .frame(height: usesNotchlessIslandPresentation ? floatingIslandHeight : vm.effectiveClosedNotchHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(both ? "Camera and microphone active" : camera ? "Camera active" : "Microphone active")
    }

    @ViewBuilder
    private func DownloadLiveActivity(download: DownloadFile?, completedName: String?) -> some View {
        if let download {
            let count = downloadWatcher.downloadFiles.count
            let title = count > 1 ? "\(count) files" : CompactActivityRow.fileLabel(download.name)
            let size = count > 1
                ? ByteCountFormatter.string(fromByteCount: downloadWatcher.downloadFiles.reduce(0) { $0 + $1.size }, countStyle: .file)
                : download.formattedSize
            Button { downloadWatcher.reveal(download) } label: {
                CompactActivityRow(layout: compactActivityLayout, symbol: "arrow.down.to.line",
                                   tint: .blue, title: title, detail: Text(size),
                                   numericValue: size, motion: activityMotion)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Downloading \(count > 1 ? title : download.name), \(size)")
            .help("Show \(download.name) in Finder")
        } else if let completedName {
            CompactActivityRow(layout: compactActivityLayout, symbol: "checkmark.circle.fill",
                               tint: .green, title: CompactActivityRow.fileLabel(completedName), detail: Text("Saved"))
                .accessibilityLabel("Saved \(completedName)")
                .help(completedName)
        }
    }

    private func WeatherAlertLiveActivity(weather: WeatherSnapshot) -> some View {
        CompactActivityRow(layout: compactActivityLayout, symbol: weather.symbol, tint: .yellow,
                           title: weather.compactCondition, detail: Text("\(weather.temperature, specifier: "%.0f")°"))
            .accessibilityLabel("Weather alert, \(weather.condition), \(weather.temperature, specifier: "%.0f")°")
            .help(weather.condition)
    }

    @ViewBuilder
    func NotchscapeFaceAnimation() -> some View {
        HStack {
            HStack {
                Rectangle()
                    .fill(.clear)
                    .frame(
                        width: max(0, vm.effectiveClosedNotchHeight - 12),
                        height: max(0, vm.effectiveClosedNotchHeight - 12)
                    )
                Rectangle()
                    .fill(.black)
                    .frame(width: vm.closedNotchSize.width - 20)
                MinimalFaceFeatures()
            }
        }.frame(
            height: vm.effectiveClosedNotchHeight,
            alignment: .center
        )
    }

    @ViewBuilder
    func MusicLiveActivity() -> some View {
        HStack {
            Image(nsImage: musicManager.albumArt)
                .resizable()
                .clipped()
                .clipShape(
                    RoundedRectangle(
                        cornerRadius: MusicPlayerImageSizes.cornerRadiusInset.closed)
                )
                .matchedGeometryEffect(id: "albumArt", in: albumArtNamespace)
                .frame(
                    width: max(0, vm.effectiveClosedNotchHeight - 12),
                    height: max(0, vm.effectiveClosedNotchHeight - 12)
                )

            Rectangle()
                .fill(.black)
                .overlay(
                    HStack(alignment: .top) {
                        if coordinator.expandingView.show
                            && coordinator.expandingView.type == .music
                        {
                            MarqueeText(
                                .constant(musicManager.songTitle),
                                textColor: Defaults[.coloredSpectrogram]
                                    ? Color(nsColor: musicManager.avgColor) : Color.gray,
                                minDuration: 0.4,
                                frameWidth: 100
                            )
                            .opacity(
                                (coordinator.expandingView.show
                                    && Defaults[.sneakPeekStyles] == .inline)
                                    ? 1 : 0
                            )
                            Spacer(minLength: vm.closedNotchSize.width)
                            // Song Artist
                            Text(musicManager.artistName)
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .foregroundStyle(
                                    Defaults[.coloredSpectrogram]
                                        ? Color(nsColor: musicManager.avgColor)
                                        : Color.gray
                                )
                                .opacity(
                                    (coordinator.expandingView.show
                                        && coordinator.expandingView.type == .music
                                        && Defaults[.sneakPeekStyles] == .inline)
                                        ? 1 : 0
                                )
                        }
                    }
                )
                .frame(
                    width: (coordinator.expandingView.show
                        && coordinator.expandingView.type == .music
                        && Defaults[.sneakPeekStyles] == .inline)
                        ? 380
                        : vm.closedNotchSize.width
                            + -cornerRadiusInsets.closed.top
                )

            HStack {
                if performance.suppressAnimations {
                    Image(systemName: "waveform").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                        .frame(width: 50)
                } else if useMusicVisualizer {
                    Rectangle()
                        .fill(
                            Defaults[.coloredSpectrogram]
                                ? Color(nsColor: musicManager.avgColor).gradient
                                : Color.gray.gradient
                        )
                        .frame(width: 50, alignment: .center)
                        .matchedGeometryEffect(id: "spectrum", in: albumArtNamespace)
                        .mask {
                            AudioSpectrumView(isPlaying: $musicManager.isPlaying)
                                .frame(width: 16, height: 12)
                        }
                } else {
                    LottieAnimationContainer()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(
                width: max(
                    0,
                    vm.effectiveClosedNotchHeight - 12
                        + gestureProgress / 2
                ),
                height: max(
                    0,
                    vm.effectiveClosedNotchHeight - 12
                ),
                alignment: .center
            )
        }
        .frame(
            height: vm.effectiveClosedNotchHeight,
            alignment: .center
        )
    }

    @ViewBuilder
    func AgentLiveActivity(activity: AgentActivity) -> some View {
        let side = max(0, vm.effectiveClosedNotchHeight - 12)
        let isTerminal = activity.state == .completed || activity.state == .usageLimited

        HStack(spacing: 8) {
            AgentProviderMark(provider: activity.provider, state: activity.state, size: side)
            .frame(
                width: isTerminal ? side : (agentDetailExpanded ? closedActivityDetailWidth : side),
                alignment: .trailing
            )
            .transition(.scale(scale: 0.65).combined(with: .opacity))

            Rectangle()
                .fill(.black)
                .frame(width: vm.closedNotchSize.width - cornerRadiusInsets.closed.top)

            if isTerminal {
                // Completion and quota alerts intentionally pop on one side only.
                Color.clear.frame(width: side, height: side)
            } else {
                AgentActivityBadge(activity: activity, providerSymbol: false)
                    .frame(
                        width: agentDetailExpanded ? closedActivityDetailWidth : nil,
                        alignment: .leading
                    )
            }
        }
        .frame(height: vm.effectiveClosedNotchHeight, alignment: .center)
        .animation(activityMotion, value: activity.state)
    }

    @ViewBuilder
    var dragDetector: some View {
        if Defaults[.boringShelf] && vm.notchState == .closed {
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        .onDrop(of: [.fileURL, .url, .utf8PlainText, .plainText, .data], isTargeted: $vm.dragDetectorTargeting) { providers in
            vm.dropEvent = true
            ShelfStateViewModel.shared.load(providers)
            return true
        }
        } else {
            EmptyView()
        }
    }

    private func doOpen() {
        guard vm.notchState == .closed else { return }
        vm.open()
    }

    // MARK: - Hover Management

    private func handleHover(_ hovering: Bool) {
        if !hovering && vm.isEditingHomeLayout {
            hoverTask?.cancel(); isHovering = false
            return
        }
        if coordinator.firstLaunch { return }
        hoverTask?.cancel()
        
        if hovering {
            withAnimation(settleMotion) {
                isHovering = true
            }
            
            if vm.notchState == .closed && Defaults[.enableHaptics] {
                haptics.toggle()
            }
            
            guard vm.notchState == .closed,
                  !coordinator.sneakPeek.show,
                  WorkspaceModePolicy.hover(base: Defaults[.openNotchOnHover], mode: modes.active) else { return }
            
            hoverTask = Task {
                try? await Task.sleep(for: .seconds(Defaults[.minimumHoverDuration]))
                guard !Task.isCancelled else { return }
                
                await MainActor.run {
                    guard self.vm.notchState == .closed,
                          self.isHovering,
                          !self.coordinator.sneakPeek.show,
                          WorkspaceModePolicy.hover(base: Defaults[.openNotchOnHover], mode: self.modes.active) else { return }
                    
                    self.doOpen()
                }
            }
        } else {
            hoverTask = Task {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled else { return }
                
                await MainActor.run {
                    withAnimation(settleMotion) {
                        self.isHovering = false
                    }
                    
                    if self.vm.notchState == .open && !self.vm.menuBarRevealed && !self.vm.isMenuBarTransitioning
                        && !self.vm.isMouseHovering() && !self.vm.isBatteryPopoverActive && !SharingStateManager.shared.preventNotchClose {
                        self.vm.close()
                    }
                }
            }
        }
    }

    // MARK: - Gesture Handling

    private func handleDownGesture(translation: CGFloat, phase: NSEvent.Phase) {
        guard vm.notchState == .closed else { return }
        let threshold = Defaults[.gestureSensitivity]
        if phase != .cancelled && translation > threshold {
            if Defaults[.enableHaptics] { haptics.toggle() }
            withAnimation(surfaceMotion) { gestureProgress = .zero }
            doOpen()
        } else {
            updateGestureProgress(translation: translation, threshold: threshold, closing: false, phase: phase)
        }
    }

    private func handleUpGesture(translation: CGFloat, phase: NSEvent.Phase) {
        guard vm.notchState == .open && !vm.isHoveringCalendar else { return }
        let threshold = Defaults[.gestureSensitivity]
        if phase != .cancelled && translation > threshold && !SharingStateManager.shared.preventNotchClose {
            hoverTask?.cancel()
            withAnimation(surfaceMotion) {
                isHovering = false
                gestureProgress = .zero
            }
            vm.close()
            if Defaults[.enableHaptics] { haptics.toggle() }
        } else {
            updateGestureProgress(translation: translation, threshold: threshold, closing: true, phase: phase)
        }
    }

    private func updateGestureProgress(translation: CGFloat, threshold: CGFloat, closing: Bool, phase: NSEvent.Phase) {
        if phase == .ended || phase == .cancelled {
            withAnimation(settleMotion) { gestureProgress = .zero }
        } else if motionEnabled {
            gestureProgress = CGFloat(NotchGestureLayoutPolicy.progress(
                translation: Double(translation), threshold: Double(threshold), closing: closing))
        }
    }

}

struct FullScreenDropDelegate: DropDelegate {
    @Binding var isTargeted: Bool
    let onDrop: () -> Void

    func dropEntered(info _: DropInfo) {
        isTargeted = true
    }

    func dropExited(info _: DropInfo) {
        isTargeted = false
    }

    func performDrop(info _: DropInfo) -> Bool {
        isTargeted = false
        onDrop()
        return true
    }

}

/// Intentionally has no access to calendars, media metadata, Shelf, account,
/// location or AI managers. Never insert the ordinary menu beneath this view.
struct LockedNotchHomeView: View {
    let closedSize: CGSize
    let hasPhysicalNotch: Bool
    let usesIsland: Bool
    var endPreview: (() -> Void)? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false
    @State private var hoverTask: Task<Void, Never>?
    @ObservedObject private var faceActivity = FaceUnlockActivityCenter.shared

    private var height: CGFloat { max(usesIsland ? 18 : 22, closedSize.height) }
    private var width: CGFloat { closedSize.width }
    private var faceActivityVisible: Bool { endPreview == nil && faceActivity.isVisible }
    private var compactWidth: CGFloat { faceActivityVisible && hasPhysicalNotch ? width + 68 : width }
    private var faceSymbol: String {
        switch faceActivity.phase {
        case .hidden: "lock.fill"
        case .scanning: faceActivity.symbol
        case .recognized: "checkmark"
        case .unavailable: "lock.fill"
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            if expanded {
                Spacer(minLength: hasPhysicalNotch ? height + 10 : 18)
                Image(systemName: faceActivityVisible ? faceSymbol : "lock.fill")
                    .font(.system(size: 24, weight: .medium))
                    .accessibilityLabel("Mac locked. Unlock your Mac to see Home.")
                if faceActivityVisible && faceActivity.expandedGuidance {
                    Text(faceActivity.message).font(.callout).multilineTextAlignment(.center)
                        .padding(.horizontal, 18)
                }
                if endPreview == nil && faceActivity.canRetry {
                    Button("Try Face Unlock") { faceActivity.retry?() }
                        .buttonStyle(.bordered).controlSize(.small)
                }
                if let endPreview {
                    Button("End Preview", action: endPreview)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
                Spacer(minLength: 14)
            } else {
                // Plain unless an explicitly authorized face session has a
                // transient status. The measured camera lane stays empty.
                if faceActivityVisible {
                    HStack(spacing: 0) {
                        Image(systemName: faceSymbol)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(faceActivity.phase == .recognized ? Color.green : Color.white)
                            .frame(width: hasPhysicalNotch ? 34 : width)
                            .accessibilityLabel(faceActivity.message)
                        if hasPhysicalNotch {
                            Color.clear.frame(width: width).accessibilityHidden(true)
                            Color.clear.frame(width: 34).accessibilityHidden(true)
                        }
                    }
                } else { Color.clear.accessibilityHidden(true) }
            }
        }
        .foregroundStyle(.white)
        .frame(width: expanded ? max(320, width) : compactWidth,
               height: expanded ? (hasPhysicalNotch ? height + 156 : 176) : height)
        .background(.black)
        .conditionalModifier(usesIsland) { view in
            view.clipShape(RoundedRectangle(cornerRadius: expanded ? 28 : height / 2, style: .continuous))
                .offset(y: 3)
        }
        .conditionalModifier(!usesIsland) { view in
            view.clipShape(NotchShape(topCornerRadius: 8, bottomCornerRadius: expanded ? 28 : 16))
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Locked Home menu")
        .accessibilityAction(named: "Open menu") { expanded = true }
        .onTapGesture { expanded.toggle() }
        .onHover { hovering in
            hoverTask?.cancel()
            guard hovering else {
                if !(faceActivityVisible && faceActivity.expandedGuidance) { expanded = false }
                return
            }
            guard Defaults[.openNotchOnHover] else { return }
            hoverTask = Task { @MainActor in
                do { try await Task.sleep(for: .seconds(Defaults[.minimumHoverDuration])) }
                catch { return }
                expanded = true
            }
        }
        .animation(reduceMotion ? nil : NotchscapeMotion.surface(open: expanded), value: expanded)
        .animation(reduceMotion ? nil : NotchscapeMotion.selection, value: faceActivity.phase)
        .onChange(of: faceActivity.phase) { _, phase in
            if endPreview == nil, faceActivity.expandedGuidance, phase == .scanning { expanded = true }
            if phase == .hidden { expanded = false }
        }
        .onAppear {
            if endPreview == nil, faceActivity.expandedGuidance, faceActivity.phase == .scanning { expanded = true }
        }
        .frame(maxWidth: windowSize.width, maxHeight: windowSize.height, alignment: .top)
        .preferredColorScheme(.dark)
        .onDisappear { hoverTask?.cancel() }
    }
}

struct GeneralDropTargetDelegate: DropDelegate {
    @Binding var isTargeted: Bool

    func dropEntered(info: DropInfo) {
        isTargeted = true
    }

    func dropExited(info: DropInfo) {
        isTargeted = false
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        return DropProposal(operation: .cancel)
    }

    func performDrop(info: DropInfo) -> Bool {
        return false
    }
}

#Preview {
    let vm = NotchscapeViewModel()
    vm.open()
    return ContentView()
        .environmentObject(vm)
        .frame(width: vm.notchSize.width, height: vm.notchSize.height)
}

/// Equal wings keep the camera centered. On an island the two labels share one row.
struct CompactActivityRow: View {
    let layout: CompactActivityLayout
    let symbol: String
    let tint: Color
    let title: String
    let detail: Text
    var numericValue: String?
    var countsDown = false
    var motion: Animation?
    var fraction: Double?

    // Keep the compact state legible even when the filename is very long.
    static func fileLabel(_ name: String) -> String {
        let ext = (name as NSString).pathExtension
        guard (1...5).contains(ext.count), ext.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else {
            return "File"
        }
        return ext.uppercased()
    }

    @Environment(\.colorSchemeContrast) private var contrast

    private var compact: Bool { layout.height < 23 }
    private var iconSize: CGFloat { compact ? 13 : 17 }

    @ViewBuilder private var glyph: some View {
        if let fraction {
            ZStack {
                Circle().stroke(tint.opacity(contrast == .increased ? 0.55 : 0.28), lineWidth: 2)
                Circle().trim(from: 0, to: fraction)
                    .stroke(tint, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(motion, value: fraction)
            }
            .frame(width: iconSize - 2, height: iconSize - 2)
        } else {
            Image(systemName: symbol)
                .symbolRenderingMode(.monochrome)
                .font(.system(size: iconSize - 1, weight: .semibold))
                .foregroundStyle(tint)
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 4) {
                if layout.gap == 0 { glyph.frame(width: iconSize).accessibilityHidden(true) }
                Text(title)
                    .font(compact ? .caption.weight(.medium) : .callout.weight(.medium))
                    .foregroundStyle(contrast == .increased ? Color.white : .white.opacity(0.88))
                if layout.gap > 0 { glyph.frame(width: iconSize).accessibilityHidden(true) }
            }
            .padding(.trailing, layout.gap > 0 ? 5 : 4)
            .frame(maxWidth: .infinity, alignment: layout.gap > 0 ? .trailing : .leading)
            if layout.gap > 0 { Color.clear.frame(width: layout.gap) }
            detail
                .font(.system(compact ? .caption : .body, design: .rounded, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(.white)
                .contentTransition(numericValue == nil || motion == nil ? .identity : .numericText(countsDown: countsDown))
                .animation(motion, value: numericValue)
                .padding(.leading, layout.gap > 0 ? 5 : 4)
                .frame(width: layout.detailWidth,
                       alignment: layout.gap > 0 ? .leading : .trailing)
        }
        .lineLimit(1)
        .minimumScaleFactor(compact ? 0.92 : 0.88)
        .frame(width: layout.width, height: layout.height)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

// The outer notch supplies the background and the menu-bar clipping shape.
// A score update can expand that shape without drawing a second floating pill.
private struct SportsTeamLogo: View {
    let team: SportsTeam
    let size: CGFloat

    var body: some View {
        AsyncImage(url: team.logoURL) { phase in
            if case .success(let image) = phase {
                image.resizable().interpolation(.high).scaledToFit()
            } else {
                Text(String(team.abbreviation.prefix(1)))
                    .font(.system(size: max(10, size * 0.48), weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: size, height: size)
                    .background(.white.opacity(0.16), in: Circle())
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct InlineScoreRow: View {
    static let wing: CGFloat = 60
    let game: SportsGame
    let gap: CGFloat
    let height: CGFloat
    let motion: Animation?

    var body: some View {
        let side = min(22, max(14, height - 8))
        HStack(spacing: 0) {
            HStack(spacing: 4) {
                SportsTeamLogo(team: game.away, size: side)
                score(game.away)
            }
            .padding(.trailing, 5)
            .frame(width: Self.wing, alignment: .trailing)

            Color.clear.frame(width: gap)

            HStack(spacing: 4) {
                score(game.home)
                SportsTeamLogo(team: game.home, size: side)
            }
            .padding(.leading, 5)
            .frame(width: Self.wing, alignment: .leading)
        }
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(game.away.name) \(game.away.score), \(game.home.name) \(game.home.score), \(game.statusText)")
    }

    private func score(_ team: SportsTeam) -> some View {
        Text(game.displayScore(for: team))
            .font(.system(.body, design: .rounded, weight: .semibold).monospacedDigit())
            .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.9)
            .contentTransition(motion == nil ? .identity : .numericText())
            .animation(motion, value: team.score)
    }
}

/// Only advertise an action to the pointer and VoiceOver when this game has a destination.
private struct ScoreDestination<Content: View>: View {
    let url: URL?
    @ViewBuilder let content: Content

    var body: some View {
        if let url {
            Button { NSWorkspace.shared.open(url) } label: { content }
                .buttonStyle(.plain)
        } else {
            content.accessibilityElement(children: .ignore)
        }
    }
}

struct IslandScoreRow: View {
    static let width: CGFloat = 182
    let game: SportsGame
    let height: CGFloat
    let motion: Animation?

    var body: some View {
        ScoreDestination(url: game.gameURL) {
            HStack(spacing: 4) {
                teamLane(game.away, home: false)
                ViewThatFits(in: .horizontal) {
                    Text(game.statusText).fixedSize()
                    Text(game.isLive ? "Live" : game.isFinal ? "Final" : "Next")
                }
                .font(.caption2.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
                .lineLimit(1)
                .frame(width: 36)
                teamLane(game.home, home: true)
            }
            .frame(width: Self.width, height: height)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("\(game.league.title), \(game.away.name) \(game.away.score), \(game.home.name) \(game.home.score), \(game.statusText)")
        .help("\(game.scoreSummary) · \(game.statusText)")
    }

    private func teamLane(_ team: SportsTeam, home: Bool) -> some View {
        let logo = SportsTeamLogo(team: team, size: min(18, max(12, height - 4)))
        let score = Text(game.displayScore(for: team))
            .font(.system(.callout, design: .rounded, weight: .bold).monospacedDigit())
            .foregroundStyle(.white)
            .contentTransition(motion == nil ? .identity : .numericText())
            .animation(motion, value: team.score)
            .fixedSize()
        return HStack(spacing: 3) {
            if home { score } else { logo }
            Text(team.abbreviation).font(.caption2.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
                .lineLimit(1).minimumScaleFactor(0.9)
            if home { logo } else { score }
        }
        .frame(maxWidth: .infinity, alignment: home ? .leading : .trailing)
    }
}

struct SportsScorePopdown: View {
    static let width: CGFloat = 262
    static let height: CGFloat = 54
    static let cornerRadius: CGFloat = 20
    let banner: SportsScoreBanner

    var body: some View {
        let game = banner.game
        ScoreDestination(url: game.gameURL) {
            HStack(spacing: 10) {
                HStack(spacing: -6) {
                    SportsTeamLogo(team: game.away, size: 24)
                    SportsTeamLogo(team: game.home, size: 24)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(banner.title).font(.body.weight(.semibold)).foregroundStyle(.white)
                    ViewThatFits(in: .horizontal) {
                        Text("\(banner.detail) · \(game.statusText)").fixedSize()
                        Text(banner.detail)
                    }
                    .font(.caption.monospacedDigit()).foregroundStyle(.white.opacity(0.78))
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                if game.gameURL != nil {
                    Image(systemName: "chevron.forward")
                        .font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.78))
                }
            }
            .frame(width: Self.width, height: Self.height)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("\(banner.title), \(banner.detail), \(game.statusText)")
        .help("\(banner.title) · \(banner.detail) · \(game.statusText)")
    }
}
