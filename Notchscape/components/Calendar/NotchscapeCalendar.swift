//
//  NotchscapeCalendar.swift
//  Notchscape
//
//  Created by Harsh Vardhan  Goswami  on 08/09/24.
//

import Defaults
import SwiftUI

struct Config: Equatable {
    //    var count: Int = 10  // 3 days past + today + 7 days future
    var past: Int = 7
    var future: Int = 14
    var steps: Int = 1  // Each step is one day
    var spacing: CGFloat = 0
    var showsText: Bool = true
    var offset: Int = 2  // Number of dates to the left of the selected date
}

struct WheelPicker: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var performance = AppPerformanceManager.shared
    @Binding var selectedDate: Date
    @State private var scrollPosition: Int?
    @State private var haptics: Bool = false
    @State private var byClick: Bool = false
    let config: Config
    @Default(.appTheme) private var appTheme
    @Default(.useCustomAccentColor) private var useCustomAccentColor
    @Default(.customAccentColorData) private var customAccentColorData

    var body: some View {
        GeometryReader { geometry in
            // Seven complete columns fit the proposed calendar width. Fixed
            // cells and equal edge spacers keep the selected date centered.
            let cellWidth = max(1, (geometry.size.width - config.spacing * 6) / 7)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: config.spacing) {
                    let spacerNum = max(3, config.offset)
                    let dateCount = totalDateItems()
                    let totalItems = dateCount + 2 * spacerNum
                    ForEach(0..<totalItems, id: \.self) { index in
                        if index < spacerNum || index >= spacerNum + dateCount {
                            Color.clear.frame(width: cellWidth, height: 50)
                                .accessibilityHidden(true).id(index)
                        } else {
                            let date = dateForItemIndex(index: index, spacerNum: spacerNum)
                            let isSelected = Calendar.current.isDate(date, inSameDayAs: selectedDate)
                            dateButton(date: date, isSelected: isSelected, id: index, cellWidth: cellWidth) {
                                selectedDate = date
                                byClick = true
                                withAnimation(reduceMotion || performance.suppressAnimations ? nil : NotchscapeMotion.selection) {
                                    scrollPosition = index
                                }
                                if Defaults[.enableHaptics] { haptics.toggle() }
                            }
                        }
                    }
                }
                .frame(height: 50)
                .scrollTargetLayout()
            }
            .scrollIndicators(.never)
            .scrollPosition(id: $scrollPosition, anchor: .center)
            .scrollTargetBehavior(.viewAligned)
            .sensoryFeedback(.alignment, trigger: haptics)
            .onChange(of: scrollPosition) { _, newValue in
                if !byClick { handleScrollChange(newValue: newValue, config: config) }
                else { byClick = false }
            }
            .onAppear { scrollToToday(config: config) }
            .onChange(of: selectedDate) { _, newValue in
                let targetIndex = indexForDate(newValue)
                if scrollPosition != targetIndex {
                    byClick = true
                    withAnimation(reduceMotion || performance.suppressAnimations ? nil : NotchscapeMotion.selection) {
                        scrollPosition = targetIndex
                    }
                }
            }
        }
        .frame(height: 50)
    }

    private func dateButton(
        date: Date, isSelected: Bool, id: Int, cellWidth: CGFloat, onClick: @escaping () -> Void
    ) -> some View {
        let isToday = Calendar.current.isDateInToday(date)
        return Button(action: onClick) {
            VStack(spacing: 5) {
                Text(date, format: .dateTime.weekday(.narrow))
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
                    .foregroundStyle(isSelected ? .primary : .secondary)
                dateCircle(date: date, isToday: isToday, isSelected: isSelected,
                           diameter: max(14, min(20, cellWidth - 2)))
            }
            .frame(width: cellWidth, height: 50)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityLabel(date.formatted(date: .complete, time: .omitted))
        .accessibilityValue(isToday ? "Today" : "")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .id(id)
    }

    private func dateCircle(date: Date, isToday: Bool, isSelected: Bool, diameter: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(isSelected ? Color.effectiveAccent : Color.clear)
                .frame(width: diameter, height: diameter)
                .overlay {
                    Circle().strokeBorder(isToday && !isSelected ? Color.effectiveAccent : .clear, lineWidth: 1)
                }
            Text("\(date.date)")
                .font(.caption.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(isSelected ? Color.effectiveAccentForeground : Color.primary)
        }
    }

    func handleScrollChange(newValue: Int?, config: Config) {
        guard let newIndex = newValue else { return }
        let spacerNum = max(3, config.offset)
        let dateCount = totalDateItems()
        guard (spacerNum..<(spacerNum + dateCount)).contains(newIndex) else { return }
        let date = dateForItemIndex(index: newIndex, spacerNum: spacerNum)
        if !Calendar.current.isDate(date, inSameDayAs: selectedDate) {
            selectedDate = date
            if Defaults[.enableHaptics] {
                haptics.toggle()
            }
        }
    }

    private func scrollToToday(config: Config) {
        let today = Date()
        byClick = true
        scrollPosition = indexForDate(today)
        selectedDate = today
    }

    // MARK: - Index/Date mapping with steps and spacers
    private func indexForDate(_ date: Date) -> Int {
        let spacerNum = max(3, config.offset)
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let startDate = cal.startOfDay(for: cal.date(byAdding: .day, value: -config.past, to: today) ?? today)
        let target = cal.startOfDay(for: date)
        let days = cal.dateComponents([.day], from: startDate, to: target).day ?? 0
        let stepIndex = max(0, min(days / max(config.steps, 1), totalDateItems() - 1))
        return spacerNum + stepIndex
    }

    private func dateForItemIndex(index: Int, spacerNum: Int) -> Date {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let startDate = cal.date(byAdding: .day, value: -config.past, to: today) ?? today
        let stepIndex = index - spacerNum
        return cal.date(byAdding: .day, value: stepIndex * max(config.steps, 1), to: startDate) ?? today
    }

    private func totalDateItems() -> Int {
        let range = config.past + config.future
        let step = max(config.steps, 1)
        return Int(ceil(Double(range) / Double(step))) + 1
    }

}

