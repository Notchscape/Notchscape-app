import SwiftUI

/// A native, searchable Home dashboard for the configured Home Assistant
/// entities. Entity commands remain owned by the connection model.
struct HomeAssistantDashboardView: View {
    @ObservedObject var model: NotchHomeAssistant
    var compact = false
    @State private var section: DashboardSection = .all
    @State private var searchText = ""
    @State private var appliedQuery = ""

    private enum DashboardSection: String, CaseIterable, Identifiable {
        case all = "All"
        case favorites = "Favorites"
        case rooms = "Rooms"
        var id: Self { self }
    }

    private var searchedEntities: [HAEntity] {
        let query = appliedQuery
        guard !query.isEmpty else { return model.entities }
        return model.entities.filter { entity in
            let room = model.roomNames[entity.id] ?? ""
            return [entity.title, entity.id, entity.domain, entity.displayState, room]
                .contains { $0.localizedStandardContains(query) }
        }
    }

    private var visibleEntities: [HAEntity] {
        switch section {
        case .all, .rooms: searchedEntities
        case .favorites: searchedEntities.filter { model.favoriteIDs.contains($0.id) }
        }
    }

    private func roomGroups(for entities: [HAEntity]) -> [(name: String, entities: [HAEntity])] {
        let grouped = Dictionary(grouping: entities) { entity in
            let room = model.roomNames[entity.id]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return room.isEmpty ? "Other Devices" : room
        }
        return grouped.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            .map { ($0, grouped[$0, default: []]) }
    }

    var body: some View {
        let entities = visibleEntities
        VStack(alignment: .leading, spacing: 12) {
            // Both parent surfaces already have a Refresh button and connection status.
            if !compact { filters(count: entities.count) }

            ScrollView {
                // On a short notch, allow search and filters to scroll out of the
                // way. The device list still gets the entire available viewport.
                VStack(spacing: 6) {
                    if compact { filters(count: entities.count) }
                    if entities.isEmpty {
                        emptyState
                    } else {
                        devices(entities)
                    }
                }
            }
        }
        .padding(.horizontal, compact ? 10 : 14)
        .padding(.bottom, compact ? 0 : 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Home Assistant dashboard")
        .task(id: searchText) {
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            do {
                if !query.isEmpty { try await Task.sleep(for: .milliseconds(100)) }
                try Task.checkCancellation()
                appliedQuery = query
            } catch is CancellationError {
                // A newer keystroke superseded this filter.
            } catch { }
        }
    }

    private func filters(count: Int) -> some View {
        HStack(spacing: 12) {
            searchField(count: count)
            GlassSegments(title: "Devices", selection: $section, options: DashboardSection.allCases) { $0.rawValue }
                .frame(minWidth: 224, idealWidth: 260, maxWidth: 320)
                .accessibilityHint("Filter the dashboard by all devices, favorites, or rooms.")
        }
    }

    private func devices(_ entities: [HAEntity]) -> some View {
        LazyVGrid(columns: compact ? [GridItem(.flexible())] : [GridItem(.adaptive(minimum: 190), spacing: 12)],
                  alignment: .leading, spacing: compact ? 6 : 12) {
            if section == .rooms {
                ForEach(roomGroups(for: entities), id: \.name) { group in
                    Section {
                        deviceCards(group.entities)
                    } header: {
                        roomHeader(group.name, count: group.entities.count)
                    }
                }
            } else {
                deviceCards(entities)
            }
        }
        .padding(.vertical, 2)
    }

    private func searchField(count: Int) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
            TextField(compact ? "Search devices" : "Search devices or rooms", text: $searchText)
                .textFieldStyle(.plain)
                .accessibilityLabel("Search Home Assistant devices and rooms")
            if !compact {
                Text("\(count) device\(count == 1 ? "" : "s")")
                    .font(.callout.monospacedDigit()).foregroundStyle(.secondary).fixedSize()
            }
            if !searchText.isEmpty {
                Button { searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill").compactMenuHitTarget(width: 24, height: 24)
                }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Clear device search")
            }
        }
        .padding(.horizontal, 11)
        .frame(minHeight: 34)
        .standardMaterialPanel(tint: .clear, cornerRadius: 17)
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: searchText.isEmpty ? "switch.2" : "magnifyingglass")
                .font(.title2).foregroundStyle(.secondary)
            Text(searchText.isEmpty ? (section == .favorites ? "No Favorites Yet" : "No Devices") : "No Matches")
                .font(.subheadline.weight(.semibold))
            Text(searchText.isEmpty
                 ? (section == .favorites ? "Select a device’s star to keep it here." : "Refresh to discover devices from your Home Assistant server.")
                 : "Try a different device, room, or entity name.")
                .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
            if !searchText.isEmpty {
                Button("Clear Search") { searchText = "" }
            } else if section == .favorites {
                Button("Show All Devices") { section = .all }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: compact ? 50 : 160)
        .standardMaterialPanel(tint: .clear, cornerRadius: 16)
    }

    private func roomHeader(_ title: String, count: Int) -> some View {
        HStack(spacing: 6) {
            Text(title).font(.subheadline.weight(.semibold))
            Text("\(count)").font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
    }

    private func deviceCards(_ entities: [HAEntity]) -> some View {
        ForEach(entities) { entity in
            HomeAssistantDeviceCard(
                model: model,
                entity: entity,
                room: model.roomNames[entity.id],
                isFavorite: model.favoriteIDs.contains(entity.id),
                busy: model.busy,
                compact: compact
            )
        }
    }
}

