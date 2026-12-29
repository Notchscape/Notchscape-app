import Defaults
import SwiftUI

/// Desktop decoration is independent of menu themes and starts only by choice.
struct DesktopSnowSettings: View {
    @ObservedObject private var snow = DesktopSnowManager.shared
    @Default(.desktopSnowSeason) private var seasonID
    @Default(.desktopSnowPointerSweep) private var pointerSweep
    @Default(.desktopSnowPileLayouts) private var pileLayouts
    @Default(.desktopSnowMatchWallpaper) private var matchWallpaper
    @Default(.desktopSnowWallpaperSelections) private var wallpaperSelections
    @ObservedObject private var wallpapers = NotchWallpaperManager.shared
    @State private var showsSceneEditor = false
    @State private var showsPreview = false
    @State private var showsPileEditor = false
    private var season: DesktopSnowSeason { DesktopSnowSeason(rawValue: seasonID) ?? .winterDawn }

    @Default(.desktopSnowEnabled) private var enabled
    @Default(.desktopWeatherFollowsForecast) private var followsForecast
    @Default(.desktopSnowDesktopSnowman) private var desktopSnowman
    @Default(.desktopSnowIntensity) private var intensity
    @Default(.desktopSnowSpeed) private var speed
    @Default(.desktopSnowWind) private var wind
    @Default(.desktopSnowAccumulation) private var accumulation
    @Default(.desktopSnowFullBottom) private var fullBottom
    @Default(.desktopChristmasLights) private var christmasLights
    @Default(.desktopSnowWindowEdges) private var windowEdges
    @Default(.desktopSnowAllDisplays) private var allDisplays
    @Default(.desktopSnowHomeWidgets) private var homeWidgets
    @Default(.desktopSnowHomeSnowman) private var homeSnowman
    @Default(.desktopSnowMoundHeight) private var moundHeight
    @Default(.desktopSnowMoundWidth) private var moundWidth
    @Default(.desktopSnowMoundSpacing) private var moundSpacing

