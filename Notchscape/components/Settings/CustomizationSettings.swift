import AppKit
import Defaults
import KeyboardShortcuts
import SwiftUI
import UniformTypeIdentifiers

extension Defaults.Keys {
    // Local chrome preference, deliberately independent of theme/recipe choices.
    static let settingsSidebarAlwaysMulticolor = Key<Bool>("settingsSidebarAlwaysMulticolor", default: false)
}

/// A restrained accent wash on the native Settings background. Increased
/// contrast removes the wash; controls retain their native material fallback.
struct ThemeSettingsBackground: View {
    let accent: Color
    let isThemed: Bool
    @ObservedObject private var performance = AppPerformanceManager.shared
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            LiquidGlassSettingsBackground()
            if isThemed && !reduceTransparency && !performance.reduceTransparency && contrast != .increased && !performance.lowImpact {
                LinearGradient(colors: [accent.opacity(0.075), .clear],
                               startPoint: .topTrailing, endPoint: .bottomLeading)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The same static evergreen strand and warm lights in Settings and the White
/// House sheet. No particles, repeated animation, blur, timers or asset loads.
struct ChristmasSettingsTrim: View {
    let themeID: String
    let accent: Color
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var performance = AppPerformanceManager.shared

    var body: some View {
        if ThemeChromePolicy.showsChristmasTrim(themeID: themeID) {
            Canvas { context, size in
                let width = size.width
                guard width > 48 else { return }
                let dark = colorScheme == .dark
                let green = Color(red: dark ? 0.28 : 0.13, green: dark ? 0.52 : 0.37, blue: dark ? 0.38 : 0.25)
                let gold = Color(red: 0.94, green: dark ? 0.76 : 0.59, blue: dark ? 0.42 : 0.19)
                func point(_ fraction: CGFloat) -> CGPoint {
                    CGPoint(x: 12 + fraction * (width - 24), y: 7 + sin(fraction * .pi) * 8)
                }
                var strand = Path()
                strand.move(to: point(0))
                strand.addQuadCurve(to: point(1), control: CGPoint(x: width / 2, y: 23))
                context.stroke(strand, with: .color(green), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                let count = performance.lowImpact ? 4 : min(12, max(5, Int(width / 55)))
                for index in 0...count {
                    let fraction = CGFloat(index) / CGFloat(count)
                    let position = point(fraction)
                    if !performance.lowImpact {
                        for offset in [-4.0, 0, 4] {
                            var needles = Path()
                            needles.move(to: CGPoint(x: position.x - 8 + offset, y: position.y - 5))
                            needles.addLine(to: CGPoint(x: position.x + offset, y: position.y + 1))
                            needles.addLine(to: CGPoint(x: position.x + 8 + offset, y: position.y - 5))
                            context.stroke(needles, with: .color(green.opacity(0.85)),
                                           style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
                        }
                    }
                    var stem = Path()
                    stem.move(to: position)
                    stem.addLine(to: CGPoint(x: position.x, y: position.y + 5))
                    context.stroke(stem, with: .color(green), lineWidth: 1)
                    let bulb = CGRect(x: position.x - 2.5, y: position.y + 4, width: 5, height: 7)
                    context.fill(Path(ellipseIn: bulb), with: .color(index.isMultiple(of: 4) ? accent : gold))
                    context.fill(Path(ellipseIn: CGRect(x: bulb.minX + 1.2, y: bulb.minY + 1, width: 1.4, height: 2)),
                                 with: .color(.white.opacity(0.75)))
                }
                // One small ribbon anchors the garland without covering labels.
                var bow = Path()
                bow.move(to: CGPoint(x: width / 2, y: 13))
                bow.addQuadCurve(to: CGPoint(x: width / 2 - 10, y: 7), control: CGPoint(x: width / 2 - 15, y: 3))
                bow.addQuadCurve(to: CGPoint(x: width / 2, y: 17), control: CGPoint(x: width / 2 - 14, y: 19))
                bow.addQuadCurve(to: CGPoint(x: width / 2 + 10, y: 7), control: CGPoint(x: width / 2 + 15, y: 3))
                bow.addQuadCurve(to: CGPoint(x: width / 2, y: 13), control: CGPoint(x: width / 2 + 13, y: 2))
                context.fill(bow, with: .color(accent))
            }
            .frame(height: 30)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .transaction { $0.animation = nil; $0.disablesAnimations = true }
        }
    }
}

/// Keeps one expanded-size scene alive while the outer notch mask closes. All
/// expanded tabs share the same artwork/crop; only their readability layer varies.
struct ExpandedMenuThemeBackground: View {
    let theme: AppTheme
    let vaderArtwork: StarWarsCharacterArtwork
    let size: CGSize
    let isExpanded: Bool
    let isHome: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @ObservedObject private var performance = AppPerformanceManager.shared

    private var scrim: ThemeChromePolicy.SceneScrim {
        ThemeChromePolicy.sceneScrim(isHome: isHome,
                                    reduceTransparency: reduceTransparency || performance.reduceTransparency,
                                    increasedContrast: contrast == .increased)
    }
    private var transitionAnimation: Animation? {
        performance.suppressAnimations || reduceMotion ? nil : NotchscapeMotion.navigation
    }

    var body: some View {
        HomeThemeScene(theme: theme, vaderArtwork: vaderArtwork, imageAlignment: .top)
            .frame(width: size.width, height: size.height, alignment: .top)
            .clipped()
            .overlay {
                LinearGradient(stops: [
                    .init(color: .black.opacity(scrim.leading), location: 0),
                    .init(color: .black.opacity(scrim.middle), location: 0.78),
                    .init(color: .black.opacity(scrim.trailing), location: 0.86)
                ], startPoint: .leading, endPoint: .trailing)
            }
            .opacity(isExpanded ? 1 : 0)
            .animation(transitionAnimation, value: isExpanded)
            .animation(transitionAnimation, value: isHome)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .transaction { if performance.suppressAnimations || reduceMotion { $0.animation = nil; $0.disablesAnimations = true } }
    }
}

enum PresetAccentColor: String, CaseIterable, Identifiable {
    case blue = "Blue"
    case purple = "Purple"
    case pink = "Pink"
    case red = "Red"
    case orange = "Orange"
    case yellow = "Yellow"
    case green = "Green"
    case graphite = "Graphite"

    var id: String { self.rawValue }

    var color: Color {
        switch self {
        case .blue: return Color(red: 0.0, green: 0.478, blue: 1.0)
        case .purple: return Color(red: 0.686, green: 0.322, blue: 0.871)
        case .pink: return Color(red: 1.0, green: 0.176, blue: 0.333)
        case .red: return Color(red: 1.0, green: 0.271, blue: 0.227)
        case .orange: return Color(red: 1.0, green: 0.584, blue: 0.0)
        case .yellow: return Color(red: 1.0, green: 0.8, blue: 0.0)
        case .green: return Color(red: 0.4, green: 0.824, blue: 0.176)
        case .graphite: return Color(red: 0.557, green: 0.557, blue: 0.576)
        }
    }
}

struct HomeTileAppearanceSettings: View {
    @Default(.appTheme) private var appTheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Default(.homeTileStyle) private var style
    @Default(.homeTileTransparency) private var transparency
    @ObservedObject private var performance = AppPerformanceManager.shared
    @Environment(\.colorSchemeContrast) private var contrast

    private var transparencyUnavailable: Bool {
        reduceTransparency || performance.reduceTransparency || contrast == .increased
    }

    private var displayedTransparency: Double { HomeTileSurfacePolicy.boundedTransparency(transparency) }
    private var transparencySelection: Binding<Double> {
        Binding(get: { displayedTransparency }, set: { transparency = HomeTileSurfacePolicy.boundedTransparency($0) })
    }

    var body: some View {
        LabeledContent("Tile style") {
            GlassSegments(title: "Tile style", selection: $style, options: HomeTileStyle.allCases) { $0.title }
        }

        HStack(spacing: 12) {
            GlassSettingsSlider(value: transparencySelection, in: 0...1) { Text("Glass transparency") }
                .accessibilityValue("\(Int(displayedTransparency * 100)) percent")
            Text(displayedTransparency.formatted(.percent.precision(.fractionLength(0))))
                .monospacedDigit().foregroundStyle(.secondary)
                .frame(width: 40, alignment: .trailing)
        }
        .disabled(transparencyUnavailable)

        Text(transparencyUnavailable
             ? "Your Mac’s accessibility settings keep glass surfaces opaque. Your transparency choice is saved."
             : appTheme == .glass
                ? "Adjust the Glass theme, the music card, and the tab switcher’s glass."
                : style == .original
                ? "Adjust the music card and tab switcher’s glass. The System theme keeps its classic tile boxes."
                : "Adjust the music card, tab switcher, and tile backgrounds for Music, Calendar and Quick Actions. Text stays visible, and Weather keeps its sky.")
            .font(.caption).foregroundStyle(.secondary)
    }
}

extension KeyboardShortcuts.Name {
    static let nextHomeLayout = Self("nextHomeLayout")
}

@MainActor
final class HomeLayouts: ObservableObject {
    static let shared = HomeLayouts()

    private struct State: Codable, Equatable {
        var standard: HomeLayoutConfiguration?
        var displays: [String: HomeLayoutConfiguration] = [:]
        var favorites: [SavedHomeLayout] = []
        var automatic = false
        var paused = false
    }

    @Published private var state: State {
        didSet {
            if let bytes = try? JSONEncoder().encode(state) {
                UserDefaults.standard.set(bytes, forKey: storageKey)
            }
        }
    }
    private let storageKey = "notchscape.homeLayouts"
    private var previous: State?
    private var previousAppearance: (AppTheme, Bool, Data?, Bool, AppIconVariant)?
    private var favoriteIndex: Int?
    var favorites: [SavedHomeLayout] { state.favorites }
    var canUndo: Bool { previous != nil }
    var automatic: Bool { state.automatic }
    var paused: Bool { state.paused }

    private init() {
        if let data = UserDefaults.standard.data(forKey: storageKey), data.count <= 32_768,
           let value = try? JSONDecoder().decode(State.self, from: data) {
            state = .init(standard: value.standard.flatMap { $0.valid ? $0 : nil },
                          displays: value.displays.filter { $0.value.valid }.prefix(24)
                            .reduce(into: [:]) { $0[$1.key] = $1.value },
                          favorites: Array(value.favorites.filter(\.valid).prefix(12)),
                          automatic: value.automatic, paused: value.paused)
        } else {
            state = State()
        }
    }

    func configured(for display: String?) -> HomeLayoutConfiguration? {
        display.flatMap { state.displays[$0] } ?? state.standard
    }

    func effective(for display: String?, connected: Bool, agentWorking: Bool) -> HomeLayoutConfiguration? {
        HomeLayoutConfiguration.effective(display: display, displays: state.displays, standard: state.standard,
                                          automaticEnabled: state.automatic && !state.paused,
                                          windows: connected, agent: agentWorking)
    }

    func hasDisplayOverride(_ display: String) -> Bool { state.displays[display] != nil }

    @discardableResult
    func apply(_ layout: HomeLayoutConfiguration, to display: String?) -> Bool {
        guard WorkspaceAccess.privateToolsAllowed, layout.valid else { return false }
        if let display, state.displays.count >= 24 && state.displays[display] == nil { return false }
        remember()
        if let display {
            state.displays[display] = layout
        } else {
            state.standard = layout
            if state.automatic { state.paused = true }
        }
        return true
    }

    func applyShared(_ shared: SharedHomeLayout, to display: String?) {
        guard WorkspaceAccess.privateToolsAllowed, let theme = AppTheme(rawValue: shared.theme) else { return }
        let oldAppearance = (Defaults[.appTheme], Defaults[.useCustomAccentColor],
                             Defaults[.customAccentColorData], Defaults[.automaticSeasonalThemes],
                             Defaults[.appIconVariant])
        guard apply(shared.layout, to: display) else { return }
        previousAppearance = oldAppearance
        Defaults[.automaticSeasonalThemes] = false
        Defaults[.appTheme] = theme
        if Defaults[.appIconFollowsTheme] {
            Defaults[.appIconVariant] = theme.matchingIcon
            theme.matchingIcon.apply()
        }
        if let hex = shared.accentHex, let (red, green, blue) = AppearanceRecipe.rgb(hex) {
            let color = NSColor(srgbRed: Double(red) / 255, green: Double(green) / 255,
                                blue: Double(blue) / 255, alpha: 1)
            Defaults[.customAccentColorData] = try? NSKeyedArchiver.archivedData(withRootObject: color, requiringSecureCoding: true)
            Defaults[.useCustomAccentColor] = Defaults[.customAccentColorData] != nil
        } else {
            Defaults[.useCustomAccentColor] = false
        }
    }

    func shared(_ layout: HomeLayoutConfiguration) -> SharedHomeLayout {
        let appearance = AppearanceRecipes.shared.current(name: "Home")
        return .init(version: 1, layout: layout, theme: appearance.theme, accentHex: appearance.accentHex)
    }

    func clear(_ display: String?) {
        guard WorkspaceAccess.privateToolsAllowed else { return }
        remember()
        if let display { state.displays.removeValue(forKey: display) }
        else { state.standard = nil }
    }

    func undo() {
        guard WorkspaceAccess.privateToolsAllowed, let previous else { return }
        state = previous
        if let (theme, customAccent, accent, seasonal, icon) = previousAppearance {
            Defaults[.appTheme] = theme
            Defaults[.customAccentColorData] = accent
            Defaults[.useCustomAccentColor] = customAccent
            Defaults[.appIconVariant] = icon
            icon.apply()
            Defaults[.automaticSeasonalThemes] = seasonal
        }
        self.previous = nil
        previousAppearance = nil
    }

    func save(_ layout: HomeLayoutConfiguration, name: String) {
        let item = SavedHomeLayout(name: name.trimmingCharacters(in: .whitespacesAndNewlines), layout: layout)
        guard WorkspaceAccess.privateToolsAllowed, item.valid, state.favorites.count < 12 else { return }
        remember()
        state.favorites.append(item)
    }

    func remove(_ id: UUID) {
        guard WorkspaceAccess.privateToolsAllowed else { return }
        remember()
        state.favorites.removeAll { $0.id == id }
        favoriteIndex = nil
    }

    func cycleFavorites(display: String?) {
        guard WorkspaceAccess.privateToolsAllowed, !state.favorites.isEmpty else { return }
        let next = ((favoriteIndex ?? -1) + 1) % state.favorites.count
        favoriteIndex = next
        apply(state.favorites[next].layout, to: display)
    }

    func setAutomatic(_ value: Bool) {
        guard WorkspaceAccess.privateToolsAllowed else { return }
        remember()
        state.automatic = value
        state.paused = false
    }

    func setPaused(_ value: Bool) {
        guard WorkspaceAccess.privateToolsAllowed else { return }
        remember()
        state.paused = value
    }

    private func remember() {
        previous = state
        previousAppearance = nil
    }
}

struct HomeFavoritesMenu: View {
    let display: String?
    @ObservedObject private var layouts = HomeLayouts.shared

    var body: some View {
        Menu("Home Layouts", systemImage: "rectangle.3.group") {
            ForEach(layouts.favorites) { favorite in
                Button(favorite.name) { layouts.apply(favorite.layout, to: display) }
            }
            if layouts.automatic {
                Button(layouts.paused ? "Resume Automatic Switching" : "Pause Automatic Switching") {
                    layouts.setPaused(!layouts.paused)
                }
            }
            Button("Home Layout Settings…") { SettingsWindowController.shared.showWindow(section: "HomeLayout") }
        }
    }
}

private struct HomeLayoutLibrary: View {
    @ObservedObject private var layouts = HomeLayouts.shared
    @State private var displayID = ""
    @State private var draft: HomeLayoutConfiguration?
    @State private var preset: HomePreset = .musicCalendar
    @State private var favoriteName = ""
    @State private var imported: SharedHomeLayout?
    @State private var notice: String?
    @State private var screenRevision = UUID()
    @Default(.homeWidgetOrder) private var legacyOrder
    @Default(.hiddenHomeWidgets) private var hidden
    @Default(.weatherTilePosition) private var weatherPosition
    @Default(.showCalendar) private var calendarEnabled
    @Default(.weatherEnabled) private var weatherEnabled
    @Default(.weatherOnLiveTab) private var weatherOnLiveTab
    @Default(.quickActions) private var quickActions

    private var display: String? { displayID.isEmpty ? nil : displayID }
    private var legacyLayout: HomeLayoutConfiguration {
        .init(widgets: HomeLayoutPolicy.normalized(legacyOrder, legacyWeatherPosition: weatherPosition.rawValue)
            .filter { !hidden.contains($0) && ($0 != .calendar || calendarEnabled)
                && ($0 != .weather || (weatherEnabled && !weatherOnLiveTab))
                && ($0 != .quickActions || !quickActions.isEmpty) })
    }
    private var current: HomeLayoutConfiguration { draft ?? layouts.configured(for: display) ?? legacyLayout }
    private var previewTitle: String {
        let widgets = current.widgets.map(\.title) + (current.panel == .none ? [] : [current.panel.title])
        return widgets.isEmpty ? "No tiles" : widgets.joined(separator: " · ")
    }

    var body: some View {
        Picker("Apply to", selection: $displayID) {
            Text("Default for all displays").tag("")
            ForEach(NSScreen.screens.compactMap { screen in screen.displayUUID.map { (id: $0, name: screen.localizedName) } },
                    id: \.id) { screen in
                Text(screen.name).tag(screen.id)
            }
        }
        .id(screenRevision)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
            if !NSScreen.screens.contains(where: { $0.displayUUID == displayID }) { displayID = "" }
            screenRevision = UUID()
        }
        .onChange(of: displayID) { _, _ in draft = nil; imported = nil; notice = nil }

        Menu("Preview a Preset", systemImage: "rectangle.3.group") {
            ForEach(HomePreset.allCases) { item in
                Button(item.title) { preset = item; draft = item.layout; imported = nil }
            }
        }
        LabeledContent(draft == nil ? "Saved Layout" : "Preview", value: previewTitle)
        if draft != nil && !current.widgets.isEmpty {
            HStack(spacing: 5) {
                ForEach(current.widgets) { widget in
                    VStack(spacing: 6) {
                        Image(systemName: widget.symbol).font(.callout)
                        Text(widget.title).font(.caption).lineLimit(2)
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .padding(5)
                    .background(.quaternary, in: .rect(cornerRadius: 8))
                }
            }
            .accessibilityHidden(true)
        }
        if let imported {
            LabeledContent("Shared Theme", value: AppTheme(rawValue: imported.theme)?.title ?? imported.theme)
            Text("Applying the shared theme changes appearance on all displays.")
                .font(.caption).foregroundStyle(.secondary)
        }
        if current.widgets.contains(.weather) && !weatherEnabled {
            Button("Configure Weather…") { SettingsWindowController.shared.showWindow(section: "Weather") }
        }
        if current.widgets.contains(.calendar) && !calendarEnabled {
            Button("Enable Calendar Tile") { calendarEnabled = true }
        }

        DisclosureGroup("Layout Overrides") {
            ForEach(HomeWidget.allCases) { widget in
                Toggle(widget.title, isOn: Binding(get: { current.widgets.contains(widget) }, set: { enabled in
                    modify {
                        $0.widgets.removeAll { $0 == widget }
                        if enabled { $0.widgets.append(widget) }
                    }
                }))
                .disabled(current.panel == .clear)
            }

            if current.widgets.count > 1 {
                ForEach(current.widgets) { widget in
                    LabeledContent(widget.title) {
                        Button("Move Earlier", systemImage: "chevron.up") {
                            modify { $0.widgets = HomeLayoutPolicy.moved(widget, by: -1, in: $0.widgets) }
                        }
                        .labelStyle(.iconOnly)
                        .disabled(current.widgets.first == widget)
                        .accessibilityLabel("Move \(widget.title) earlier")
                        Button("Move Later", systemImage: "chevron.down") {
                            modify { $0.widgets = HomeLayoutPolicy.moved(widget, by: 1, in: $0.widgets) }
                        }
                        .labelStyle(.iconOnly)
                        .disabled(current.widgets.last == widget)
                        .accessibilityLabel("Move \(widget.title) later")
                    }
                }
            }

            Picker("Additional panel", selection: Binding(get: { current.panel }, set: { panel in
                modify { $0.panel = panel; if panel == .clear { $0.widgets.removeAll() } }
            })) {
                ForEach(HomeLayoutConfiguration.Panel.allCases) { Text($0.title).tag($0) }
            }
            Toggle("Allow downloads in the Focus activity profile", isOn: Binding(
                get: { current.allowFocusDownloads },
                set: { enabled in modify { $0.allowFocusDownloads = enabled } }
            ))
            Button("Reset Overrides to \(preset.title)") { draft = preset.layout; imported = nil }
        }
        .disclosureGroupStyle(FullWidthDisclosureStyle())

        if draft != nil {
            HStack {
                Button("Apply Layout") {
                    if let imported {
                        let shared = SharedHomeLayout(version: 1, layout: current,
                                                      theme: imported.theme, accentHex: imported.accentHex)
                        layouts.applyShared(shared, to: display)
                    } else {
                        layouts.apply(current, to: display)
                    }
                    draft = nil; imported = nil
                }
                .buttonStyle(.borderedProminent)
                Button("Discard Preview") { draft = nil; imported = nil }
            }
        }
        if let display, layouts.hasDisplayOverride(display) {
            Button("Use Default on This Display") { layouts.clear(display); draft = nil; imported = nil }
        } else if display == nil && layouts.configured(for: nil) != nil {
            Button("Use Original Home Layout") { layouts.clear(nil); draft = nil; imported = nil }
        }
        if layouts.canUndo { Button("Undo Layout Change") { layouts.undo(); draft = nil; imported = nil } }

        DisclosureGroup("Favorites and Sharing") {
            HStack {
                TextField("Layout name", text: $favoriteName)
                Button("Save as Favorite") { layouts.save(current, name: favoriteName); favoriteName = "" }
                    .disabled(favoriteName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                               || favoriteName.count > 48 || layouts.favorites.count >= 12)
            }
            ForEach(layouts.favorites) { favorite in
                LabeledContent(favorite.name) {
                    Button("Preview") { draft = favorite.layout; imported = nil }
                    Button("Remove", role: .destructive) { layouts.remove(favorite.id) }
                        .accessibilityLabel("Remove \(favorite.name)")
                }
            }
            KeyboardShortcuts.Recorder("Next Favorite Layout", name: .nextHomeLayout)
            Button("Import Layout…", action: importLayout)
            Button("Export Layout & Appearance…", action: exportLayout)
            if let notice { Text(notice).font(.caption).foregroundStyle(.secondary) }
        }
        .disclosureGroupStyle(FullWidthDisclosureStyle())

        Toggle("Switch layouts automatically", isOn: Binding(get: { layouts.automatic }, set: layouts.setAutomatic))
        if layouts.automatic {
            Toggle("Pause Automatic Switching", isOn: Binding(get: { layouts.paused }, set: layouts.setPaused))
            Text("A trusted Windows connection takes priority over AI activity. Display-specific layouts stay in place.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func modify(_ edit: (inout HomeLayoutConfiguration) -> Void) {
        var value = current
        edit(&value)
        draft = value
    }

    private func importLayout() {
        guard WorkspaceAccess.privateToolsAllowed else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.begin { result in
            guard result == .OK, let url = panel.url, WorkspaceAccess.privateToolsAllowed else { return }
            do {
                let values = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
                guard values.isRegularFile == true, (values.fileSize ?? Int.max) <= SharedHomeLayout.maxBytes else {
                    throw CocoaError(.fileReadTooLarge)
                }
                let file = try FileHandle(forReadingFrom: url)
                defer { try? file.close() }
                let data = try file.read(upToCount: SharedHomeLayout.maxBytes + 1) ?? Data()
                let value = try SharedHomeLayout.decode(data, themes: Set(AppTheme.allCases.map(\.rawValue)))
                draft = value.layout
                imported = value
                notice = "Preview the imported layout before applying it."
            } catch {
                notice = "Couldn’t read this layout. Choose a Notchscape layout file."
            }
        }
    }

    private func exportLayout() {
        guard WorkspaceAccess.privateToolsAllowed else { return }
        let value = layouts.shared(current)
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Notchscape-Home.json"
        panel.begin { result in
            guard result == .OK, let url = panel.url, WorkspaceAccess.privateToolsAllowed else { return }
            do {
                let encoder = JSONEncoder()
                encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
                try encoder.encode(value).write(to: url, options: .atomic)
                notice = "Exported the layout and appearance."
            } catch {
                notice = "Couldn’t save the layout file."
            }
        }
    }
}

struct HomeLayoutSettings: View {
    @Default(.homeWidgetOrder) private var order
    @Default(.hiddenHomeWidgets) private var hidden
    @Default(.weatherTilePosition) private var legacyWeatherPosition
    @Default(.weatherOnLiveTab) private var weatherOnLiveTab
    @Default(.weatherEnabled) private var weatherEnabled
    @Default(.showCalendar) private var showCalendar
    @State private var dragged: HomeWidget?

    private var widgets: [HomeWidget] { HomeLayoutPolicy.normalized(order, legacyWeatherPosition: legacyWeatherPosition.rawValue) }

    var body: some View {
        HomeLayoutLibrary()
        DisclosureGroup("Original Home Tiles") {
        ForEach(Array(widgets.enumerated()), id: \.element) { index, widget in
            HStack(spacing: 10) {
                Image(systemName: "line.3.horizontal").foregroundStyle(.tertiary)
                    .help("Drag to reorder \(widget.title)")
                    .onDrag {
                        order = widgets; dragged = widget
                        let provider = NSItemProvider()
                        provider.registerDataRepresentation(forTypeIdentifier: UTType.notchHomeWidget.identifier, visibility: .ownProcess) { completion in
                            completion(Data(widget.rawValue.utf8), nil); return nil
                        }
                        return provider
                    }
                Toggle(isOn: visibility(widget)) {
                    Label(widget.title, systemImage: widget.symbol)
                }
                .toggleStyle(CompactSwitchToggleStyle())
                Spacer()
                Button { order = HomeLayoutPolicy.moved(widget, by: -1, in: widgets) } label: {
                    Image(systemName: "chevron.up").glassArrowTarget()
                }
                .buttonStyle(NotchPressFeedback())
                .disabled(index == 0)
                .help("Move \(widget.title) earlier")
                .accessibilityLabel("Move \(widget.title) earlier")
                Button { order = HomeLayoutPolicy.moved(widget, by: 1, in: widgets) } label: {
                    Image(systemName: "chevron.down").glassArrowTarget()
                }
                .buttonStyle(NotchPressFeedback())
                .disabled(index == widgets.count - 1)
                .help("Move \(widget.title) later")
                .accessibilityLabel("Move \(widget.title) later")
            }
            .buttonStyle(.borderless)
            .onDrop(of: [.notchHomeWidget], delegate: HomeTileReorderDelegate(target: widget, order: $order, dragged: $dragged))
        }
        Button("Reset Home layout") { order = []; hidden = [] }
        Text("Drag the handles to reorder tiles, or right-click Home and choose Edit Home to move the tiles directly. Switch a tile off to hide it. Showing Weather here moves it from Live. The arrows are an accessible alternative to dragging.")
            .font(.caption).foregroundStyle(.secondary)
        }
        .disclosureGroupStyle(FullWidthDisclosureStyle())
    }

    private func visibility(_ widget: HomeWidget) -> Binding<Bool> {
        Binding(get: {
            !hidden.contains(widget) && (widget != .weather || (weatherEnabled && !weatherOnLiveTab))
                && (widget != .calendar || showCalendar)
        }, set: { enabled in
            if enabled {
                hidden.remove(widget)
                if widget == .weather { weatherEnabled = true; weatherOnLiveTab = false }
                if widget == .calendar { showCalendar = true }
            } else { hidden.insert(widget) }
        })
    }
}

struct SeasonalThemeSettings: View {
    @Default(.automaticSeasonalThemes) private var automatic
    @Default(.seasonHemisphere) private var hemisphere
    @Default(.seasonalHalloween) private var halloween
    @Default(.seasonalChristmas) private var christmas
    @Default(.seasonalEaster) private var easter
    @Default(.seasonalSpring) private var spring
    @Default(.seasonalSummer) private var summer
    @Default(.appTheme) private var theme

    private let seasonalLooks: [AppTheme] = [.system, .autumn, .winter, .springBloom, .summerCoast, .halloween, .christmas, .easter]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Seasonal looks")
                .font(.headline)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: 8)], spacing: 8) {
                ForEach(seasonalLooks, id: \.self) { look in
                    Button {
                        automatic = false
                        theme = look
                    } label: {
                        VStack(spacing: 8) {
                            Image(systemName: look.symbol)
                                .font(.system(size: 18, weight: .medium))
                                .foregroundStyle(Color(nsColor: look.accentColor ?? .controlAccentColor))
                            Text(look.title)
                                .font(.caption)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .foregroundStyle(.primary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .padding(.vertical, 7)
                        .settingsChoiceSurface(selected: theme == look)
                        .overlay(alignment: .topTrailing) {
                            if theme == look {
                                Image(systemName: "checkmark").font(.caption.bold())
                                    .padding(7).accessibilityHidden(true).allowsHitTesting(false)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(look.title) theme")
                    .accessibilityAddTraits(theme == look ? .isSelected : [])
                }
            }

            Text("Choose a look to apply it now. This turns off automatic switching.")
                .font(.caption)
                .foregroundStyle(.secondary)

            Toggle("Automatically follow the seasons", isOn: $automatic)
            if automatic {
                Picker("Season schedule", selection: $hemisphere) {
                    ForEach(SeasonHemisphere.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Use Spring Bloom · March–May / September–November", isOn: $spring)
                Toggle("Use Summer Coast · June–August / December–February", isOn: $summer)
                Toggle("Include Halloween · October 15–31", isOn: $halloween)
                Toggle("Include Christmas · December 1–26", isOn: $christmas)
                Toggle("Include Easter · Palm Sunday through Easter Monday", isOn: $easter)
                LabeledContent("Current theme", value: theme.title)
            }

            Text(hemisphere == .northern
                 ? "Fall: September–November. Winter: December–February. Spring and summer can use their own themes or keep System appearance. Holiday themes are optional."
                 : "Fall: March–May. Winter: June–August. Spring and summer can use their own themes or keep System appearance. Holiday themes are optional.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

/// Architectural artwork stays on the content plane. Native segmented
/// controls and buttons are the only interactive layer; no video or pulse loop.
struct WhiteHouseThemeSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Default(.appTheme) private var theme
    @Default(.whiteHousePreferredVariant) private var preferredVariant
    @Default(.useCustomAccentColor) private var customAccentEnabled
    @ObservedObject private var performance = AppPerformanceManager.shared

    private var variant: WhiteHouseThemeVariant { theme.whiteHouseVariant ?? preferredVariant }
    private var previewTheme: AppTheme { AppTheme(rawValue: variant.rawValue) ?? .whiteHouse }
    private var style: Binding<WhiteHouseStyle> {
        Binding(get: { variant.style }, set: { apply(variant.selecting(style: $0)) })
    }
    private var christmas: Binding<Bool> {
        Binding(get: { variant.isChristmas }, set: { apply(variant.selecting(christmas: $0)) })
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("White House").font(.title2.weight(.semibold))
                    Text("Choose a view. Make the color yours.").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            .padding(20)
            ChristmasSettingsTrim(themeID: variant.rawValue, accent: .effectiveAccent)
                .padding(.horizontal, 24)
            Form {
                Section {
                    ZStack(alignment: .bottomLeading) {
                        HomeThemeScene(theme: previewTheme, vaderArtwork: .lightsaber, preserveEntirePhoto: true)
                        LinearGradient(colors: [.black.opacity(0.76), .clear], startPoint: .leading, endPoint: .trailing)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(variant.scene.title).font(.title3.weight(.semibold))
                            Text(variant.style.subtitle + (variant.isChristmas ? " · Christmas" : "")).font(.caption).foregroundStyle(.white.opacity(0.85))
                        }
                        .foregroundStyle(.white).padding(16)
                    }
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityElement(children: .combine)
                    LabeledContent("Photo & accent style") {
                        GlassSegments(
                            title: "Photo & accent style",
                            selection: style,
                            options: WhiteHouseStyle.allCases,
                            selectionTint: { option in
                                switch option {
                                case .neutral: .gray
                                case .republican: .red
                                case .democrat: .blue
                                }
                            }
                        ) { $0.title }
                    }
                    .accessibilityHint("Changes the photo décor and theme accent. Keeps your selected room and Christmas setting.")
                    Toggle("Christmas decorations", isOn: christmas)
                        .accessibilityHint("Adds festive trees and lights, plus snow outside. Keeps your room and color style.")
                    if customAccentEnabled {
                        Label("Your custom accent is still in use. Turn on Match theme in Appearance → Accent color to use this palette.", systemImage: "paintpalette")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } header: { Text("Appearance") } footer: {
                    Text("Neutral uses limestone, navy, and gold. Republican and Democrat also change the photos’ décor to red or blue. Christmas adds lights and trees to every room, plus snow outside. Your other themes stay unchanged.")
                }

                Section("Rooms & views") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(WhiteHouseScene.allCases) { scene in
                            sceneButton(scene)
                        }
                    }
                }

                Section {
                    Text("An independent architectural theme with imagined room details. Not an official White House or political-party product; no affiliation or endorsement is implied.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped).scrollContentBackground(.hidden)
        }
        .frame(width: 610, height: 680)
        .background(ThemeSettingsBackground(accent: .effectiveAccent, isThemed: true))
        .preferredColorScheme(.dark)
        .tint(.effectiveAccent)
        .transaction { if performance.suppressAnimations { $0.animation = nil; $0.disablesAnimations = true } }
        .onAppear { if let current = theme.whiteHouseVariant { preferredVariant = current } }
    }

    private func sceneButton(_ scene: WhiteHouseScene) -> some View {
        let selected = scene == variant.scene
        return Button { apply(variant.selecting(scene: scene)) } label: {
            VStack(alignment: .leading, spacing: 7) {
                Image(scene.backdropName(style: variant.style, christmas: variant.isChristmas))
                    .resizable().scaledToFit().aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .background(.black)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                HStack {
                    Text(scene.title).font(.callout.weight(.medium))
                    Spacer(minLength: 4)
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(selected ? Color.effectiveAccent : .secondary)
                }
            }
            .padding(9)
            .settingsChoiceSurface(selected: selected, radius: 13)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(scene.title)
        .accessibilityHint("Changes the expanded menu background. Keeps the selected accent style and Christmas setting.")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private func apply(_ selection: WhiteHouseThemeVariant) {
        guard let selected = AppTheme(rawValue: selection.rawValue) else { return }
        // This never clears a custom accent, manual icon, Home layout, live
        // activity policy, or permissions. Each setting retains its own owner.
        Defaults[.automaticSeasonalThemes] = false
        preferredVariant = selection
        theme = selected
        if Defaults[.appIconFollowsTheme] {
            Defaults[.appIconVariant] = selected.matchingIcon
            selected.matchingIcon.apply()
        }
    }
}

struct StarWarsThemeSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Default(.appTheme) private var theme
    @Default(.starWarsPreferredCharacter) private var preferredCharacter
    @Default(.starWarsVaderArtwork) private var vaderArtwork
    @Default(.lightsaberMusicBar) private var saberEnabled
    @Default(.lightsaberColorMode) private var colorMode
    @Default(.lightsaberCustomColorData) private var customColorData
    @ObservedObject private var music = MusicManager.shared
    @ObservedObject private var performance = AppPerformanceManager.shared
    @State private var category: StarWarsThemeCategory = .jedi

    init() {
        _category = State(initialValue: Defaults[.appTheme].starWarsVariant?.category ?? .jedi)
    }

    private var variant: StarWarsThemeVariant { theme.starWarsVariant ?? .jedi }
    private var characterSceneAvailable: Bool { StarWarsArtworkAvailability.vaderSceneAvailable }
    private var bladeColor: Color { LightsaberColors.resolve(mode: colorMode, theme: theme, album: music.avgColor, customData: customColorData) }
    private var customColor: Binding<Color> {
        Binding(get: { LightsaberColors.resolve(mode: .custom, theme: theme, album: music.avgColor, customData: customColorData) }, set: { color in
            let saved = (NSColor(color).usingColorSpace(.sRGB) ?? NSColor(color)).withAlphaComponent(1)
            guard let data = try? NSKeyedArchiver.archivedData(withRootObject: saved, requiringSecureCoding: true) else { return }
            customColorData = data
            colorMode = .custom
        })
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Star Wars").font(.title2.weight(.semibold))
                    Text("Choose your side. Make it yours.").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            .padding(20)
            Form {
                Section {
                    ZStack(alignment: .bottomLeading) {
                        HomeThemeScene(theme: theme, vaderArtwork: vaderArtwork, imageAlignment: .topTrailing)
                        LinearGradient(colors: [.black.opacity(0.7), .clear], startPoint: .leading, endPoint: .trailing)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(variant.title).font(.title3.weight(.semibold))
                            Text(variant.colorName + " · " + (category == .characters ? "Character palette" : "Home scene"))
                                .font(.caption).foregroundStyle(.white.opacity(0.75))
                        }.padding(16)
                    }
                    .frame(height: 120).clipShape(RoundedRectangle(cornerRadius: 14))
                    .accessibilityElement(children: .combine)
                    LabeledContent("Theme style") {
                        GlassSegments(title: "Theme style", selection: $category, options: StarWarsThemeCategory.allCases) { $0.title }
                    }
                    .onChange(of: category) { _, selection in
                        switch selection {
                        case .jedi: apply(.jedi)
                        case .darkSide: apply(.darkSide)
                        case .characters: apply(preferredCharacter.category == .characters ? preferredCharacter : .luke)
                        }
                    }
                }

                if category == .characters {
                    Section("Choose a character") {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            ForEach(StarWarsThemeVariant.characters) { character in
                                Button { preferredCharacter = character; apply(character) } label: {
                                    HStack(spacing: 9) {
                                        Circle().fill(Color(nsColor: character.accentColor)).frame(width: 12, height: 12)
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(character.title).font(.callout.weight(.medium))
                                            Text(character.colorName).font(.caption).foregroundStyle(.secondary)
                                        }
                                        Spacer(minLength: 0)
                                        if variant == character { Image(systemName: "checkmark").font(.caption.weight(.semibold)) }
                                    }
                                    .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                                    .settingsChoiceSurface(selected: variant == character, tint: Color(nsColor: character.accentColor))
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(variant == character ? [.isSelected] : [])
                            }
                        }
                    }
                }

                if variant.supportsCharacterArtwork {
                    Section {
                        LabeledContent("Right-side artwork") {
                            GlassSegments(title: "Right-side artwork", selection: $vaderArtwork, options: StarWarsCharacterArtwork.allCases,
                                          isOptionEnabled: { $0 != .character || characterSceneAvailable }) { $0 == .character ? "Darth Vader" : $0.title }
                        }
                        .help("Choose the lightsaber or Darth Vader himself on the right side of Home.")
                    } header: { Text("Darth Vader artwork") } footer: {
                        Text("Keep the original lightsaber scenery, or show Vader inside the same volcanic scene beside the calendar. This choice is saved for Vader only and does not change the lightsaber music bar.")
                        if !characterSceneAvailable {
                            Label("Vader’s scene artwork is not available yet. The original lightsaber scene is shown.", systemImage: "info.circle")
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section {
                    Toggle("Lightsaber music bar", isOn: $saberEnabled)
                    Group {
                        Picker("Blade color", selection: $colorMode) {
                            ForEach(LightsaberColorMode.allCases) { Text($0.title).tag($0) }
                        }
                        if colorMode == .custom {
                            ColorPicker("Choose any blade color", selection: customColor, supportsOpacity: false)
                        }
                        LightsaberTrack(progress: 0.64, tint: bladeColor, dragging: false, lowImpact: performance.lowImpact)
                            .frame(height: 20).padding(.vertical, 5).accessibilityLabel("Lightsaber color preview")
                    }.disabled(!saberEnabled)
                } header: { Text("Music") } footer: {
                    Text("Album cover follows the current artwork automatically. Custom color opens the macOS color picker. The blade shows playback progress and can be dragged to seek. Other themes keep the normal music bar.")
                }

                Section {
                    Text("Character presets use inspired colors and environments. Fan-made theme; not an official Star Wars product.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped).scrollContentBackground(.hidden)
        }
        .frame(width: 610, height: 650)
        .background(Color(nsColor: .windowBackgroundColor))
        .preferredColorScheme(.dark)
        .tint(Color(nsColor: variant.accentColor))
        .toggleStyle(CompactSwitchToggleStyle())
        .onAppear {
            // Reopening a restored character theme must not replace it with a
            // different previously used character through the picker callback.
            if variant.category == .characters { preferredCharacter = variant }
            if !characterSceneAvailable && vaderArtwork == .character { vaderArtwork = .lightsaber }
        }
        .transaction { if performance.suppressAnimations { $0.animation = nil } }
    }

    private func apply(_ variant: StarWarsThemeVariant) {
        guard let selected = AppTheme(rawValue: variant.rawValue) else { return }
        Defaults[.automaticSeasonalThemes] = false
        theme = selected
        if Defaults[.appIconFollowsTheme] {
            Defaults[.appIconVariant] = selected.matchingIcon
            selected.matchingIcon.apply()
        }
    }
}

/// Cities and landmarks share White House's complete-photo previews and Home
/// scene. Browsing controls only filter the gallery; photo buttons apply themes.
struct CityscapeThemeSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Default(.appTheme) private var theme
    @Default(.cityscapePreferredScene) private var preferredScene
    @Default(.useCustomAccentColor) private var customAccentEnabled
    @ObservedObject private var performance = AppPerformanceManager.shared
    @State private var gallery: CityscapeGalleryFilter

    init() {
        let selected = Defaults[.appTheme].cityscapeScene ?? Defaults[.cityscapePreferredScene]
        _gallery = State(initialValue: .init(selectedScene: selected))
    }

    private var scene: CityscapeScene { theme.cityscapeScene ?? preferredScene }
    private var previewTheme: AppTheme { AppTheme(rawValue: scene.rawValue) ?? .cityNewYork }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Cities & Landmarks").font(.title2.weight(.semibold))
                    Text("American architecture in blue-hour light.").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            .padding(20)
            Form {
                Section {
                    HStack(alignment: .center, spacing: 14) {
                        HomeThemeScene(theme: previewTheme, vaderArtwork: .lightsaber, preserveEntirePhoto: true)
                            .aspectRatio(16.0 / 9.0, contentMode: .fit)
                            .frame(width: 220)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        VStack(alignment: .leading, spacing: 6) {
                            Text(scene.title).font(.headline)
                            if scene.collection == .landmarks {
                                Text(scene.location).font(.callout).foregroundStyle(.secondary)
                            }
                            Text("Navy sky · Warm architectural light")
                                .font(.caption).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .accessibilityElement(children: .combine)
                    if customAccentEnabled {
                        Label("Your custom accent is still in use. Turn on Match theme in Appearance → Accent color to use this palette.", systemImage: "paintpalette")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } header: { Text("Selected view") } footer: {
                    Text("Each view brings warm architectural lighting and a deep navy sky to every expanded menu.")
                }

                Section {
                    LabeledContent("Collection") {
                        GlassSegments(title: "Collection", selection: $gallery.collection, options: CityscapeCollection.allCases) { $0.title }
                    }
                    TextField(gallery.collection == .cities ? "Search cities" : "Search landmarks", text: $gallery.query)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityLabel("Search cities and landmarks")
                }

                if gallery.sections.isEmpty {
                    Section { Text("No views found").foregroundStyle(.secondary) }
                } else {
                    ForEach(gallery.sections) { section in
                        Section(section.title) {
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                                ForEach(section.scenes) { choice in
                                    sceneButton(choice)
                                }
                            }
                        }
                    }
                }
            }
            .formStyle(.grouped).scrollContentBackground(.hidden)
        }
        .frame(width: 610, height: 680)
        .background(LiquidGlassSettingsBackground())
        .preferredColorScheme(.dark)
        .tint(.effectiveAccent)
        .transaction { if performance.suppressAnimations { $0.animation = nil; $0.disablesAnimations = true } }
        .onAppear {
            if let current = theme.cityscapeScene { preferredScene = current }
            gallery = .init(selectedScene: scene)
        }
    }

    private func sceneButton(_ choice: CityscapeScene) -> some View {
        let selected = choice == scene
        return Button { apply(choice) } label: {
            VStack(alignment: .leading, spacing: 7) {
                Image(choice.backdropName)
                    .resizable().scaledToFit().aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .background(.black)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                HStack {
                    Text(choice.title).font(.callout.weight(.medium))
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(selected ? Color.effectiveAccent : .secondary)
                }
                if choice.collection == .landmarks {
                    Text(choice.location).font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(9)
            .settingsChoiceSurface(selected: selected, radius: 13)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(choice.title)
        .accessibilityHint("Changes the Home background and matching theme accent.")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private func apply(_ selection: CityscapeScene) {
        guard let selected = AppTheme(rawValue: selection.rawValue) else { return }
        Defaults[.automaticSeasonalThemes] = false
        preferredScene = selection
        theme = selected
        if Defaults[.appIconFollowsTheme] {
            Defaults[.appIconVariant] = selected.matchingIcon
            selected.matchingIcon.apply()
        }
    }
}

struct PerformanceSettingsSection: View {
    @Default(.performanceMode) private var mode
    @ObservedObject private var performance = AppPerformanceManager.shared
    var body: some View {
        Section {
            Picker("Rendering mode", selection: $mode) {
                ForEach(AppPerformanceMode.allCases) { Text($0.title).tag($0) }
            }
            if mode == .automatic || (mode == .lowImpact) != performance.lowImpact {
                LabeledContent("Current mode", value: performance.lowImpact ? "Low impact" : "Balanced")
            }
        } header: {
            Text("Performance")
        } footer: {
            Text("Low impact simplifies effects and refreshes less often. Automatic adapts to battery power and Low Power Mode. All modes respect Reduce Motion.")
        }
    }
}

struct QuickActionsSettings: View {
    @Default(.quickActions) private var actions
    @ObservedObject private var manager = QuickActionsManager.shared
    @State private var shortcutName = ""

    var body: some View {
        ForEach(Array(actions.enumerated()), id: \.element.id) { index, action in
            HStack(spacing: 8) {
                Label(action.name, systemImage: action.symbol).lineLimit(1)
                Spacer(minLength: 5)
                Button { move(index, by: -1) } label: { Image(systemName: "chevron.up").glassArrowTarget() }
                    .buttonStyle(NotchPressFeedback())
                    .disabled(index == 0).accessibilityLabel("Move \(action.name) earlier")
                Button { move(index, by: 1) } label: { Image(systemName: "chevron.down").glassArrowTarget() }
                    .buttonStyle(NotchPressFeedback())
                    .disabled(index == actions.count - 1).accessibilityLabel("Move \(action.name) later")
                Button { actions.removeAll { $0.id == action.id } } label: { Image(systemName: "minus.circle") }
                    .accessibilityLabel("Remove \(action.name) from Quick Actions")
            }
            .buttonStyle(.borderless)
        }
        Button("Add app…", systemImage: "plus.app") { manager.addApplication() }
            .disabled(actions.count >= 6)
        HStack {
            if !manager.shortcutNames.isEmpty {
                Picker("Apple Shortcut", selection: $shortcutName) {
                    Text("Choose a shortcut").tag("")
                    ForEach(manager.shortcutNames, id: \.self) { Text($0).tag($0) }
                }
            } else {
                TextField("Exact name of an Apple Shortcut", text: $shortcutName)
            }
            Button("Add") { manager.addShortcut(shortcutName); shortcutName = "" }
                .disabled(shortcutName.isEmpty || actions.count >= 6)
        }
        HStack {
            Button("Refresh shortcut list") { Task { await manager.loadShortcuts() } }
                .disabled(manager.isLoading)
            if manager.isLoading { ProgressView().controlSize(.small) }
        }
        if let error = manager.errorMessage { Text(error).font(.caption).foregroundStyle(.red) }
        Text("Add up to six apps or Apple Shortcuts. They appear in the Quick Actions Home tile, which can be moved or hidden above. Shortcuts only run when you click them, and may request their own permissions.")
            .font(.caption).foregroundStyle(.secondary)
        .task { await manager.loadShortcuts() }
    }

    private func move(_ index: Int, by delta: Int) {
        guard actions.indices.contains(index + delta) else { return }
        actions.swapAt(index, index + delta)
    }
}

struct QuickActionsHomeTile: View {
    @Default(.quickActions) private var actions
    @ObservedObject private var manager = QuickActionsManager.shared
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Quick Actions", systemImage: "bolt.fill").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(actions.prefix(6)) { action in
                    Button { manager.run(action) } label: {
                        VStack(spacing: 3) {
                            if manager.runningIDs.contains(action.id) {
                                ProgressView().controlSize(.small).frame(height: 18)
                            } else if let icon = manager.icon(for: action) {
                                Image(nsImage: icon).resizable().scaledToFit().frame(width: 18, height: 18)
                            } else {
                                Image(systemName: action.symbol).frame(height: 18)
                            }
                            Text(action.name).font(.system(size: 10, weight: .medium)).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                    .liquidGlassCapsule()
                    .disabled(manager.runningIDs.contains(action.id))
                    .help("Run \(action.name)")
                    .accessibilityLabel("Run \(action.name)")
                }
            }
            if let error = manager.errorMessage {
                Text(error).font(.caption2).foregroundStyle(.red).lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .frame(width: 132, height: 130, alignment: .topLeading)
    }
}

struct AgentHistoryRows: View {
    let entries: [AgentHistoryEntry]
    var body: some View {
        LazyVStack(alignment: .leading, spacing: 8) {
            ForEach(entries) { entry in
                HStack(spacing: 8) {
                    Image(systemName: entry.state.symbol)
                        .foregroundStyle(entry.state == .completed ? Color.green : entry.state == .usageLimited ? .red : .orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.title).font(.callout.weight(.medium)).lineLimit(1)
                        Text("\(entry.provider) · \(AgentActivityTextPresentation.summary(state: entry.state, detail: ""))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 4)
                    Text(entry.endedAt, style: .time).font(.caption).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

struct AgentHistorySettings: View {
    @Default(.agentHistoryEnabled) private var enabled
    @ObservedObject private var agents = AgentStatusManager.shared
    @State private var confirmClear = false
    var body: some View {
        Section("Recent AI activity") {
            Toggle("Keep local AI activity history", isOn: $enabled)
            if agents.history.isEmpty {
                Text(enabled ? "Finished tasks will appear here." : "History is off.").foregroundStyle(.secondary)
            } else {
                ScrollView { AgentHistoryRows(entries: agents.history) }.frame(maxHeight: 180)
                Button("Clear history", role: .destructive) { confirmClear = true }
                    .confirmationDialog("Clear the local AI activity history?", isPresented: $confirmClear) {
                        Button("Clear history", role: .destructive) { agents.clearHistory() }
                    }
            }
            Text("Keeps the latest 50 outcomes on this Mac: provider, project name, times and status. No prompts, replies or full folder paths are saved. Turning this off stops new recording; use Clear history to erase existing entries.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}
