//
//  MusicSlotConfigurationView.swift
//  Notchscape
//
//  Created by Alexander on 2025-11-17.
//

import Defaults
import SwiftUI
import UniformTypeIdentifiers

struct MusicSlotConfigurationView: View {
    @Default(.musicControlSlots) private var musicControlSlots
    @ObservedObject private var musicManager = MusicManager.shared

    private let fixedSlotCount = MusicControlButton.maxSlotCount

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Slot configuration (fixed 5)
            slotConfigurationSection

            // Reset button
            HStack {
                Spacer()
                Button("Reset to Defaults") {
                    withAnimation(NotchscapeMotion.selection) {
                        musicControlSlots = MusicControlButton.defaultLayout
                    }
                }
                .buttonStyle(.borderless)
            }
        }
        .onAppear {
            ensureSlotCapacity(fixedSlotCount)
        }
        .respectsNotchscapeMotionPreference()
    }

    private var previewSection: some View {
        HStack(alignment: .top, spacing: 12) {
            HStack(spacing: 6) {
                ForEach(0..<fixedSlotCount, id: \.self) { index in
                    let slot = slotValue(at: index)
                    Group {
                        if slot != .none {
                            slotPreview(for: slot)
                                .onDrag { NSItemProvider(object: NSString(string: "slot:\(index)")) }
                        } else {
                            slotPreview(for: slot)
                        }
                    }
                    .onDrop(of: [UTType.plainText.identifier], isTargeted: nil) { providers in
                        handleDrop(providers, toIndex: index)
                    }
                    .contextMenu { slotPicker(at: index).pickerStyle(.inline) }
                    .accessibilityRepresentation { slotPicker(at: index) }
                    .help("Slot \(index + 1) · \(slot.label). Control-click to choose a control.")
                }
            }
            .padding(12)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(8)

            VStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color(NSColor.controlBackgroundColor))
                        .frame(width: 56, height: 56)

                    Image(systemName: "trash")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Color.primary)
                }
                .cornerRadius(10)
                .contentShape(RoundedRectangle(cornerRadius: 10))
                .onDrop(of: [UTType.plainText.identifier], isTargeted: nil) { providers in
                    return handleDropOnTrash(providers)
                }

                Text("Clear slot")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(width: 72)
            }
        }
    }

    private var slotConfigurationSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Layout Preview")
                    .font(.headline)
                Text("Drag to reorder or Control-click a slot to change it.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            previewSection

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Available Controls")
                    .font(.headline)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8)], spacing: 10) {
                    ForEach(MusicControlButton.pickerOptions, id: \.self) { control in
                        Button {
                            let index = musicControlSlots.firstIndex(of: .none) ?? 0
                            updateSlot(control, at: index, movingExisting: false)
                        } label: {
                            VStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color(nsColor: .controlBackgroundColor))
                                    .frame(width: 44, height: 44)
                                    .overlay {
                                        if control != .none {
                                            Image(systemName: control.iconName)
                                                .font(.system(size: control.prefersLargeScale ? 18 : 15, weight: .medium))
                                                .accessibilityHidden(true)
                                        }
                                    }
                                Text(control.label)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(NotchPressFeedback())
                        .accessibilityLabel(control.label)
                        .accessibilityHint("Places this control in the first empty slot, or replaces the first slot")
                        .onDrag {
                            NSItemProvider(object: NSString(string: "control:\(control.rawValue)"))
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func slotPreview(for slot: MusicControlButton) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(NSColor.controlBackgroundColor))
                .frame(width: 44, height: 44)

            if slot != .none {
                Image(systemName: slot.iconName)
                    .font(.system(size: slot.prefersLargeScale ? 18 : 15, weight: .medium))
                    .foregroundStyle(previewIconColor(for: slot))
                    .frame(width: 28, height: 28)
            } else {
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .foregroundStyle(.secondary)
                    .frame(width: 32, height: 32)
            }
        }
        .cornerRadius(8)
        .contentShape(RoundedRectangle(cornerRadius: 8))
    }

    private func previewIconColor(for slot: MusicControlButton) -> Color {
        switch slot {
        case .shuffle:
            return musicManager.isShuffled ? .accentColor : .primary
        case .repeatMode:
            return musicManager.repeatMode != .off ? .accentColor : .primary
        case .favorite:
            return musicManager.isFavoriteTrack ? .accentColor : .primary
        case .playPause:
            return .primary
        default:
            return .primary
        }
    }

    private func ensureSlotCapacity(_ target: Int) {
        guard target > musicControlSlots.count else { return }
        let missing = target - musicControlSlots.count
        musicControlSlots.append(contentsOf: Array(repeating: .none, count: missing))
    }

    private func slotPicker(at index: Int) -> some View {
        Picker("Music control \(index + 1)", selection: slotBinding(for: index)) {
            Text("Empty slot").tag(MusicControlButton.none)
            ForEach(MusicControlButton.pickerOptions, id: \.self) { control in
                Label(control.label, systemImage: control.iconName).tag(control)
            }
        }
    }

    private func slotBinding(for index: Int) -> Binding<MusicControlButton> {
        Binding(
            get: { slotValue(at: index) },
            set: { updateSlot($0, at: index) }
        )
    }

    private func slotValue(at index: Int) -> MusicControlButton {
        guard musicControlSlots.indices.contains(index) else { return .none }
        return musicControlSlots[index]
    }

    private func handleDrop(_ providers: [NSItemProvider], toIndex: Int) -> Bool {
        for provider in providers {
            if provider.canLoadObject(ofClass: NSString.self) {
                provider.loadObject(ofClass: NSString.self) { item, error in
                    // item may be an NSString (which conforms to NSItemProviderReading) or other reading type
                    if let nsstring = item as? NSString {
                        let raw = nsstring as String
                        DispatchQueue.main.async {
                            processDropString(raw, toIndex: toIndex)
                        }
                    } else if let str = item as? String {
                        DispatchQueue.main.async {
                            processDropString(str, toIndex: toIndex)
                        }
                    }
                }
                return true
            }
        }
        return false
    }

    private func handleDropOnTrash(_ providers: [NSItemProvider]) -> Bool {
        for provider in providers {
            if provider.canLoadObject(ofClass: NSString.self) {
                provider.loadObject(ofClass: NSString.self) { item, error in
                    if let nsstring = item as? NSString {
                        let raw = nsstring as String
                        DispatchQueue.main.async {
                            if raw.hasPrefix("slot:") {
                                // parse source slot index and clear it
                                let from = Int(raw.replacingOccurrences(of: "slot:", with: "")) ?? -1
                                guard from >= 0 && from < fixedSlotCount else { return }
                                var slots = musicControlSlots
                                if from < slots.count {
                                    slots[from] = .none
                                    musicControlSlots = slots
                                }
                            }
                        }
                    } else if let str = item as? String {
                        DispatchQueue.main.async {
                            if str.hasPrefix("slot:") {
                                let from = Int(str.replacingOccurrences(of: "slot:", with: "")) ?? -1
                                guard from >= 0 && from < fixedSlotCount else { return }
                                var slots = musicControlSlots
                                if from < slots.count {
                                    slots[from] = .none
                                    musicControlSlots = slots
                                }
                            }
                        }
                    }
                }
                return true
            }
        }
        return false
    }

    private func processDropString(_ raw: String, toIndex: Int) {
        if raw.hasPrefix("slot:") {
            let from = Int(raw.replacingOccurrences(of: "slot:", with: "")) ?? -1
            guard from >= 0 && from < fixedSlotCount else { return }
            var slots = musicControlSlots
            if from < slots.count && toIndex < slots.count {
                slots.swapAt(from, toIndex)
                musicControlSlots = slots
            }
        } else if raw.hasPrefix("control:") {
            let val = raw.replacingOccurrences(of: "control:", with: "")
            if let control = MusicControlButton(rawValue: val) {
                updateSlot(control, at: toIndex)
            }
        }
    }

    private func updateSlot(_ value: MusicControlButton, at index: Int, movingExisting: Bool = true) {
        guard (0..<fixedSlotCount).contains(index) else { return }
        var slots = musicControlSlots
        if index >= slots.count {
            slots.append(contentsOf: Array(repeating: .none, count: index - slots.count + 1))
        }
        guard slots[index] != value else { return }
        // Move the control in one preference write so the player never renders
        // a transient layout with the control missing during a reassignment.
        if movingExisting, value != .none, let previous = slots.firstIndex(of: value) {
            slots[previous] = .none
        }
        slots[index] = value
        musicControlSlots = slots
    }
}