private struct HomeAssistantDeviceCard: View {
    let model: NotchHomeAssistant
    let entity: HAEntity
    let room: String?
    let isFavorite: Bool
    let busy: Bool
    let compact: Bool
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var confirmUnlock = false
    @State private var confirmOpenCover = false

    private var isAvailable: Bool { entity.isAvailable }
    private var isOn: Bool { ["on", "open", "opening", "playing"].contains(entity.state.lowercased()) }
    private var roomLabel: String {
        guard let room else { return entity.domain.capitalized }
        let trimmed = room.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? entity.domain.capitalized : trimmed
    }

    var body: some View {
        Group {
            if compact {
                HStack(spacing: 12) {
                    identity
                    status.frame(width: 112, alignment: .leading)
                    action.frame(width: 140)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    identity.frame(minHeight: 46, alignment: .top)
                    status
                    action.frame(minHeight: 36)
                }
                .padding(12)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .standardMaterialPanel(cornerRadius: compact ? 12 : 16)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(entity.title))
        .confirmationDialog("Unlock \(entity.title)?", isPresented: $confirmUnlock, titleVisibility: .visible) {
            Button("Unlock", role: .destructive) { Task { await model.setLock(entity, locked: false) } }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Unlocking this device may affect your home’s security.")
        }
        .confirmationDialog("Open \(entity.title)?", isPresented: $confirmOpenCover, titleVisibility: .visible) {
            Button("Open Cover") { Task { await model.setCover(entity, open: true) } }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Make sure the area is clear before opening this cover.")
        }
    }

    private var identity: some View {
        HStack(alignment: compact ? .center : .top, spacing: 8) {
            Image(systemName: entity.icon)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(iconColor)
                .frame(width: 30, height: 30)
                .background(iconColor.opacity(0.13), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(entity.title).font(.body.weight(.semibold)).lineLimit(compact ? 1 : 2)
                    .help(entity.title)
                Text(roomLabel)
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button { model.toggleFavorite(entity.id) } label: {
                Image(systemName: isFavorite ? "star.fill" : "star")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(isFavorite ? (colorScheme == .light ? Color.primary : .yellow) : Color.secondary)
                    .compactMenuHitTarget()
            }
            .buttonStyle(.plain)
            .help(isFavorite ? "Remove from Favorites" : "Add to Favorites")
            .accessibilityLabel(isFavorite ? "Remove \(entity.title) from Favorites" : "Add \(entity.title) to Favorites")
            .accessibilityAddTraits(isFavorite ? .isSelected : [])
        }
    }

    private var status: some View {
        HStack(spacing: 6) {
            if isAvailable {
                Circle().fill(isOn ? Color.green : Color.secondary.opacity(0.65))
                    .frame(width: 7, height: 7).accessibilityHidden(true)
            } else {
                Image(systemName: "exclamationmark.circle").foregroundStyle(.secondary).accessibilityHidden(true)
            }
            Text(isAvailable ? entity.displayState : "Unavailable")
                .font(.callout).foregroundStyle(.primary).lineLimit(2)
                .accessibilityLabel("Status: \(isAvailable ? entity.displayState : "Unavailable")")
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var action: some View {
        if !isAvailable {
            Color.clear.frame(height: 0).accessibilityHidden(true)
        } else if entity.canToggle {
            Button {
                Task { await model.activate(entity) }
            } label: {
                Label(isOn ? "Turn Off" : "Turn On", systemImage: isOn ? "power.circle.fill" : "power")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(busy)
            .accessibilityHint("Changes the state of \(entity.title)")
        } else if entity.domain == "scene" {
            Button { Task { await model.activate(entity) } } label: {
                Label("Activate Scene", systemImage: "sparkles").frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered).disabled(busy)
        } else if entity.domain == "climate", let temperature = entity.attributes.temperature {
            HStack(spacing: 8) {
                Button { Task { await model.changeTemperature(entity, increment: false) } } label: {
                    Image(systemName: "minus").frame(width: 28, height: 28)
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("Decrease target temperature")
                .disabled(busy)
                Text("\(temperature, format: .number.precision(.fractionLength(0...1)))°")
                    .font(.system(.callout, design: .rounded).weight(.semibold)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.85)
                    .frame(maxWidth: .infinity).accessibilityLabel("Target temperature")
                    .accessibilityValue("\(temperature, format: .number.precision(.fractionLength(0...1))) degrees")
                Button { Task { await model.changeTemperature(entity, increment: true) } } label: {
                    Image(systemName: "plus").frame(width: 28, height: 28)
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("Increase target temperature")
                .disabled(busy)
            }
        } else if entity.domain == "lock" {
            if entity.state.lowercased() == "locked" {
                Button { confirmUnlock = true } label: {
                    Label("Unlock", systemImage: "lock.open").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered).disabled(busy)
            } else {
                Button { Task { await model.setLock(entity, locked: true) } } label: {
                    Label("Lock", systemImage: "lock.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered).disabled(busy)
            }
        } else if entity.domain == "cover" {
            if ["open", "opening"].contains(entity.state.lowercased()) {
                Button { Task { await model.setCover(entity, open: false) } } label: {
                    Label("Close", systemImage: "arrow.down.to.line").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered).disabled(busy)
            } else {
                Button { confirmOpenCover = true } label: {
                    Label("Open", systemImage: "arrow.up.to.line").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered).disabled(busy)
            }
        } else if entity.domain == "media_player" {
            let playing = entity.state.lowercased() == "playing"
            Button { Task { await model.setMediaPlayback(entity, playing: !playing) } } label: {
                Label(playing ? "Pause" : "Play", systemImage: playing ? "pause.fill" : "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered).disabled(busy)
        } else {
            Label("Status only", systemImage: "info.circle")
                .font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var iconColor: Color {
        guard isAvailable else { return .secondary }
        if contrast == .increased { return .primary }
        if isOn { return .green }
        switch entity.domain {
        case "light": return .yellow
        case "climate": return .orange
        case "lock": return entity.state.lowercased() == "locked" ? .green : .orange
        default: return .accentColor
        }
    }
}