    var body: some View {
        Section {
            Toggle(isOn: $enabled) {
                Label(followsForecast || !season.isSnow ? "Show desktop weather" : "Let it snow",
                      systemImage: followsForecast || !season.isSnow ? "cloud.sun" : "snowflake")
            }
            Toggle(isOn: $followsForecast) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Follow local weather").font(.body)
                    if followsForecast {
                        Text("Uses your Weather location. Effects pause when there’s no rain or snow.")
                            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if !followsForecast {
                Picker("Season", selection: Binding(get: { seasonID }, set: selectSeason)) {
                    ForEach(DesktopSnowSeason.allCases) { choice in Text(choice.title).tag(choice.rawValue) }
                }
            }
            if season == .holidayNight {
                Picker("Christmas lights", selection: $christmasLights) {
                    ForEach(DesktopChristmasLights.allCases, id: \.self) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                if christmasLights != .off {
                    DesktopChristmasLightString(mode: christmasLights)
                        .frame(height: 22)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                if !followsForecast, let description = season.snowDescription {
                    Text(description).font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 8) {
                    Button("Preview…", systemImage: "eye") { showsPreview = true }.notchGlassButton()
                    Button("Arrange Scenery…", systemImage: "square.on.square.dashed") { showsSceneEditor = true }.notchGlassButton()
                }
            }
            wallpaperControls

            if season.isSnow {
                DisclosureGroup("Snow decorations") {
                    Toggle("Snowman on Desktop", isOn: $desktopSnowman)
                    Toggle("Snow on Home widgets", isOn: $homeWidgets)
                    Toggle("Snowman on Home", isOn: $homeSnowman)
                        .disabled(!homeWidgets)
                }
            }

            if enabled {
                Text(snow.statusText).font(.caption).foregroundStyle(.secondary)
                LabeledContent(intensityTitle) {
                    GlassSettingsSlider(value: $intensity, in: 0.15...1)
                        .frame(width: 170)
                        .accessibilityLabel(intensityTitle)
                        .accessibilityValue("\(Int((intensity * 100).rounded())) percent")
                    Text(intensity < 0.4 ? "Light" : intensity < 0.75 ? "Steady" : "Heavy")
                        .font(.callout).foregroundStyle(.secondary).frame(width: 52, alignment: .trailing)
                }
                if season.canSettle {
                    Toggle(season.isSnow ? "Let snow settle" : "Let piles form", isOn: $accumulation)
                    if season.isSnow {
                        Toggle("Cover the full bottom edge", isOn: $fullBottom)
                            .disabled(!accumulation)
                    }
                    Toggle("Settle on windows, the Dock and desktop widgets", isOn: $windowEdges)
                        .disabled(!accumulation)
                    Toggle("Sweep piles with the pointer", isOn: $pointerSweep).disabled(!accumulation)
                    Text("Sweep near a pile to scatter it while clicks still pass through. Buildup can fall from moving windows onto surfaces below.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            if season.canSettle {
                DisclosureGroup(season == .mapleAir ? "Leaf piles" : "Pile shape and buildup") {
                    Button("Arrange Bottom Piles…", systemImage: "slider.horizontal.3") {
                        showsPileEditor = true
                    }.notchGlassButton()
                    Text("Set the bottom buildup limit and base depth, or place individual piles.")
                        .font(.caption).foregroundStyle(.secondary)
                    LabeledContent("Automatic pile height") {
                        GlassSettingsSlider(value: $moundHeight, in: 0.4...2)
                            .frame(width: 180)
                            .accessibilityLabel("Automatic pile height")
                            .accessibilityValue("\(moundHeight.formatted(.number.precision(.fractionLength(1)))) times")
                        Text(moundHeight < 0.75 ? "Low" : moundHeight > 1.5 ? "Tall" : "Natural")
                            .font(.callout).foregroundStyle(.secondary).frame(width: 54, alignment: .trailing)
                    }
                    LabeledContent("Automatic pile width") {
                        GlassSettingsSlider(value: $moundWidth, in: 0.5...2)
                            .frame(width: 180)
                            .accessibilityLabel("Automatic pile width")
                            .accessibilityValue("\(moundWidth.formatted(.number.precision(.fractionLength(1)))) times")
                        Text(moundWidth < 0.8 ? "Narrow" : moundWidth > 1.5 ? "Wide" : "Natural")
                            .font(.callout).foregroundStyle(.secondary).frame(width: 54, alignment: .trailing)
                    }
                    LabeledContent("Automatic pile spacing") {
                        GlassSettingsSlider(value: $moundSpacing, in: 0.5...2)
                            .frame(width: 180)
                            .accessibilityLabel("Automatic pile spacing")
                            .accessibilityValue("\(moundSpacing.formatted(.number.precision(.fractionLength(1)))) times")
                        Text(moundSpacing < 0.8 ? "Closer" : moundSpacing > 1.5 ? "Farther" : "Natural")
                            .font(.callout).foregroundStyle(.secondary).frame(width: 54, alignment: .trailing)
                    }
                    HStack {
                        Button("Reset pile style", systemImage: "arrow.counterclockwise") {
                            snow.resetMoundStyle()
                        }
                        .notchGlassButton()
                        Spacer()
                        Button(snow.isEditing ? "Finish editing" : "Brush Settled Piles…", systemImage: snow.isEditing ? "checkmark" : "hand.draw") {
                            if snow.isEditing { snow.endEditing() }
                            else { snow.beginEditing() }
                        }
                        .notchGlassButton()
                        .disabled(!snow.isEditing && (!snow.isRunning || !accumulation))
                    }
                }
            }

            if enabled {
                DisclosureGroup("Weather options") {
                    LabeledContent("Fall speed") {
                        GlassSettingsSlider(value: $speed, in: 0.5...1.8)
                            .frame(width: 180)
                            .accessibilityLabel("Particle speed")
                            .accessibilityValue("\(speed.formatted(.number.precision(.fractionLength(1)))) times")
                        Text("\(speed.formatted(.number.precision(.fractionLength(1))))×")
                            .font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                            .frame(width: 54, alignment: .trailing)
                    }
                    LabeledContent("Breeze") {
                        GlassSettingsSlider(value: $wind, in: -1...1)
                            .frame(width: 180)
                            .accessibilityLabel("Wind")
                            .accessibilityValue(wind.formatted(.number.precision(.fractionLength(1))))
                        Text(wind.formatted(.number.precision(.fractionLength(1))))
                            .font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                            .frame(width: 54, alignment: .trailing)
                    }
                    Toggle("Show on all enabled displays", isOn: $allDisplays)
                }
                HStack {
                    Button("Clear Settled Buildup", systemImage: "wind") {
                        DesktopSnowManager.shared.clearSnow()
                    }.notchGlassButton().disabled(!season.canSettle)
                    Spacer()
                    Button(season.isSnow ? "Stop snow" : "Stop weather", systemImage: "snowflake.slash") { enabled = false }
                        .notchGlassButton()
                }
            }
        } header: {
            Text("Desktop Snow & Seasons")
        } footer: {
            Text("Clicks pass through during normal use. The effect pauses on lock, sleep, Presentation mode and Reduce Motion.")
        }
        .sheet(isPresented: $showsSceneEditor) { DesktopSnowSceneryEditor(theme: seasonID) }
        .sheet(isPresented: $showsPreview) {
            DesktopSnowSeasonPreview(season: season, amount: intensity, speed: speed, wind: wind, showsSnowman: desktopSnowman)
        }
        .sheet(isPresented: $showsPileEditor) {
            let current = season
            DesktopSnowPileEditor(season: current, layout: pileLayouts[current.rawValue] ?? .init()) {
                pileLayouts[current.rawValue] = $0
            }
        }
    }

    private var wallpaperControls: some View {
        DisclosureGroup("Mac Desktop Wallpaper") {
            if let wallpaper = selectedWallpaper(for: season) {
                Picker("Wallpaper", selection: Binding(get: { wallpaper.id }, set: selectWallpaper)) {
                    ForEach(season.wallpapers) { Text($0.name).tag($0.id) }
                }
                WallpaperThumbnail(url: wallpaper.previewURL)
                    .frame(height: 112)
                    .clipShape(.rect(cornerRadius: 10))
                    .accessibilityLabel(wallpaper.name)
                if let attribution = wallpaper.attribution {
                    Link(attribution.credit, destination: attribution.pageURL)
                        .font(.caption)
                }
                Toggle("Change wallpaper with the season", isOn: Binding(get: { matchWallpaper }, set: setWallpaperMatching))
                Text("Applies to your Mac desktop using the display selected in Wallpapers.")
                    .font(.caption).foregroundStyle(.secondary)
                HStack {
                    Button("Apply Wallpaper") { wallpapers.apply(wallpaper) }.disabled(wallpapers.busy)
                    if wallpapers.canUndo { Button("Undo Wallpaper Change") { wallpapers.undo() }.disabled(wallpapers.busy) }
                }
                if let status = wallpapers.status { Text(status).font(.caption).foregroundStyle(.secondary) }
            }
        }
    }

    private var intensityTitle: String {
        if season.isSnow { return "Snowfall" }
        if season.isRain { return "Rainfall" }
        return "Particles"
    }

    private func selectedWallpaper(for season: DesktopSnowSeason) -> Wallpaper? {
        let choices = season.wallpapers
        return choices.first { $0.id == wallpaperSelections[season.rawValue] } ?? choices.first
    }

    private func selectSeason(_ id: String) {
        guard seasonID != id, let choice = DesktopSnowSeason(rawValue: id) else { return }
        seasonID = id
        if matchWallpaper, let wallpaper = selectedWallpaper(for: choice) { wallpapers.applySeasonal(wallpaper) }
    }

    private func selectWallpaper(_ id: String) {
        guard let wallpaper = season.wallpapers.first(where: { $0.id == id }) else { return }
        wallpaperSelections[season.rawValue] = id
        if matchWallpaper { wallpapers.applySeasonal(wallpaper) }
    }

    private func setWallpaperMatching(_ enabled: Bool) {
        matchWallpaper = enabled
        if !enabled { wallpapers.cancelSeasonalWallpaper() }
        else if let wallpaper = selectedWallpaper(for: season) { wallpapers.applySeasonal(wallpaper) }
    }
}

private struct DesktopSnowPileEditor: View {
    let season: DesktopSnowSeason
    let save: (DesktopSnowPileLayout) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var layout: DesktopSnowPileLayout
    @State private var selected = 0

    init(season: DesktopSnowSeason, layout: DesktopSnowPileLayout, save: @escaping (DesktopSnowPileLayout) -> Void) {
        self.season = season
        self.save = save
        var options = DesktopSnowOptions()
        layout.apply(to: &options)
        let bounded = options.bounded
        _layout = State(initialValue: .init(limit: bounded.bottomLimit, baseDepth: bounded.baseDepth,
                                           placed: bounded.customBottomLayout, mounds: bounded.authoredMounds))
    }

    private var availableHeight: Double { max(0, layout.limit - layout.baseDepth) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Bottom Piles").font(.title2.bold())
                Text(season.title).foregroundStyle(.secondary)
            }
            preview.frame(height: 152)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    GlassSegments(title: "Placement", selection: $layout.placed, options: [false, true]) { $0 ? "Place Piles" : "Automatic" }
                    pointSlider("Maximum buildup", value: Binding(get: { layout.limit }, set: {
                        layout.limit = $0
                        layout.baseDepth = min(layout.baseDepth, $0)
                    }), upperBound: DesktopSnowPolicy.maximumBottomLimit)
                    pointSlider("Base layer", value: $layout.baseDepth, upperBound: min(layout.limit, DesktopSnowPolicy.maximumBaseDepth))
                    if layout.placed {
                        HStack {
                            Button("Add Pile", systemImage: "plus", action: addPile)
                                .disabled(layout.mounds.count >= DesktopSnowPolicy.maximumAuthoredMounds || availableHeight == 0)
                            Spacer()
                            Button("Remove Pile", systemImage: "minus", action: removePile)
                                .disabled(!layout.mounds.indices.contains(selected))
                        }
                        if let mound = layout.mounds.indices.contains(selected) ? selected : nil {
                            Picker("Selected pile", selection: $selected) {
                                ForEach(layout.mounds.indices, id: \.self) { Text("Pile \($0 + 1)").tag($0) }
                            }
                            percentSlider("Position from left", value: moundValue(\.center, at: mound), range: 0...1)
                            percentSlider("Width", value: moundValue(\.width, at: mound, range: 0.01...1), range: 0.01...1)
                            pointSlider("Height above base", value: moundValue(\.height, at: mound, range: 0...availableHeight), upperBound: availableHeight)
                        } else {
                            Text(availableHeight == 0 ? "Raise maximum buildup or lower the base to make room for piles."
                                 : "Add a pile and drag its handle, or set its position and height with the sliders.")
                                .font(.callout).foregroundStyle(.secondary)
                        }
                    } else {
                        Text("Falling particles build up naturally to the maximum. A base of 0 pt leaves the screen edge clear until they settle.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                }
                .padding(12)
                .background(.quaternary.opacity(0.35), in: .rect(cornerRadius: 12))
            }
            .scrollBounceBehavior(.basedOnSize)
            HStack {
                Button("Reset") { layout = .init(); selected = 0 }
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Apply") { save(layout); dismiss() }.keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(minWidth: 408, idealWidth: 530, maxWidth: 640,
               minHeight: 438, idealHeight: 550, maxHeight: 680)
    }

    private var preview: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let inset: CGFloat = 15
            let width = max(1, size.width - inset * 2)
            let baseline = size.height - 15
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: season.previewColors, startPoint: .top, endPoint: .bottom)
                Canvas { context, _ in
                    var options = DesktopSnowOptions()
                    layout.apply(to: &options)
                    let bank = DesktopSnowBank(surface: .init(id: 1, kind: .bottom, left: 0, right: width, y: 0),
                        heights: Array(repeating: layout.placed ? 0 : layout.limit * 0.3, count: max(1, Int(width / 12))))
                    let mounds = DesktopSnowPolicy.moundSilhouettes(for: bank, options: options)
                    let transform = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: inset, ty: baseline)
                    let path = Path(DesktopSnowMound.filledPath(for: mounds)).applying(transform)
                    context.fill(path, with: .color(Color(nsColor: season.bankTint)))
                    let edge = Path { path in
                        path.move(to: CGPoint(x: inset, y: baseline))
                        path.addLine(to: CGPoint(x: inset + width, y: baseline))
                    }
                    context.stroke(edge, with: .color(.white.opacity(0.48)), lineWidth: 1)
                }.accessibilityHidden(true)
                if layout.placed {
                    ForEach(layout.mounds.indices, id: \.self) { index in
                        let mound = layout.mounds[index]
                        Button {
                            selected = index
                        } label: {
                            Image(systemName: "circle.circle.fill")
                                .font(.system(size: 16))
                                .foregroundStyle(index == selected ? Color.accentColor : .white, .black.opacity(0.68))
                                .frame(width: 28, height: 28)
                                .contentShape(Rectangle())
                        }
                            .buttonStyle(NotchPressFeedback())
                            .simultaneousGesture(DragGesture(coordinateSpace: .named("pilePreview")).onChanged { value in
                                guard layout.mounds.indices.contains(index) else { return }
                                selected = index
                                layout.mounds[index].center = min(1, max(0, (value.location.x - inset) / width))
                                layout.mounds[index].height = min(availableHeight, max(0, baseline - value.location.y - layout.baseDepth))
                            })
                            .accessibilityLabel("Snow pile \(index + 1)")
                            .accessibilityValue("Position \(Int(mound.center * 100)) percent")
                            .accessibilityAddTraits(index == selected ? [.isSelected] : [])
                            .position(x: inset + mound.center * width,
                                      y: baseline - layout.baseDepth - min(mound.height, availableHeight))
                    }
                }
            }
            .coordinateSpace(name: "pilePreview")
            .clipShape(.rect(cornerRadius: 12))
        }
    }

