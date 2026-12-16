import SwiftUI

struct UnitSelectionView: View {
    @Environment(\.colorScheme) private var colorScheme
    let course: LearningCourse
    let progress: UserProgress
    let moving: Bool
    let zoom: Namespace.ID
    @Binding var destination: JourneyUnit?
    @Binding var progressIndex: Int?
    var onSelectLockedUnit: ((JourneyUnit, Int, UnitAccessDecision) -> Void)? = nil
    @State private var visible: Set<Int> = []
    @State private var focusedIndex: Int?
    @State private var trainPosition: CGFloat?
    @State private var drag: RailwayFocus?

    private var current: Int { course.currentUnit(progress) }

    var body: some View {
        GeometryReader { geometry in
            let width = min(geometry.size.width, 620)
            let pitch = width * 260 / 360
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(course.units.enumerated()), id: \.element.id) { index, unit in
                            unitButton(unit, index: index, width: width)
                                .frame(width: width, height: pitch)
                                .id(index)
                                .onScrollVisibilityChange(threshold: 0.06) { showing in
                                    if showing { visible.insert(index) }
                                    else { visible.remove(index) }
                                }
                        }
                    }
                    .frame(width: width)
                    .overlay(alignment: .top) {
                        JourneyRailway(unitCount: course.units.count,
                                       currentIndex: progressIndex ?? current,
                                       position: $trainPosition, moving: moving)
                            .frame(width: width, height: pitch * CGFloat(course.units.count))
                    }
                    .padding(.bottom, width * 0.055)
                    .frame(maxWidth: .infinity)
                }
                .onScrollGeometryChange(for: CGFloat?.self) { scroll in
                    RailwayFocus.position(in: scroll, pitch: pitch, count: course.units.count)
                } action: { _, position in
                    guard let drag, let position else { return }
                    follow(position, from: drag)
                }
                .onScrollPhaseChange { _, phase, context in
                    // Programmatic scrolling has its own timing, including the
                    // slower departure after completing a unit.
                    let position = RailwayFocus.position(in: context.geometry, pitch: pitch, count: course.units.count)
                    if phase == .interacting, drag == nil, let position {
                        drag = RailwayFocus(origin: position, stop: CGFloat(focusedIndex ?? current))
                    } else if phase == .idle, drag != nil {
                        drag = nil
                        if let position { follow(position, from: nil) }
                    }
                }
                .scrollIndicators(.hidden)
                .background(AdibasaTheme.surfaceCream)
                .overlay(alignment: .bottomTrailing) {
                    if !visible.isEmpty && !visible.contains(current) {
                        Button {
                            returnToProgress(proxy, duration: 0.7)
                        } label: {
                            Label("Unit \(current + 1)", systemImage: "tram.fill")
                                .font(.subheadline.bold())
                                .foregroundStyle(AdibasaTheme.onAction)
                                .padding(.horizontal, 16)
                                .frame(minHeight: 44)
                        }
                        .buttonStyle(.glassProminent)
                        .tint(AdibasaTheme.brandGreen)
                        .padding(14)
                    }
                }
                .task {
                    // A pop from the lesson screen is not a fresh course load.
                    // Preserve the departure point and the user's scroll position.
                    guard progressIndex == nil else { return }
                    progressIndex = current
                    trainPosition = CGFloat(current)
                    if current > 0 {
                        await Task.yield()
                        proxy.scrollTo(current, anchor: .center)
                    }
                }
                .onChange(of: course.units.map(\.id)) {
                    returnToProgress(proxy, duration: 0)
                }
                .task(id: destination == nil ? current : nil) {
                    guard destination == nil, let previous = progressIndex, previous != current else { return }
                    // Let the station zoom close before the train departs.
                    if moving {
                        try? await Task.sleep(for: .milliseconds(480))
                        guard !Task.isCancelled else { return }
                    }
                    returnToProgress(proxy, duration: 2.4)
                }
            }
        }
    }

    private func follow(_ position: CGFloat, from drag: RailwayFocus?) {
        let stop = position.rounded()
        focusedIndex = Int(stop)
        let animation: Animation = drag == nil
            ? .smooth(duration: 0.42)
            : .interactiveSpring(response: 0.16, dampingFraction: 1)
        withAnimation(moving ? animation : nil) {
            trainPosition = moving ? (drag?.trainPosition(at: position) ?? stop) : stop
        }
    }

    private func returnToProgress(_ proxy: ScrollViewProxy, duration: Double) {
        drag = nil
        focusedIndex = nil
        progressIndex = current
        withAnimation(moving && duration > 0 ? .easeInOut(duration: duration) : nil) {
            trainPosition = CGFloat(current)
            proxy.scrollTo(current, anchor: .center)
        }
    }

    private func unitButton(_ unit: JourneyUnit, index: Int, width: CGFloat) -> some View {
        let decision = course.accessDecision(forUnitAt: index, progress: progress)
        let active = index == (focusedIndex ?? current)
        let complete = decision.isCompleted
        let locked = !decision.isUnlocked
        let alignRight = index.isMultiple(of: 2)
        return Button {
            Haptics.light()
            progressIndex = current
            if locked, let onSelectLockedUnit {
                onSelectLockedUnit(unit, index, decision)
            } else {
                destination = unit
            }
        } label: {
            ZStack(alignment: .top) {
                JourneyScenery(landscape: unit.landscape, index: index,
                                moving: moving && visible.contains(index))
                    .brightness(colorScheme == .dark ? -0.22 : 0)
                    .saturation(locked ? 0.55 : 1)
                    .scaleEffect(x: unit.landscape == .beach && !alignRight ? -1 : 1, y: 1)
                    .frame(width: width, height: width * 280 / 360)
                    .frame(height: width * 260 / 360, alignment: .top)
                    .background(index > 0 ? course.units[index - 1].landscape.ground : unit.landscape.ground)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 4) {
                        Text("Unit \(index + 1) · \(unit.guideDisplayName ?? unit.landscape.title)")
                            .font(.subheadline.bold())
                            .lineLimit(1).minimumScaleFactor(0.7)
                        Spacer(minLength: 0)
                        if decision.hasCompatibleCatalog {
                            Text("\(decision.masteredCount)/\(decision.totalRequiredCount)")
                                .font(.caption.bold().monospacedDigit())
                                .fixedSize()
                        } else {
                            Text("\(unit.finishedCount(progress))/\(unit.lessons.count)")
                                .font(.caption.bold().monospacedDigit())
                                .fixedSize()
                        }
                        Image(systemName: locked ? "lock.fill" : complete ? "checkmark.seal.fill" : "chevron.right")
                            .font(.caption.bold())
                    }
                    .foregroundStyle(active ? AdibasaTheme.onAction : AdibasaTheme.brandGreenDark)
                    if locked {
                        Label("Terkunci", systemImage: "lock.fill")
                            .font(.caption.bold())
                            .foregroundStyle(active ? AdibasaTheme.onAction : AdibasaTheme.secondaryInk)
                    } else if index == current && !complete {
                        Label("Lanjut di sini", systemImage: "tram.fill")
                            .font(.caption.bold())
                            .foregroundStyle(active ? AdibasaTheme.onAction : AdibasaTheme.brandGreenDark)
                    }
                    Text(unit.title)
                        .font(AdibasaTheme.word)
                        .lineLimit(2)
                        .minimumScaleFactor(0.74)
                        .foregroundStyle(active ? AdibasaTheme.onAction : AdibasaTheme.brandBrown)
                }
                .multilineTextAlignment(.leading)
                .padding(12)
                .frame(width: width * 0.53)
                .background(active ? AdibasaTheme.brandGreen : AdibasaTheme.surfaceCard, in: .rect(cornerRadius: 17))
                .overlay {
                    RoundedRectangle(cornerRadius: 17)
                        .strokeBorder(active ? AdibasaTheme.onAction : AdibasaTheme.outlineTan, lineWidth: 2)
                }
                .compositingGroup()
                .shadow(color: .black.opacity(0.25), radius: 0, y: 3)
                .matchedTransitionSource(id: unit.id, in: zoom)
                .position(x: width * (alignRight ? 0.69 : 0.31), y: width * 0.283)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(index == current && !complete ? .isSelected : [])
        .accessibilityLabel("Unit \(index + 1), \(unit.title), \(unit.guideDisplayName ?? unit.landscape.title)")
        .accessibilityValue(
            locked
                ? (decision.lockReason ?? "Terkunci")
                : decision.hasCompatibleCatalog
                    ? "\(decision.masteredCount) dari \(decision.totalRequiredCount) kata dikuasai"
                    : "\(unit.finishedCount(progress)) dari \(unit.lessons.count) pelajaran selesai"
        )
        .accessibilityIdentifier("journey.unit.\(index + 1)")
    }
}

