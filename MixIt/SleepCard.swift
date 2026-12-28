import SwiftUI

struct SleepCard: View {
    @ObservedObject var timer: SleepTimer
    @State var isOpen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let presets = [15, 30, 45, 60, 90, 120]
    private static let extensionTime = 15

    var body: some View {
        TimelineView(.animation(minimumInterval: 1, paused: !timer.isRunning)) { context in
            ExpandableCard(title: "Wyłącznik czasowy",
                           icon: "moon.zzz.fill",
                           color: .indigo,
                           value: timer.schedule.map { remaining($0, at: context.date) } ?? "Wyłączony",
                           valueColor: timer.isRunning ? .indigo : .secondary,
                           isOpen: isOpen,
                           toggle: { isOpen.toggle() }) {
                VStack(alignment: .leading, spacing: 10) {
                    if let schedule = timer.schedule {
                        running(schedule, at: context.date)
                    } else {
                        presets
                    }
                    Divider()
                    Text("Ściszaj stopniowo przez").foregroundStyle(.secondary)
                    Picker("Ściszaj stopniowo przez", selection: $timer.fade.animation(animation)) {
                        ForEach(SleepTimer.Fade.allCases) { Text($0.name) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                .font(.system(size: 12))
            }
        }
    }

    private var presets: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Za ile minut wyłączyć dźwięk?").foregroundStyle(.secondary)
            HStack(spacing: 5) {
                ForEach(Self.presets, id: \.self) { minutes in
                    TimerButton(title: "\(minutes)", label: "Wyłącz dźwięk za \(minutes) minut") {
                        withAnimation(animation) { timer.start(minutes: Double(minutes)) }
                    }
                }
            }
        }
        .transition(.opacity)
    }

    private func running(_ schedule: SleepTimer.Schedule, at date: Date) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            FadeCurve(schedule: schedule, date: date)
                .frame(height: 46)
            HStack {
                Text(schedule.start, format: .dateTime.hour().minute())
                    .foregroundStyle(.secondary)
                Spacer()
                Text("Cisza o \(schedule.end.formatted(.dateTime.hour().minute()))")
                    .fontWeight(.medium)
            }
            HStack(spacing: 5) {
                TimerButton(title: "+\(Self.extensionTime) min", label: "Przedłuż o \(Self.extensionTime) minut") {
                    withAnimation(animation) { timer.extend(minutes: Double(Self.extensionTime)) }
                }
                TimerButton(title: "Anuluj", label: "Anuluj wyłącznik czasowy") {
                    withAnimation(animation) { timer.cancel() }
                }
            }
        }
        .transition(.opacity)
    }

    private var animation: Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.42, bounce: 0.22)
    }

    private func remaining(_ schedule: SleepTimer.Schedule, at date: Date) -> String {
        let seconds = max(schedule.end.timeIntervalSince(date), 0)
        return seconds > 90 ? "\(Int((seconds / 60).rounded(.up))) min" : "\(Int(seconds.rounded(.up))) s"
    }
}

private struct TimerButton: View {
    let title: String
    let label: String
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .monospacedDigit()
                .frame(maxWidth: .infinity)
                .frame(height: 30)
                .background(.primary.opacity(isHovered ? 0.14 : 0.07), in: .rect(cornerRadius: 9))
                .contentShape(.rect)
        }
        .buttonStyle(.press)
        .onHover { isHovered = $0 }
        .accessibilityLabel(label)
    }
}

private struct FadeCurve: View {
    let schedule: SleepTimer.Schedule
    let date: Date

    private static let dot: CGFloat = 11

    var body: some View {
        GeometryReader { geometry in
            let total = max(schedule.end.timeIntervalSince(schedule.start), 1)
            let progress = min(max(date.timeIntervalSince(schedule.start) / total, 0), 1)
            let curve = Curve(fadeStart: schedule.fadeStart.timeIntervalSince(schedule.start) / total)
            let elapsed = geometry.size.width * progress
            ZStack(alignment: .topLeading) {
                Curve(fadeStart: curve.fadeStart, isFilled: true)
                    .fill(LinearGradient(colors: [.indigo.opacity(0.35), .indigo.opacity(0.05)], startPoint: .top, endPoint: .bottom))
                curve
                    .stroke(.indigo.opacity(0.4), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                curve
                    .stroke(.indigo, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .mask(alignment: .leading) { Rectangle().padding(.vertical, -Self.dot).frame(width: elapsed) }
                Circle()
                    .fill(.white)
                    .overlay(Circle().strokeBorder(.indigo, lineWidth: 2.5))
                    .frame(width: Self.dot, height: Self.dot)
                    .position(x: elapsed, y: geometry.size.height * (1 - schedule.level(at: date)))
            }
        }
        .padding(Self.dot / 2)
        .accessibilityHidden(true)
    }
}

private struct Curve: Shape {
    var fadeStart: Double
    var isFilled = false

    var animatableData: Double {
        get { fadeStart }
        set { fadeStart = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * fadeStart, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        if isFilled {
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
        return path
    }
}