    private func moundValue(_ key: WritableKeyPath<DesktopSnowAuthoredMound, Double>, at index: Int,
                            range: ClosedRange<Double> = 0...1) -> Binding<Double> {
        Binding(get: {
            guard layout.mounds.indices.contains(index) else { return range.lowerBound }
            return min(range.upperBound, max(range.lowerBound, layout.mounds[index][keyPath: key]))
        }, set: { value in
            guard layout.mounds.indices.contains(index) else { return }
            layout.mounds[index][keyPath: key] = value
        })
    }

    private func pointSlider(_ title: String, value: Binding<Double>, upperBound: Double) -> some View {
        let detail = "\(Int(value.wrappedValue.rounded())) pt"
        return HStack {
            sliderTitle(title)
            GlassSettingsSlider(value: Binding(get: { value.wrappedValue }, set: { value.wrappedValue = $0.rounded() }), in: 0...max(1, upperBound))
                .accessibilityLabel(title).accessibilityValue(detail).disabled(upperBound < 1)
            Text(detail)
                .monospacedDigit().foregroundStyle(.secondary).frame(width: 50, alignment: .trailing)
                .accessibilityHidden(true)
        }
    }

    private func percentSlider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        let detail = value.wrappedValue.formatted(.percent.precision(.fractionLength(0)))
        return HStack {
            sliderTitle(title)
            GlassSettingsSlider(value: value, in: range).accessibilityLabel(title).accessibilityValue(detail)
            Text(detail)
                .monospacedDigit().foregroundStyle(.secondary).frame(width: 50, alignment: .trailing)
                .accessibilityHidden(true)
        }
    }

    private func sliderTitle(_ title: String) -> some View {
        Text(title).frame(width: 124, alignment: .leading).accessibilityHidden(true)
    }

    private func addPile() {
        let centers = ([0.5, 0.24, 0.76] + (1..<20).map { Double($0) / 20 })
        let center = centers.max { lhs, rhs in
            let a = layout.mounds.map { abs($0.center - lhs) }.min() ?? 1
            let b = layout.mounds.map { abs($0.center - rhs) }.min() ?? 1
            return a < b
        } ?? 0.5
        layout.mounds.append(.init(center: center, width: 0.14, height: min(16, availableHeight)))
        selected = layout.mounds.count - 1
    }

    private func removePile() {
        guard layout.mounds.indices.contains(selected) else { return }
        layout.mounds.remove(at: selected)
        selected = max(0, min(selected, layout.mounds.count - 1))
    }
}

