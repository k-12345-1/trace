import SwiftUI
import PhotosUI
import UIKit

/// Scan a route off any wall in any gym.
///
/// Photograph the wall, tap one hold of the route's color, and Trace picks out
/// everything else that color. No route database, no hold model, no gym
/// partnership: it works on the first photo you take anywhere.
struct ScanScreen: View {
    /// Set when the scan was started from a gym's own screen, so the route is
    /// filed there without being asked which gym you are standing in.
    var gym: Gym? = nil

    @ObservedObject private var store = Store.shared
    @Environment(\.dismiss) private var dismiss

    @State private var image: UIImage?
    @State private var holds: [RouteScanner.Hold] = []
    @State private var holdAssessments: [UUID: HoldShapeEngine.Assessment] = [:]
    @State private var dropped: Set<UUID> = []
    @State private var colorHex = "#888888"
    @State private var grades: [String] = []
    /// Holds the scan missed, pointed at by hand. Kept apart from the scanned
    /// ones so that changing colour does not throw them away.
    @State private var added: [RouteScanner.Hold] = []
    /// Every route color Trace can see on this wall, best first.
    @State private var swatches: [RouteScanner.Swatch] = []
    @State private var chosen: RouteScanner.Swatch?
    /// The start and finish stickers the photograph could read.
    @State private var tags: [RouteScanner.Tag] = []
    /// Where the photograph has writing, so a sticker is not read as hold.
    @State private var writing: [CGRect] = []
    /// The seams between the wall's panels, and the picture's size they were
    /// read at, so a route's holds on another panel can be set aside.
    @State private var seams: [FaceEngine.Line] = []
    @State private var seamSize = (width: 1, height: 1)
    /// The wall's own colours, kept so a hold's outline can be retraced
    /// against them rather than against the route alone.
    @State private var wallColours: [Lab] = []
    /// How many of the chosen colour's holds sit on another panel.
    @State private var asideCount = 0

    /// Whether the chosen route looks whole in this photograph.
    private var coverage: CoverageEngine.Coverage? {
        guard !kept.isEmpty else { return nil }
        let others = swatches.filter { $0.id != chosen?.id }.flatMap { $0.holds.map(\.rect) }
        return CoverageEngine.read(holds: kept.map(\.rect), tags: tags, others: others)
    }
    @State private var reading = false
    @State private var scanID = UUID()
    @State private var refining = false

    @State private var pickerItem: PhotosPickerItem?


    @State private var routeName = ""
    @State private var grade = ""
    @State private var gymName = ""
    @State private var selectedGym: Gym?

    private var kept: [RouteScanner.Hold] {
        (holds + added).filter { !dropped.contains($0.id) }
    }

    /// `kept`, boxed the way the scan boxed it, for matching Start and Finish
    /// stickers. See the note where the badges are drawn: a retraced box is
    /// the wrong thing to measure a sticker against while the other routes on
    /// the wall are still boxed by the scan.
    private var taggingBoxes: [CGRect] {
        let scanBox = Dictionary(swatches.flatMap { $0.holds }.map { ($0.id, $0.rect) },
                                 uniquingKeysWith: { a, _ in a })
        return kept.map { scanBox[$0.id] ?? $0.rect }
    }

