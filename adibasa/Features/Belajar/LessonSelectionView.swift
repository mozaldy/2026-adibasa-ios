import SwiftUI

struct LessonSelectionView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    let unit: JourneyUnit
    let number: Int
    let moving: Bool

    @State private var selected: Int?
    @State private var activeLesson: Lesson?
    @State private var arrived = false
    @State private var wasNew = false

    private var progress: UserProgress { appState.currentUser.progress }
    private var current: Int { selected ?? unit.nextLesson(progress) }
    private var animate: Bool { moving && activeLesson == nil }
    private var ground: Color { unit.landscape.ground }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.left").font(.headline)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Kembali ke peta")
                Text(unit.title)
                    .font(AdibasaTheme.heading(21))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity)
                Image(decorative: "Journey/" + unit.landscape.rawValue)
                    .resizable().scaledToFill()
                    .frame(width: 28, height: 28)
                    .clipShape(Circle())
                    .frame(width: 44)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .foregroundStyle(JourneyPalette.paper)
            .background(JourneyPalette.ink)
            if unit.lessons.indices.contains(current) {
                lessonMap
                ticket
            } else {
                ContentUnavailableView("Belum ada pelajaran", systemImage: "book.closed")
            }
        }
        .background(ground.ignoresSafeArea())
        .background(alignment: .top) { JourneyPalette.ink.frame(height: 1).ignoresSafeArea() }
        .toolbar(.hidden, for: .navigationBar, .tabBar)
        .fullScreenCover(item: $activeLesson, onDismiss: resume) { lesson in
            ChallengeRunnerView(lesson: lesson)
        }
    }

    private var lessonMap: some View {
        GeometryReader { bounds in
            let width = min(bounds.size.width, 620)
            let scale = width / 360
            let height = max(bounds.size.height, (CGFloat(unit.lessons.count - 1) * 125 + 294) * scale)
            ScrollViewReader { scroll in
                ScrollView {
                    ZStack(alignment: .topLeading) {
                        JourneyScenery(landscape: unit.landscape, index: number, moving: animate, isArrival: true)
                            .frame(width: width, height: 225 * scale)
                        JourneyLocomotive(moving: animate, facingRight: false)
                            .scaleEffect(scale)
                            .position(x: (arrived ? 291 : 435) * scale, y: 142 * scale)
                        LessonPath(landscape: unit.landscape, lessonCount: unit.lessons.count, moving: animate)
                        ForEach(Array(unit.lessons.enumerated()), id: \.element.id) { index, lesson in
                            let x = index.isMultiple(of: 2) ? 106.0 : 254.0
                            let y = 221.0 + 125.0 * CGFloat(index)
                            if current == index {
                                RiveMascotView(
                                    character: appState.currentUser.personaCharacter,
                                    outfit: appState.currentUser.mascotOutfit,
                                    state: .happy,
                                    framing: .fullBody
                                )
                                .frame(width: 68 * scale, height: 68 * scale)
                                .position(x: (x + (x < 180 ? 69 : -69)) * scale, y: (y + 10) * scale)
                                .accessibilityHidden(true)
                                .offset(x: arrived ? 0 : 120 * scale, y: arrived ? 0 : -78 * scale)
                                .opacity(arrived ? 1 : 0)
                                .animation(animate && unit.finishedCount(progress) == 0
                                    ? .spring(duration: 0.55, bounce: 0.35).delay(0.85) : nil, value: arrived)
                            }
                            pin(lesson, at: index)
                                .position(x: x * scale, y: y * scale)
                        }
                        // Scroll targets have real row bounds, unlike positioned pins.
                        VStack(spacing: 0) {
                            ForEach(unit.lessons.indices, id: \.self) { index in
                                Color.clear.frame(height: 125 * scale).id(index)
                            }
                        }
                        .offset(y: 158 * scale)
                        .allowsHitTesting(false)
                    }
                    .frame(width: width, height: height)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
                .task {
                    guard !arrived else { return }
                    selected = current
                    if current > 0 { scroll.scrollTo(current, anchor: .center) }
                    let playArrival = animate && unit.finishedCount(progress) == 0
                    if playArrival { try? await Task.sleep(for: .milliseconds(200)) }
                    withAnimation(playArrival ? .easeOut(duration: 1.1) : nil) { arrived = true }
                }
                .onChange(of: current) {
                    withAnimation(animate ? .easeInOut : nil) {
                        scroll.scrollTo(current, anchor: current == 0 ? .bottom : .center)
                    }
                }
            }
        }
    }

    private func locked(_ index: Int) -> Bool {
        index > 0 && progress.lessonProgress[unit.lessons[index].id] == nil &&
            progress.lessonProgress[unit.lessons[index - 1].id] == nil
    }

    private func pin(_ lesson: Lesson, at index: Int) -> some View {
        let result = progress.lessonProgress[lesson.id]
        let locked = locked(index)
        let color = locked ? Color(white: 0.37) : result != nil ? JourneyPalette.green : JourneyPalette.orange
        return Button {
            Haptics.light()
            selected = index
        } label: {
            Circle().fill(color)
                .overlay {
                    if locked { Image(systemName: "lock.fill") }
                    else if result != nil { Image(systemName: "checkmark") }
                    else { Text("\(index + 1)") }
                }
                .font(.system(size: 24, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 61, height: 61)
                .overlay(Circle().stroke(JourneyPalette.paper, lineWidth: 4))
                .compositingGroup()
                .shadow(color: JourneyPalette.wood, radius: 0, y: 5)
                .background {
                    if current == index {
                        Circle().fill(JourneyPalette.amber.opacity(0.6))
                            .overlay(Circle().stroke(.white, lineWidth: 2)).padding(-11)
                    }
                }
                .overlay(alignment: .top) {
                    if let result {
                        JourneyStars(stars: result.stars).offset(y: -20)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Pelajaran \(index + 1), \(lesson.title)")
        .accessibilityValue(locked ? "Terkunci" : result.map { "\($0.stars) bintang" } ?? "Tersedia")
        .accessibilityAddTraits(current == index ? .isSelected : [])
        .accessibilityIdentifier("journey.lesson.\(index + 1)")
    }

    private var ticket: some View {
        let lesson = unit.lessons[current]
        let result = progress.lessonProgress[lesson.id]
        let isLocked = locked(current)
        return VStack(spacing: 0) {
            HStack {
                Text("Unit \(number) · \(unit.landscape.title)")
                Spacer()
                Text("\(unit.finishedCount(progress))/\(unit.lessons.count) selesai")
            }
            .font(.subheadline.bold())
            .padding(.horizontal, 17).padding(.vertical, 10)
            .foregroundStyle(JourneyPalette.paper)
            .background(JourneyPalette.ink)
            VStack(spacing: 7) {
                Text("Pelajaran \(current + 1) · \(lesson.challenges.count) tantangan")
                    .font(.subheadline.weight(.semibold))
                Text(lesson.title).font(AdibasaTheme.heading(22)).multilineTextAlignment(.center)
                if let result { JourneyStars(stars: result.stars) }
                if isLocked {
                    Text("Selesaikan \(unit.lessons[current - 1].title) dulu.")
                        .font(.subheadline).multilineTextAlignment(.center)
                }
                Divider()
                Button {
                    if isLocked { selected = current - 1; return }
                    wasNew = result == nil
                    Haptics.medium()
                    activeLesson = lesson
                } label: {
                    Text(isLocked ? "Ke pelajaran sebelumnya" : result == nil ? "Mulai pelajaran" : "Ulangi pelajaran")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .foregroundStyle(isLocked ? JourneyPalette.green : .white)
                        .background(isLocked ? .clear : JourneyPalette.green, in: .rect(cornerRadius: 15))
                        .overlay {
                            if isLocked {
                                RoundedRectangle(cornerRadius: 15).strokeBorder(JourneyPalette.green, lineWidth: 2)
                            }
                        }
                }
                .disabled(lesson.challenges.isEmpty)
                .accessibilityIdentifier("journey.start")
            }
            .foregroundStyle(JourneyPalette.ink)
            .padding(14)
        }
        .background(JourneyPalette.paper)
        .clipShape(.rect(cornerRadius: 22))
        .shadow(color: .black.opacity(0.16), radius: 1, y: 4)
        .frame(maxWidth: 560)
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func resume() {
        guard wasNew, progress.lessonProgress[unit.lessons[current].id] != nil else { return }
        if unit.isFinished(progress) {
            dismiss()
        } else {
            selected = unit.nextLesson(progress)
        }
    }
}

private struct JourneyStars: View {
    let stars: Int
    var body: some View {
        HStack(spacing: 3) {
            ForEach(1...3, id: \.self) { i in
                Image(systemName: i <= stars ? "star.fill" : "star")
                    .foregroundStyle(i <= stars ? .orange : JourneyPalette.wood)
                    .shadow(color: .white, radius: 1)
            }
        }
        .font(.system(size: 17, weight: .bold))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(stars) dari 3 bintang")
    }
}