struct DesktopSnowSeasonPreview: View {
    let season: DesktopSnowSeason
    let amount: Double
    let speed: Double
    let wind: Double
    let showsSnowman: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var performance = AppPerformanceManager.shared
    @State private var start = Date()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(season.title).font(.title2.bold())
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            let paused = reduceMotion || performance.suppressAnimations
            TimelineView(.animation(minimumInterval: 1.0 / 15, paused: paused)) { timeline in
                Canvas { context, size in
                    let elapsed = paused ? 0 : timeline.date.timeIntervalSince(start)
                    let count = Int(12 + 44 * DesktopSnowPolicy.clamp(amount, 0...1, fallback: 0.5))
                    for index in 0..<count {
                        let phase = Double(index)
                        let fall = (25 + phase.truncatingRemainder(dividingBy: 19)) * speed * season.speedMultiplier
                        let y = positiveRemainder(phase * 47 + elapsed * fall, size.height)
                        let x = positiveRemainder(phase * 87 + elapsed * wind * 40 + sin(y / 45 + phase) * 8, size.width)
                        let diameter = 2 + phase.truncatingRemainder(dividingBy: 4)
                        let rect = CGRect(origin: CGPoint(x: x, y: y), size: season.particleSize(diameter: diameter, variant: index))
                        context.fill(Path(season.particlePath(in: rect, variant: index)), with: .color(Color(nsColor: season.tint(variant: index)).opacity(0.88)))
                    }
                }
            }
            .background(LinearGradient(colors: season.previewColors, startPoint: .top, endPoint: .bottom), in: .rect(cornerRadius: 14))
            .overlay(alignment: .bottomTrailing) {
                if season.isSnow && showsSnowman {
                    SeasonalSnowmanDecoration(color: Color(nsColor: season.snowmanScarf))
                        .frame(width: 44, height: 55)
                        .padding(12)
                }
            }
            .clipShape(.rect(cornerRadius: 14))
            .accessibilityLabel("Preview of \(season.title)")
            Text("This preview won’t change your desktop.").font(.callout).foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(minWidth: 360, idealWidth: 450, maxWidth: 560,
               minHeight: 260, idealHeight: 290, maxHeight: 410)
    }

    private func positiveRemainder(_ value: Double, _ divisor: Double) -> Double {
        guard value.isFinite, divisor > 0 else { return 0 }
        let remainder = value.truncatingRemainder(dividingBy: divisor)
        return remainder < 0 ? remainder + divisor : remainder
    }
}