struct RailwayFocus {
    let origin: CGFloat
    let stop: CGFloat

    // A drag can start between two units after the train has settled at one.
    // Join the normal scale at the adjacent stop in either direction.
    func trainPosition(at position: CGFloat) -> CGFloat {
        let delta = position - origin
        let next = stop + (delta < 0 ? -1 : 1)
        let distance = abs(next - origin)
        guard abs(delta) < distance else { return position }
        return stop + delta / distance
    }

    // The viewport center cannot reach the first and last units on a tall
    // screen. Compress the approach to each end, leaving interior stops 1:1.
    static func position(in scroll: ScrollGeometry, pitch: CGFloat, count: Int) -> CGFloat? {
        let viewport = scroll.containerSize.height - scroll.contentInsets.top - scroll.contentInsets.bottom
        let travel = scroll.contentSize.height - viewport
        guard count > 1, pitch > 0, viewport > 0, travel > 0 else { return nil }
        let offset = min(max(0, scroll.contentOffset.y + scroll.contentInsets.top), travel)
        let edge = min(pitch * 0.75, travel / 2)
        let middle = min(max(offset, edge), travel - edge)
        let center = (middle + viewport / 2) / pitch - 0.5
        let last = CGFloat(count - 1)
        if offset < edge { return center * offset / edge }
        if offset > travel - edge { return last - (last - center) * (travel - offset) / edge }
        return center
    }
}