    var body: some View {
        Group {
            if let image {
                wall(image)
            } else {
                // The camera IS this screen until there is a photo to work on.
                //
                // It used to be a cover raised over a page, and that page was
                // drawn first: a white flash, every time, before the camera came
                // up over it. There is nothing to put on that page anyway, since
                // the whole screen is about a photograph nobody has taken yet.
                WallCaptureScreen(pickerItem: $pickerItem) { picked in
                    if let picked { adopt(picked) } else { dismiss() }
                }
            }
        }
        .preferredColorScheme(.light)
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task { await load(item) }
        }
        .task {
            if let gym {
                selectedGym = gym
                gymName = gym.name
            } else if store.gyms.count == 1 {
                // One gym on the phone is not a choice, so make it. Left
                // unpicked, the single row reads as a filled-in field and the
                // save button below it looks broken rather than waiting.
                selectedGym = store.gyms.first
            }
        }
    }

    /// The photograph, and everything you do to it.
    private var wallBackground: some View { PaperGround() }

    private func wall(_ image: UIImage) -> some View {
        NavigationStack {
            ZStack(alignment: .topLeading) {
                wallBackground
                // The photograph runs to the top of the phone, the way a
                // climb's video does, with the words under it. A title
                // and a hairline above the picture were a frame round the
                // one thing on this screen worth looking at.
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        stage(image)
                        header
                        controls
                        if !kept.isEmpty { Hairline(); details }
                    }
                    .holdsThePageWidth()
                }
                .ignoresSafeArea(.container, edges: .top)
                closeButton
                    .padding(.leading, 16)
                    .padding(.top, 6)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    // MARK: Header

    /// Cancel, as the climb screens draw going back: a glyph in a dashed
    /// ring over the picture.
    private var closeButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "xmark")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Color.black.opacity(0.25)))
                .overlay(Circle().strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                            .foregroundStyle(.white.opacity(0.9)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Cancel")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Scan a route")
                .font(Theme.heading(19))
                .foregroundStyle(Theme.ink)
            MicroLabel(text: image == nil ? "Photograph the wall" : "Pick the route's color")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 4)
    }

    // MARK: The wall

    /// The photograph, at its own shape.
    ///
    /// It used to sit in a box of a fixed height with the picture fitted inside
    /// it, which put black down both sides of every portrait photo: a letterbox
    /// around the one thing on this screen worth looking at. The box now takes
    /// the picture's own aspect at the full width of the phone, so the image
    /// runs edge to edge and nothing is cropped. A tall photograph makes a tall
    /// stage, and the page scrolls, which it already did.
    /// Pinch to zoom and drag to pan, so a tap on a small hold lands on it.
    @State private var zoom: CGFloat = 1
    @State private var zoomAtStart: CGFloat = 1
    @State private var pan: CGSize = .zero
    @State private var panAtStart: CGSize = .zero

    private func stage(_ ui: UIImage) -> some View {
        let aspect = ui.size.height > 0 ? ui.size.width / ui.size.height : 0.75
        return GeometryReader { geo in
            let rect = CGRect(origin: .zero, size: geo.size)
            ZStack {
                Image(uiImage: ui)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()

                // Everything Trace thinks is on the route.
                let ink = RouteInk(hex: chosen?.hex ?? "#888888")
                // Which of them wear a Start or a Finish sticker. Worked out
                // here rather than per hold: the engine answers in positions
                // into the kept list, so it has to see the whole list at once.
                let onRoute = kept
                let elsewhere = swatches.filter { $0.id != chosen?.id }
                    .flatMap { $0.holds.map(\.rect) }
                // Scan boxes on both sides of the comparison, never retraced
                // ones. `sharpened` keeps a hold's id and replaces its rect
                // with the box around the new outline, and those come out
                // smaller than the hold. `swatches` is not retraced, so once
                // the retrace landed this route's holds were being measured
                // against a sticker while every other route's were measured
                // the old way: the gap to the tag grew, and the start either
                // fell outside tagReach or lost the tie to a neighbouring
                // route's hold. The badge was right until the retrace
                // arrived and then moved or vanished.
                let mine = taggingBoxes
                let starts = Set(CoverageEngine.startHolds(
                    holds: mine, tags: tags, others: elsewhere)
                    .compactMap { onRoute.indices.contains($0) ? onRoute[$0].id : nil })
                let finishes = Set(CoverageEngine.finishHolds(
                    holds: mine, tags: tags, others: elsewhere)
                    .compactMap { onRoute.indices.contains($0) ? onRoute[$0].id : nil })
                ForEach(holds + added) { hold in
                    let dropped = self.dropped.contains(hold.id)
                    let shape = HoldOutline(outline: hold.outline, box: hold.rect, frame: rect)
                    if dropped {
                        shape.stroke(Theme.ink3.opacity(0.5), style: StrokeStyle(lineWidth: 1, lineJoin: .round))
                            .contentShape(shape)
                            .onTapGesture { toggle(hold) }
                    } else {
                        // The route's own colour on its holds, cased so it
                        // reads on the wall behind.
                        shape.stroke(ink.casing, style: StrokeStyle(lineWidth: 4.5, lineJoin: .round))
                            .overlay(shape.stroke(ink.color, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round)))
                            .contentShape(shape)
                            .onTapGesture { toggle(hold) }

                        // What this hold is, above it. Start and finish come
                        // from the stickers on the wall and are worth saying
                        // plainly; the shape is a reading and says so by
                        // being absent whenever it is not a clear one.
                        HoldBadge(start: starts.contains(hold.id),
                                  finish: finishes.contains(hold.id))
                            .position(x: rect.minX + hold.rect.midX * rect.width,
                                      y: rect.minY + hold.rect.minY * rect.height - 13)
                            .allowsHitTesting(false)
                        // Only where the shape says so plainly. The engine
                        // ranks the four prototypes and sets `uncertain` when
                        // the nearest two are within a hair of each other,
                        // and nothing read it, so every hold wore a label.
                        // On the twenty six labelled holds that is ten right
                        // out of twenty six, which is what always answering
                        // "jugs" scores. Shown only where the call is clear
                        // it is seven out of twelve, and fourteen holds say
                        // nothing rather than something wrong.
                        if let guess = holdAssessments[hold.id], !guess.uncertain {
                            Text(guess.kind.label + "?")
                                .font(Theme.mono(8, weight: .bold))
                                .padding(3)
                                .background(Theme.chalk.opacity(0.9))
                                .foregroundStyle(Theme.ink)
                                .position(x: rect.minX + hold.rect.midX * rect.width,
                                          y: rect.minY + hold.rect.maxY * rect.height + 8)
                                .allowsHitTesting(false)
                        }
                    }
                }

            }
            .contentShape(Rectangle())
            .onTapGesture { location in
                // Taps arrive in the picture's own space, before the zoom,
                // so a zoomed tap maps like an unzoomed one.
                guard rect.contains(location) else { return }
                add(at: CGPoint(x: (location.x - rect.minX) / rect.width,
                                y: (location.y - rect.minY) / rect.height))
            }
            // The picture, and everything drawn on it, scaled and slid
            // together; the frame stays put and clips.
            .scaleEffect(zoom, anchor: .topLeading)
            .offset(pan)
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
            .gesture(
                MagnifyGesture()
                    .onChanged { v in
                        zoom = min(max(zoomAtStart * v.magnification, 1), 5)
                        pan = clamped(pan, zoom: zoom, in: geo.size)
                    }
                    .onEnded { _ in zoomAtStart = zoom; panAtStart = pan }
                    .simultaneously(with: DragGesture(minimumDistance: 8)
                        .onChanged { v in
                            guard zoom > 1 else { return }
                            pan = clamped(CGSize(width: panAtStart.width + v.translation.width,
                                                 height: panAtStart.height + v.translation.height),
                                          zoom: zoom, in: geo.size)
                        }
                        .onEnded { _ in panAtStart = pan })
            )
            .overlay(alignment: .bottom) { if reading { ScanProgress(progress: progress) } }
            .overlay(alignment: .bottomTrailing) {
                if zoom > 1.01 {
                    Button {
                        withAnimation(.easeOut(duration: 0.2)) { zoom = 1; pan = .zero }
                        zoomAtStart = 1; panAtStart = .zero
                    } label: {
                        Text("Reset zoom")
                            .font(Theme.ui(12.5, .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .background(Color.black.opacity(0.55), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(10)
                }
            }
        }
        .aspectRatio(aspect, contentMode: .fit)
        .frame(maxWidth: .infinity)
    }

    /// The wall's own colors, offered rather than asked for.
    ///
    /// A gym sets routes in colors. Standing at the bottom of the wall that is
    /// the first thing anybody sees, and it is the first thing this screen
    /// should show: the colors that are on this wall, with how many holds each
    /// one has. Tapping a hold still works, and is the way out when a route is
    /// set in two shades of the same green, but nobody has to start there.
    @ViewBuilder
    private var colors: some View {
        if reading {
            MicroLabel(text: "Reading the wall")
        } else if !swatches.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                MicroLabel(text: "Routes on this wall")
                // Wrapped, not a row. A real wall has ten colours on it and a
                // single row of chips either runs off the edge of the phone or
                // hides the ones that did not fit, which on this screen means
                // hiding a route.
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 46), spacing: 9,
                                             alignment: .leading)],
                          alignment: .leading, spacing: 10) {
                    ForEach(swatches) { swatch in
                        Button { pick(swatch) } label: { chip(swatch) }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(swatch.holds.count) holds")
                    }
                }
            }
        }
    }

    private func chip(_ swatch: RouteScanner.Swatch) -> some View {
        let on = chosen?.id == swatch.id
        return VStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color(hex: UInt32(swatch.hex.dropFirst(), radix: 16) ?? 0x888888))
                .frame(width: 42, height: 34)
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .stroke(on ? Theme.ink : Theme.line, lineWidth: on ? 2.5 : 1))
            HStack(spacing: 4) {
                Text("\(swatch.holds.count)")
                    .font(Theme.mono(10.5, weight: on ? .medium : .regular))
                if let variant = swatch.variant {
                    Text("·\(variant)")
                        .font(Theme.mono(9.5, weight: .medium))
                }
            }
            .foregroundStyle(on ? Theme.ink : Theme.ink3)
        }
        .contentShape(Rectangle())
    }

    // MARK: Controls

    private var controls: some View {
        VStack(alignment: .leading, spacing: 14) {
            colors

            HStack {
                // Not "Reading the wall" again: the colours block above says
                // that already, and it said it twice on every scan.
                if reading {
                    EmptyView()
                } else if kept.isEmpty {
                    MicroLabel(text: swatches.isEmpty
                               ? "No route colors found. Tap the holds to add them."
                               : "Pick a color above.")
                } else {
                    HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(hex: UInt32(colorHex.dropFirst(), radix: 16) ?? 0x888888))
                            .frame(width: 13, height: 13)
                        MicroLabel(text: "\(kept.count) hold\(kept.count == 1 ? "" : "s") on this route")
                    }
                }
                Spacer()
                Button("START OVER") { startOver() }
                    .font(Theme.mono(10, weight: .medium))
                    .tracking(1.2)
                    .foregroundStyle(Theme.ink3)
            }

            if asideCount > 0 {
                HStack(alignment: .top, spacing: 7) {
                    Image(systemName: "square.split.diagonal")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.accentText)
                    Text("\(asideCount) hold\(asideCount == 1 ? "" : "s") of this color \(asideCount == 1 ? "sits" : "sit") on another panel and \(asideCount == 1 ? "was" : "were") left out. Tap one to add it.")
                        .font(Theme.ui(13))
                        .foregroundStyle(Theme.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            // Whether the photograph has the whole route. Said once, under
            // the count, so a scan of two thirds of a boulder is not saved
            // as a boulder.
            if let sentence = coverage?.sentence {
                HStack(alignment: .top, spacing: 7) {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.accentText)
                    Text(sentence)
                        .font(Theme.ui(13))
                        .foregroundStyle(Theme.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            // No tolerance slider. Asking a climber to tune a colour distance
            // until their route appears is asking them to do the computer's job
            // with a control whose effect nobody can predict. The two things
            // they can actually judge are whether a box belongs to the route
            // and whether a hold was missed, so those are the two things the
            // photograph takes.
            Text("Tap a hold Trace missed to add it. Tap any outline to drop a hold that is not part of the route. Pinch to zoom in for a closer tap.")
                .font(Theme.body(12))
                .foregroundStyle(Theme.ink3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
    }

    // MARK: Saving

    private var details: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(micro: "Save it", title: "Which gym is this?")

            if !store.gyms.isEmpty {
                // Rows drawn like the fields under them, so the list and the
                // text box read as one form rather than a box dropped into it.
                VStack(spacing: 8) {
                    ForEach(store.gyms) { gym in
                        let on = selectedGym?.id == gym.id
                        Button {
                            selectedGym = gym; gymName = ""
                        } label: {
                            HStack {
                                Text(gym.name)
                                    .font(Theme.ui(15))
                                    .foregroundStyle(Theme.ink)
                                Spacer()
                                Image(systemName: "checkmark")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(width: 24, height: 24)
                                    .background(Circle().fill(Theme.blue))
                                    .opacity(on ? 1 : 0)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 13)
                            .background(on ? Theme.blueWash : Theme.surface2)
                            .clipShape(RoundedRectangle(cornerRadius: Theme.r, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: Theme.r, style: .continuous)
                                        .stroke(on ? Theme.blue : .clear, lineWidth: 1.5))
                            .contentShape(RoundedRectangle(cornerRadius: Theme.r, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }

            field("New gym", text: $gymName, placeholder: "Brooklyn Boulders")
                .onChange(of: gymName) { _, v in if !v.isEmpty { selectedGym = nil } }

            field("Route", text: $routeName, placeholder: "Blue slab by the fan")

            VStack(alignment: .leading, spacing: 7) {
                MicroLabel(text: "Grade")
                if !grades.isEmpty {
                    HStack(spacing: 7) {
                        ForEach(grades.prefix(4), id: \.self) { g in
                            Button { grade = g } label: {
                                Text(g)
                                    .font(Theme.mono(11, weight: .medium))
                                    .foregroundStyle(grade == g ? Theme.ground : Theme.ink)
                                    .padding(.horizontal, 10).padding(.vertical, 6)
                                    .background(grade == g ? Theme.button : Color.clear)
                                    .overlay(RoundedRectangle(cornerRadius: Theme.rSmall)
                                        .stroke(grade == g ? Color.clear : Theme.lineStrong, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Text("Read off the tag in your photo.")
                        .font(Theme.body(11.5)).foregroundStyle(Theme.ink3)
                }
                textField($grade, placeholder: "V4")
            }

            FlatButton(title: refining ? "Refining holds…" : "Save to gym", filled: true) { save() }
                .disabled(refining || reading)
                .disabled(selectedGym == nil && gymName.trimmingCharacters(in: .whitespaces).isEmpty)
                .opacity(selectedGym == nil && gymName.trimmingCharacters(in: .whitespaces).isEmpty ? 0.4 : 1)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 22)
        .padding(.bottom, 30)
    }

    private func field(_ label: String, text: Binding<String>, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            MicroLabel(text: label)
            textField(text, placeholder: placeholder)
        }
    }

    private func textField(_ text: Binding<String>, placeholder: String) -> some View {
        TextField("", text: text, prompt: Text(placeholder).foregroundStyle(Theme.ink3))
            .font(Theme.body(15))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 13).padding(.vertical, 12)
            // Clipped to the border's shape. Unclipped, the fill is a square
            // behind a rounded outline and its corners show as a halo.
            .background(Theme.surface,
                        in: RoundedRectangle(cornerRadius: Theme.r, style: .continuous))
    }

    // MARK: Work

    private func adopt(_ picked: UIImage) {
        // One set of pixels, one way up: see UIImage.upright.
        let ui = picked.upright
        image = ui
        reset()
        zoom = 1; zoomAtStart = 1; pan = .zero; panAtStart = .zero
        guard let cg = ui.cgImage else { return }
        readTheWall(cg)
        let request = scanID
        Task {
            let found = await RouteScanner.readGrades(in: cg)
            await MainActor.run {
                guard scanID == request else { return }
                grades = found
                if grade.isEmpty, let first = found.first { grade = first }
            }
        }
    }

    private func load(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self),
              let ui = UIImage(data: data) else { return }
        await MainActor.run { adopt(ui); pickerItem = nil }
    }

    /// Read the colors, then lead with the best of them.
    ///
    /// Opening straight onto the strongest route is the difference between a
    /// screen that has done something and a screen waiting to be told what to
    /// do. It is one tap to any of the others.
    /// How far the read has got, for the bar over the picture: the colours
    /// are most of the work, then the stickers, then the panels.
    @State private var progress = 0.0

    private func readTheWall(_ cg: CGImage) {
        let request = UUID()
        scanID = request
        reading = true
        progress = 0.04
        withAnimation(.easeOut(duration: 2.2)) { progress = 0.55 }
        Task.detached {
            // A climber standing in the shot is not a route.
            let people = Bitmap(cg, targetWidth: RouteScanner.paletteWidth).flatMap {
                PeopleEngine.mask(in: cg, width: $0.width, height: $0.height)
            }
            let coarse = RouteScanner.palette(in: cg, excluding: people)
            let read = RouteScanner.recoveringSmallHolds(coarse, in: cg, excluding: people)
            await MainActor.run { withAnimation(.easeOut(duration: 0.4)) { progress = 0.72 } }
            let writing = await RouteScanner.readTags(in: cg)
            await MainActor.run { withAnimation(.easeOut(duration: 0.4)) { progress = 0.88 } }
            // Writing on a hold means it is not a hold.
            var found = RouteScanner.withoutStickers(read, text: writing.text)
            // The same plastic colour can be used for two separate problems.
            // Split only when the photograph gives us enough spatial or
            // start/finish evidence; otherwise keep the colour together rather
            // than pretending Trace knows the setter's intent.
            found = RouteScanner.splitSameColorRoutes(found, tags: writing.tags)
            // The panels, so a route stays on its own; and the mat and the
            // top, so nothing off the wall is a hold.
            let bmp = Bitmap(cg, targetWidth: RouteScanner.workingWidth)
            let faces = bmp.map { FaceEngine.read(in: $0) } ?? FaceEngine.Reading(seams: [], floor: nil, top: nil)
            let wall = bmp.map { RouteScanner.groundColors(in: $0) } ?? []
            let size = (width: bmp?.width ?? 1, height: bmp?.height ?? 1)
            found = RouteScanner.onTheWall(found, reading: faces, width: size.width, height: size.height)
            // Then each one looked at: is it a hold or a patch of wall, and
            // is there a hold on the wall that none of them is.
            found = HoldFinder.settled(found, text: writing.text, reading: faces, size: size, in: cg)
            // Settled, so the main-actor block reads a value and not a
            // variable another task could still be writing.
            let settled = found
            await MainActor.run {
                guard request == scanID else { return }
                withAnimation(.easeOut(duration: 0.25)) { progress = 1 }
                swatches = settled
                tags = writing.tags
                self.writing = writing.text
                seams = faces.seams
                seamSize = size
                wallColours = wall
                reading = false
                if let first = settled.first { pick(first) }
            }
        }
    }

    /// Choosing a colour shows the route that was found when the wall was
    /// read. There is no second pass, so there is nothing to wait for and
    /// nothing that can disagree with the number on the chip.
    private func pick(_ swatch: RouteScanner.Swatch) {
        chosen = swatch
        colorHex = swatch.hex
        holds = swatch.holds
        holdAssessments = [:]
        // Holds of this colour on another panel start out set aside. They
        // are drawn faint and a tap brings any of them in, the same as a
        // hold dropped by hand.
        let split = FaceEngine.split(swatch.holds, lines: seams, width: seamSize.width, height: seamSize.height)
        dropped = Set(split.aside.map(\.id))
        asideCount = split.aside.count
        // Taps belong to the colour they were made on. Left in place they
        // carried from one route to the next, and a green route came back
        // with five holds that had been tapped on the beige one.
        added = []
        sharpen(swatch)
    }

    /// Retrace the chosen route's outlines on the photograph itself, where a
    /// small hold is forty pixels across rather than ten and comes out the
    /// shape it is. Only the route being looked at, and after it is already
    /// on screen: doing it for all ten colours during the scan added most of
    /// a second to every wall for nine routes nobody opened.
    private func sharpen(_ swatch: RouteScanner.Swatch) {
        guard let cg = image?.cgImage else { return }
        refining = true
        let colour = swatch.lab, rough = swatch.holds, id = swatch.id
        // Every other colour on the wall, the wall's own among them, so a
        // pixel joins the hold only when this route is the nearest of them.
        let rivals = swatches.map(\.lab) + wallColours
        let wall = wallColours
        let others = swatches.filter { $0.id != id }.flatMap(\.holds), text = writing
        let prototypes = store.holdPrototypes
        Task.detached(priority: .userInitiated) {
            // The colour's edge, then the object's: the first is the hold as
            // far as its colour goes, the second takes in the chalk.
            let crisp = HoldEdgeEngine.lifted(
                RouteScanner.sharpened(rough, in: cg, color: colour, against: rivals, wall: wall),
                from: rough, color: colour, others: others, text: text, in: cg)
            let types = HoldShapeEngine.assess(holds: crisp.map(\.rect), colour: colour, in: cg, prototypes: prototypes)
            let assessments = Dictionary(uniqueKeysWithValues: zip(crisp, types).compactMap { hold, assessment in
                assessment.map { (hold.id, $0) }
            })
            await MainActor.run {
                // The climber may have moved on to another colour, or
                // tapped a hold out, while this was running.
                guard chosen?.id == id else { return }
                refining = false
                holds = crisp
                holdAssessments.merge(assessments) { _, new in new }
            }
        }
    }

    /// Keep the zoomed picture covering its frame: no empty strip on any side.
    private func clamped(_ p: CGSize, zoom: CGFloat, in size: CGSize) -> CGSize {
        let maxX = size.width * (zoom - 1), maxY = size.height * (zoom - 1)
        return CGSize(width: min(max(p.width, -maxX), 0), height: min(max(p.height, -maxY), 0))
    }

    /// A hold the scan missed, pointed at.
    ///
    /// The blob is grown out from the tapped pixel, so a hold added by hand has
    /// the same outline as one found by the scan. When the tap grows into
    /// something that is not a hold, usually the wall itself, a plain box goes
    /// down instead: a tap that does nothing is indistinguishable from a tap
    /// that missed.
    private func add(at point: CGPoint) {
        guard let cg = image?.cgImage else { return }
        if let found = RouteScanner.hold(in: cg, at: point, route: chosen?.lab) {
            if let duplicate = (holds + added).first(where: { RouteScanner.sameInstance($0.rect, found.rect) }) {
                dropped.remove(duplicate.id)
            } else {
                added.append(found)
            }
        } else {
            let size = 0.055
            added.append(RouteScanner.Hold(
                rect: CGRect(x: point.x - size / 2, y: point.y - size / 2,
                             width: size, height: size),
                area: size * size))
        }
    }

    /// The chosen color, found again at full resolution. The swatch's own holds
    /// come from the coarse pass that read the whole wall, which is right for
    /// counting them and not good enough to draw boxes from.
    private func toggle(_ hold: RouteScanner.Hold) {
        if dropped.contains(hold.id) { dropped.remove(hold.id) } else { dropped.insert(hold.id) }
    }

    private func reset() {
        scanID = UUID()
        refining = false
        reading = false
        tags = []; writing = []; seams = []; wallColours = []; asideCount = 0
        holds = []; added = []; dropped = []; chosen = nil; swatches = []; holdAssessments = [:]
    }

    /// Back to the photograph, with the wall read again. Clearing the colors
    /// and leaving them cleared would put the screen in a state it cannot get
    /// into on its own: a photograph with nothing offered about it.
    private func startOver() {
        reset()
        if let cg = image?.cgImage { readTheWall(cg) }
    }

    private func save() {
        guard !reading, !refining, !kept.isEmpty, let ui = image, let data = ui.jpegData(compressionQuality: 0.72) else { return }
        let gym = selectedGym ?? store.addGym(named: gymName)
        guard let filename = try? store.saveRoutePhoto(data) else { return }

        let route = Route(
            gymID: gym.id,
            name: routeName,
            grade: grade.trimmingCharacters(in: .whitespaces),
            colorHex: colorHex,
            photoFilename: filename,
            holds: kept.map { $0.rect },
            outlines: kept.map { $0.outline },
            continues: coverage.map { Array($0.continues) },
            // Scan boxes, for the reason given where the badges are drawn:
            // the saved route must agree with what was on screen.
            startHolds: CoverageEngine.startHolds(
                holds: taggingBoxes, tags: tags,
                others: swatches.filter { $0.id != chosen?.id }.flatMap { $0.holds.map(\.rect) }),
            finishHolds: CoverageEngine.finishHolds(
                holds: taggingBoxes, tags: tags,
                others: swatches.filter { $0.id != chosen?.id }.flatMap { $0.holds.map(\.rect) }),
            holdAssessments: kept.map { holdAssessments[$0.id] }
        )
        store.save(route)
        dismiss()
        // After the cover has gone, so the push lands on a settled stack.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { store.justSaved = route }
    }
}

// MARK: - Camera stills
//
// The video capture path is built for climbs. Scanning wants one photograph.

/// A bar along the foot of the photograph while the wall is being read,
/// filling as the read goes: the colours, then the stickers, then the
/// panels. A still picture with a label under it looked stuck.
struct ScanProgress: View {
    let progress: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Analyzing routes")
                .font(Theme.mono(11, weight: .medium))
                .tracking(1.2)
                .foregroundStyle(.white)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.3))
                    Capsule().fill(Theme.chalk)
                        .frame(width: max(6, geo.size.width * min(1, max(0, progress))))
                }
            }
            .frame(height: 4)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(LinearGradient(colors: [Color.black.opacity(0), Color.black.opacity(0.45)],
                                   startPoint: .top, endPoint: .bottom))
        .allowsHitTesting(false)
        .accessibilityLabel("Analyzing routes")
    }
}

/// Which hold the route starts and finishes on, printed over it on the scan.
///
/// Read off the Start and Finish stickers beside the holds, so this is the
/// wall's own word for it rather than a guess. There is no badge for what
/// shape the hold is: HoldShapeEngine gets that right 35% of the time, which
/// is worse than answering "jugs" for everything, and a hold labelled Crimp
/// that is plainly a jug is worse than a hold labelled nothing, because the
/// climber trusts it and plans a move off it.
struct HoldBadge: View {
    let start: Bool
    let finish: Bool

    var body: some View {
        if start || finish {
            Text(start ? "START" : "FINISH")
                .font(Theme.ui(9.5, .bold))
                .tracking(0.6)
                .foregroundStyle(.white)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(Capsule().fill(start ? Theme.ok : Theme.accentText))
                .fixedSize()
                .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
        }
    }
}