/// Compact native control palette for the transient desktop snow editor.
/// The desktop surface itself is hosted by the manager and remains click-through
/// whenever edit mode is not active.
struct DesktopSnowEditorToolbar: View {
    @ObservedObject var snow: DesktopSnowManager

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "snowflake")
                    .font(.headline)
                    .foregroundStyle(.tint)
                Text("Edit Snow Piles")
                    .font(.headline)
                Spacer()
                Button("Done", systemImage: "checkmark") { snow.endEditing() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.cancelAction)
            }

            GlassSegments(title: "Snow brush", selection: $snow.editTool, options: DesktopSnowBrushTool.allCases) { $0.rawValue.capitalized }

            HStack(spacing: 10) {
                Image(systemName: "circle.dotted").foregroundStyle(.secondary)
                GlassSettingsSlider(value: $snow.editBrushRadius, in: 12...90)
                    .accessibilityLabel("Snow brush size")
                Text("\(Int(snow.editBrushRadius.rounded())) pt")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 42, alignment: .trailing)
            }

            HStack(spacing: 8) {
                Text("Edit mode captures the pointer. Done, Escape, app switch, or 2 minutes idle exits. Changes clear when snow stops or the app relaunches.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button("Show canvas", systemImage: "viewfinder") { snow.focusEditingCanvas() }
                    .buttonStyle(.bordered)
            }
        }
        .padding(16)
        .frame(width: 420, height: 190, alignment: .topLeading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Desktop snow editing controls")
    }
}