struct CalendarView: View {
    @EnvironmentObject var vm: NotchscapeViewModel
    @ObservedObject private var calendarManager = CalendarManager.shared
    @State private var selectedDate = Date()
    @Default(.appTheme) private var appTheme

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(selectedDate.formatted(.dateTime.month(.abbreviated)))
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(selectedDate.formatted(.dateTime.year()))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1).minimumScaleFactor(0.85)
                .frame(width: 38, height: 50, alignment: .leading)

                WheelPicker(selectedDate: $selectedDate, config: Config())
            }

            let filteredEvents = EventListView.filteredEvents(
                events: calendarManager.events
            )
            if filteredEvents.isEmpty {
                EmptyEventsView(selectedDate: selectedDate)
                Spacer(minLength: 0)
            } else {
                EventListView(events: calendarManager.events)
            }
        }
        .listRowBackground(Color.clear)
        .frame(height: 120)
        .onChange(of: selectedDate) {
            Task {
                await calendarManager.updateCurrentDate(selectedDate)
            }
        }
        .onChange(of: vm.notchState) { _, _ in
            Task {
                await calendarManager.updateCurrentDate(Date.now)
                selectedDate = Date.now
            }
        }
        .onAppear {
            Task {
                await calendarManager.updateCurrentDate(Date.now)
                selectedDate = Date.now
            }
        }
    }
}

struct EmptyEventsView: View {
    let selectedDate: Date
    
    var body: some View {
        VStack {
            Image(systemName: "calendar.badge.checkmark")
                .font(.title2).foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(Calendar.current.isDateInToday(selectedDate) ? "No events today" : "No events")
                .font(.callout.weight(.medium))
                .foregroundStyle(.primary)
        }
    }
}

struct EventListView: View {
    @Environment(\.openURL) private var openURL
    @ObservedObject private var calendarManager = CalendarManager.shared
    let events: [EventModel]
    @Default(.autoScrollToNextEvent) private var autoScrollToNextEvent
    @Default(.showFullEventTitles) private var showFullEventTitles


    static func filteredEvents(events: [EventModel]) -> [EventModel] {
        events.filter { event in
            if event.type.isReminder {
                if case .reminder(let completed) = event.type {
                    return !completed || !Defaults[.hideCompletedReminders]
                }
            }
            // Filter out all-day events if setting is enabled
            if event.isAllDay && Defaults[.hideAllDayEvents] {
                return false
            }
            return true
        }
    }

    private var filteredEvents: [EventModel] {
        Self.filteredEvents(events: events)
    }

