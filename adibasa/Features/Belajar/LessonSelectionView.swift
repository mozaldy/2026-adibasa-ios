import SwiftUI

struct LessonSelectionView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.verticalSizeClass) private var verticalSize
    let unit: JourneyUnit
    let number: Int
    let moving: Bool

    @State private var selected: Int?
    @State private var activeLesson: Lesson?
    @State private var arrived = false
    @State private var wasNew = false
    @State private var atPlatform = true
    @State private var walking = false
    @State private var platformVisible = true
    @State private var celebrating: Int?

    private var progress: UserProgress { appState.currentUser.progress }
    private var current: Int { selected ?? unit.nextLesson(progress) }
    private var animate: Bool { moving && activeLesson == nil }

    var body: some View {
        Group {
            if !unit.lessons.indices.contains(current) {
                ContentUnavailableView("Belum ada pelajaran", systemImage: "book.closed")
            } else if typeSize >= .xxLarge || verticalSize == .compact {
                ScrollView {
                    VStack(spacing: 16) {
                        ForEach(Array(unit.lessons.enumerated()), id: \.element.id) { index, lesson in
                            let result = progress.lessonProgress[lesson.id]
                            let isLocked = locked(index)
                            Button {
                                selected = index
                            } label: {
                                Label(lesson.title, systemImage: isLocked ? "lock.fill" :
                                        (index == current ? "checkmark.circle.fill" : "circle"))
                                    .multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            }
                            .accessibilityValue(isLocked ? "Terkunci" : result.map { "\($0.stars) bintang" } ?? "Tersedia")
                            .accessibilityAddTraits(index == current ? .isSelected : [])
                            .accessibilityIdentifier("journey.lesson.\(index + 1)")
                        }
                        .padding(.horizontal, 16)
                        ticket
                    }
                    .padding(.vertical)
                }
                .background(AdibasaTheme.surfaceCream)
            } else {
                VStack(spacing: 0) {
                    lessonMap
                    ticket
                }
                .background(unit.landscape.ground.brightness(colorScheme == .dark ? -0.22 : 0).ignoresSafeArea())
            }
        }
        .toolbarBackground(AdibasaTheme.surfaceCream, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .navigationTitle(unit.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .fullScreenCover(item: $activeLesson, onDismiss: resume) { lesson in
            ChallengeRunnerView(lesson: lesson)
        }
    }

    private var lessonMap: some View {
        GeometryReader { bounds in
            let width = min(bounds.size.width, 620)
            let scale = width / 360
            let mapHeight = max(bounds.size.height / max(scale, 0.01),
                                LessonMapLayout.minimumHeight(count: unit.lessons.count))
            let height = mapHeight * scale
            ScrollViewReader { scroll in
                ScrollView {
                    ZStack(alignment: .topLeading) {
                        JourneyScenery(landscape: unit.landscape, index: number, moving: animate && platformVisible, isArrival: true)
                            .frame(width: width, height: 225 * scale)
                            .brightness(colorScheme == .dark ? -0.22 : 0)
                            .onScrollVisibilityChange(threshold: 0.01) { platformVisible = $0 }
                        JourneyLocomotive(moving: animate && platformVisible, facingRight: false)
                            .scaleEffect(scale)
                            .position(x: (arrived ? 291 : 435) * scale, y: 142 * scale)
                        LessonPath(landscape: unit.landscape, lessonCount: unit.lessons.count, moving: animate)
                            .brightness(colorScheme == .dark ? -0.22 : 0)
                        ForEach(JourneyResident.cast(for: unit, unitNumber: number,
                                                     height: mapHeight)) { resident in
                            JourneyResidentView(resident: resident, selected: current == resident.lesson,
                                                completed: celebrating == resident.lesson,
                                                landscape: unit.landscape, moving: animate && !atPlatform, scale: scale)
                                .position(x: resident.position.x * scale, y: resident.position.y * scale)
                        }
                        traveler(scale: scale)
                        ForEach(Array(unit.lessons.enumerated()), id: \.element.id) { index, lesson in
                            let point = LessonMapLayout.pin(index)
                            pin(lesson, at: index)
                                .position(x: point.x * scale, y: point.y * scale)
                        }
                        // Scroll targets have real row bounds, unlike positioned pins.
                        VStack(spacing: 0) {
                            ForEach(unit.lessons.indices, id: \.self) { index in
                                Color.clear.frame(height: LessonMapLayout.pitch * scale).id(index)
                            }
                        }
                        .offset(y: (LessonMapLayout.firstY - LessonMapLayout.pitch / 2) * scale)
                        .allowsHitTesting(false)
                    }
                    .frame(width: width, height: height)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
                .task {
                    guard !arrived else {
                        atPlatform = false
                        return
                    }
                    selected = current
                    if current > 0 { scroll.scrollTo(current, anchor: .center) }
                    let playArrival = animate && unit.finishedCount(progress) == 0
                    guard playArrival else {
                        arrived = true
                        atPlatform = false
                        return
                    }
                    withAnimation(.easeOut(duration: 1.1)) { arrived = true }
                    try? await Task.sleep(for: .seconds(1.1))
                    guard !Task.isCancelled, atPlatform else { return }
                    withAnimation(.easeInOut(duration: 0.72)) {
                        atPlatform = false
                        walking = true
                    }
                }
                .onChange(of: animate) {
                    if !animate {
                        arrived = true
                        atPlatform = false
                        walking = false
                        celebrating = nil
                    }
                }
                .onChange(of: current) {
                    atPlatform = false
                    walking = animate
                    withAnimation(animate ? .easeInOut(duration: 0.72) : nil) {
                        scroll.scrollTo(current, anchor: current == 0 ? .bottom : .center)
                    }
                }
            }
        }
    }

    private func traveler(scale: CGFloat) -> some View {
        let pin = LessonMapLayout.pin(current)
        let left = pin.x < 180
        let x: CGFloat = atPlatform ? (arrived ? 314 : 458) : pin.x + (left ? 69 : -69)
        let y: CGFloat = atPlatform ? 161 : pin.y + 10
        let state: RiveCharacterState = atPlatform ? .riding :
            (walking ? .walking : (celebrating != nil ? .celebrating : .happy))
        return JourneyCharacter(role: .learner, state: state, moving: animate,
                                size: 68 * scale, mirrored: !left)
            .scaleEffect(atPlatform ? 0.74 : 1)
            .mask(alignment: .top) {
                Rectangle().frame(height: (atPlatform ? 39 : 68) * scale)
            }
            .position(x: x * scale, y: y * scale)
            .animation(animate ? .easeInOut(duration: 0.72) : nil, value: current)
            .task(id: walking ? current : nil) {
                guard walking else { return }
                try? await Task.sleep(for: .seconds(0.72))
                guard !Task.isCancelled else { return }
                walking = false
            }
            .task(id: celebrating) {
                guard celebrating != nil else { return }
                try? await Task.sleep(for: .seconds(2.4))
                guard !Task.isCancelled else { return }
                celebrating = nil
            }
    }

    private func locked(_ index: Int) -> Bool {
        unit.isLessonLocked(at: index, progress: progress)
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
            .foregroundStyle(AdibasaTheme.secondaryInk)
            .background(AdibasaTheme.surfaceCard)
            VStack(spacing: 7) {
                Text("Pelajaran \(current + 1) · \(lesson.challenges.count) tantangan")
                    .font(.subheadline.weight(.semibold))
                Text(lesson.title).font(AdibasaTheme.heading).multilineTextAlignment(.center)
                if let result { JourneyStars(stars: result.stars) }
                if isLocked {
                    Text("Selesaikan \(unit.lessons[unit.nextLesson(progress)].title) dulu.")
                        .font(.subheadline).multilineTextAlignment(.center)
                }
                Divider()
                Button {
                    if isLocked { selected = unit.nextLesson(progress); return }
                    wasNew = result == nil
                    Haptics.medium()
                    activeLesson = lesson
                } label: {
                    Text(isLocked ? "Ke pelajaran yang tersedia" : result == nil ? "Mulai pelajaran" : "Ulangi pelajaran")
                }
                .buttonStyle(AdibasaPrimaryButtonStyle())
                .disabled(lesson.challenges.isEmpty)
                .accessibilityIdentifier("journey.start")
            }
            .foregroundStyle(AdibasaTheme.brandBrown)
            .padding(14)
        }
        .background(AdibasaTheme.surfaceCard)
        .clipShape(.rect(cornerRadius: 22))
        .shadow(color: .black.opacity(0.16), radius: 1, y: 4)
        .frame(maxWidth: 560)
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
    }

    private func resume() {
        guard wasNew, progress.lessonProgress[unit.lessons[current].id] != nil else { return }
        if unit.isFinished(progress) {
            dismiss()
        } else {
            if moving { celebrating = current }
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
                    .foregroundStyle(i <= stars ? AdibasaTheme.brandGreenDark : AdibasaTheme.secondaryInk)
            }
        }
        .font(.system(size: 17, weight: .bold))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(stars) dari 3 bintang")
    }
}