    private func scrollToRelevantEvent(proxy: ScrollViewProxy) {
        guard autoScrollToNextEvent else { return }
        let now = Date()
        // Determine a single target using preferred search order:
        // 1) first non-all-day upcoming/in-progress event
        // 2) first all-day event
        // 3) last event (fallback)
        let nonAllDayUpcoming = filteredEvents.first(where: { !$0.isAllDay && $0.end > now })
        let firstAllDay = filteredEvents.first(where: { $0.isAllDay })
        let lastEvent = filteredEvents.last
        guard let target = nonAllDayUpcoming ?? firstAllDay ?? lastEvent else { return }

        Task { @MainActor in
            guard autoScrollToNextEvent else { return }
            withTransaction(Transaction(animation: nil)) {
                proxy.scrollTo(target.id, anchor: .top)
            }
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            List {
                ForEach(filteredEvents) { event in
                    eventRow(event)
                        .id(event.id)
                        .listRowInsets(EdgeInsets(top: 3, leading: 0, bottom: 3, trailing: 0))
                        .listRowSeparator(.automatic)
                        .listRowSeparatorTint(.secondary.opacity(0.35))
                        .listRowBackground(Color.clear)
                }
            }
            .listStyle(.plain)
            .scrollIndicators(.never)
            .scrollContentBackground(.hidden)
            .background(Color.clear)
            .onAppear {
                scrollToRelevantEvent(proxy: proxy)
            }
            .onChange(of: filteredEvents) { _, _ in
                scrollToRelevantEvent(proxy: proxy)
            }
            .onChange(of: autoScrollToNextEvent) { _, enabled in
                if enabled { scrollToRelevantEvent(proxy: proxy) }
            }
        }
        Spacer(minLength: 0)
    }

    @ViewBuilder private func eventRow(_ event: EventModel) -> some View {
        // A reminder has two independent actions. Nesting its completion button
        // in the open button makes pointer and keyboard targeting ambiguous.
        if case .reminder(let completed) = event.type {
            HStack(spacing: 4) {
                ReminderToggle(isOn: Binding(get: { completed }, set: { newValue in
                    Task { await calendarManager.setReminderCompleted(reminderID: event.id, completed: newValue) }
                }), color: Color(event.calendar.color), title: event.title)
                eventButton(event, completed: completed)
            }
        } else {
            eventButton(event, completed: false)
        }
    }

    private func eventButton(_ event: EventModel, completed: Bool) -> some View {
        Button {
            if let url = event.calendarAppURL() { openURL(url) }
        } label: {
            CalendarEventLabel(event: event, completed: completed, showFullTitle: showFullEventTitles)
        }
        .buttonStyle(.plain)
        .help(event.title)
    }
}

struct CalendarEventLabel: View {
    let event: EventModel
    let completed: Bool
    let showFullTitle: Bool

    var body: some View {
        let reminder = event.type.isReminder
        let past = Calendar.current.isDateInToday(event.start)
            && (reminder ? event.start < Date.now : event.eventStatus == .ended)
        HStack(alignment: reminder ? .center : .top, spacing: 6) {
            if !reminder {
                Capsule().fill(Color(event.calendar.color)).frame(width: 3)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(event.title)
                    .font(.callout.weight(reminder ? .regular : .medium))
                    .lineLimit(showFullTitle ? nil : (reminder ? 1 : 2))
                    .strikethrough(completed)
                    .foregroundStyle(past || completed ? .secondary : .primary)
                if !reminder, let location = event.location, !location.isEmpty {
                    Text(location).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 2) {
                if event.isAllDay {
                    Text("All-day").fontWeight(.medium)
                } else {
                    Text(event.start, style: .time)
                    if !reminder {
                        Text(event.end, style: .time).foregroundStyle(.secondary)
                    }
                }
            }
            .font(.caption.monospacedDigit())
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
        }
        .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct ReminderToggle: View {
    @Binding var isOn: Bool
    var color: Color
    var title: String = ""

    var body: some View {
        Button(action: {
            isOn.toggle()
        }) {
            ZStack {
                // Outer ring
                Circle()
                    .strokeBorder(color, lineWidth: 2)
                    .frame(width: 14, height: 14)
                // Inner fill
                if isOn {
                    Circle()
                        .fill(color)
                        .frame(width: 8, height: 8)
                }
            }
            .compactMenuHitTarget(width: 22, height: 22)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title.isEmpty ? "Reminder" : title)
        .accessibilityValue(isOn ? "Complete" : "Incomplete")
        .accessibilityHint(isOn ? "Mark as incomplete" : "Mark as complete")
        .help(isOn ? "Mark as incomplete" : "Mark as complete")
    }
}

#Preview {
    CalendarView()
        .frame(width: 215, height: 130)
        .background(.black)
        .environmentObject(NotchscapeViewModel())
}
