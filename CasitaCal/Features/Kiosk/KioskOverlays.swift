import CoreImage
import SwiftUI

/// Covers the dashboard when the kiosk is idle (slideshow) or asleep (night clock).
/// Any touch returns to the dashboard (handled by KioskController's window recognizer).
struct KioskOverlay: View {
    @Environment(KioskController.self) private var kiosk

    var body: some View {
        ZStack {
            switch kiosk.mode {
            case .active:
                EmptyView()
            case .slideshow:
                SlideshowView()
                    .transition(.opacity)
            case .sleep:
                SleepClockView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.8), value: kiosk.mode)
    }
}

/// Full-screen crossfading photos with the time, weather and what's next.
/// Swipe left or right for the next or previous photo; the heart in the corner favorites or
/// unfavorites the photo; any other tap goes back to the dashboard.
struct SlideshowView: View {
    @Environment(PhotoLibrary.self) private var photos
    @Environment(EventStore.self) private var events
    @Environment(MemberStore.self) private var members
    @Environment(KioskController.self) private var kiosk

    @State private var current: SlideshowFrame?
    @State private var index = 0
    @State private var order: [String] = []
    @State private var zoom = false
    /// Bumps for every new slide; restarts the timer, so a swipe gets a full turn on screen.
    @State private var slide = 0
    /// The side a swiped-to photo slides in from (nil for the timer's crossfade).
    @State private var edge: Edge?
    /// Photos unfavorited while showing the Favorites album: left out once you move past them.
    @State private var dropOnLeave: Set<String> = []
    @State private var favoriteFailed = false

    static let secondsPerPhoto: Double = 10

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottomLeading) {
                Color.black
                if let current {
                    SlideshowPhoto(frame: current, screen: geo.size, zoom: zoom)
                        .id(current.id)
                        .transition(photoTransition)
                } else if photos.assetIDs.isEmpty || order.isEmpty {
                    emptyState
                }
                LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .center, endPoint: .bottom)
                    .allowsHitTesting(false)
                if let current {
                    HStack(alignment: .center, spacing: 4) {
                        PhotoCaption(details: current.details)
                            .id(current.id)
                            .transition(.opacity)
                        if let isFavorite = current.isFavorite {
                            FavoriteHeart(isFavorite: isFavorite, failed: favoriteFailed, action: toggleFavorite)
                        }
                    }
                    .padding(.top, 28)
                    .padding(.leading, 28)
                    .padding(.trailing, current.isFavorite == nil ? 40 : 28)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                }
                infoPanel
                    .padding(40)
                    .allowsHitTesting(false) // a tap on the weather or the time still leaves the slideshow
            }
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .gesture(
                TapGesture()
                    .exclusively(before: DragGesture(minimumDistance: 10))
                    .onEnded { value in
                        switch value {
                        case .first:
                            kiosk.registerInteraction()
                        case .second(let drag):
                            guard let swipe = SlideshowStep.swipe(drag.translation) else {
                                kiosk.registerInteraction() // a drag up or down counts as a tap
                                return
                            }
                            kiosk.noteSlideshowActivity()
                            move(by: swipe == .next ? 1 : -1, from: swipe == .next ? .trailing : .leading)
                        }
                    }
            )
            .task(id: photos.assetIDs) {
                order = photos.assetIDs.shuffled()
                index = 0
                edge = nil
                dropOnLeave = []
                if order.isEmpty { current = nil }
                slide += 1
            }
            .task(id: slide) {
                await showSlide(size: CGSize(width: geo.size.width * 2, height: geo.size.height * 2))
            }
        }
        .ignoresSafeArea()
        .statusBarHidden()
        .onAppear { if photos.canRead { photos.reload() } }
    }

    private var photoTransition: AnyTransition {
        guard let edge else { return .opacity }
        return .asymmetric(insertion: .move(edge: edge), removal: .move(edge: edge == .trailing ? .leading : .trailing))
    }

    /// Loads and shows `order[index]`, then moves on after `secondsPerPhoto` unless a swipe got there first.
    private func showSlide(size: CGSize) async {
        guard order.indices.contains(index) else { return }
        let id = order[index]
        async let details = photos.details(for: id)
        let next = await photos.image(for: id, size: size)
        if let next {
            let backdrop = await SlideshowFit.backdrop(of: next)
            let caption = await details
            guard !Task.isCancelled else { return }
            zoom = false
            favoriteFailed = false
            withAnimation(.easeInOut(duration: edge == nil ? 1.2 : 0.45)) {
                current = SlideshowFrame(assetId: id, photo: next, backdrop: backdrop, details: caption,
                                         isFavorite: photos.favoriteState(for: id))
            }
            withAnimation(.linear(duration: Self.secondsPerPhoto + 2)) { zoom = true }
        }
        try? await Task.sleep(for: .seconds(Self.secondsPerPhoto))
        guard !Task.isCancelled else { return }
        move(by: 1, from: nil)
    }

    private func move(by step: Int, from edge: Edge?) {
        guard order.indices.contains(index) else { return }
        let dropping = dropOnLeave.remove(order[index]) != nil
        (order, index) = SlideshowStep.leave(order, at: index, by: step, dropping: dropping)
        self.edge = edge
        if order.isEmpty {
            withAnimation(.easeInOut(duration: 0.6)) { current = nil }
            return
        }
        slide += 1
    }

    private func toggleFavorite() {
        guard let frame = current, let was = frame.isFavorite else { return }
        kiosk.noteSlideshowActivity()
        setShownFavorite(!was, for: frame.assetId)
        favoriteFailed = false
        Task {
            do {
                try await photos.setFavorite(!was, for: frame.assetId)
            } catch {
                setShownFavorite(was, for: frame.assetId)
                if current?.assetId == frame.assetId { favoriteFailed = true }
            }
        }
    }

    private func setShownFavorite(_ favorite: Bool, for assetId: String) {
        if current?.assetId == assetId { current?.isFavorite = favorite }
        guard photos.selectedAlbum?.isFavorites == true else { return }
        if favorite { dropOnLeave.remove(assetId) } else { dropOnLeave.insert(assetId) }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "photo.on.rectangle.angled").font(.system(size: 56))
            Text(photos.selectedAlbumId == nil ? "Choose a photo album in Settings" : "No photos in this album yet")
                .font(.title2)
        }
        .foregroundStyle(.white.opacity(0.7))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var infoPanel: some View {
        HStack(alignment: .bottom) {
            TimelineView(.everyMinute) { ctx in
                VStack(alignment: .leading, spacing: 4) {
                    Text(ctx.date, format: .dateTime.hour().minute())
                        .font(.system(size: 88, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text(ctx.date, format: .dateTime.weekday(.wide).month(.wide).day())
                        .font(.title.weight(.medium))
                    if let next = nextEvent(after: ctx.date) {
                        Label {
                            Text("\(next.title) · \(next.isAllDay ? "today" : next.start.formatted(date: .omitted, time: .shortened))")
                        } icon: {
                            Image(systemName: "calendar")
                        }
                        .font(.title2.weight(.semibold))
                        .padding(.top, 6)
                    }
                    TonightDinnerCard()
                }
            }
            Spacer()
            WeatherBadge(style: .large)
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.4), radius: 8)
    }

    private func nextEvent(after now: Date) -> CalendarEvent? {
        let endOfDay = Calendar.app.date(byAdding: .day, value: 1, to: Calendar.app.startOfDay(for: now))!
        return events.events
            .filter { $0.end > now && $0.start < endOfDay }
            .filter { EventMapper.isVisible($0, members: members.members, hidden: members.hiddenMemberIDs) }
            .sorted { ($0.isAllDay ? 1 : 0, $0.start) < ($1.isAllDay ? 1 : 0, $1.start) }
            .first
    }
}

private struct SlideshowFrame: Identifiable {
    let id = UUID()
    let assetId: String
    let photo: UIImage
    let backdrop: UIImage?
    let details: PhotoLibrary.Details
    /// nil when the photo can't be favorited (iCloud Shared Album photos).
    var isFavorite: Bool?
}

/// A small, quiet heart in the corner: filled for a favorite. Tapping it switches the favorite
/// in Photos; tap again to undo.
private struct FavoriteHeart: View {
    let isFavorite: Bool
    let failed: Bool
    let action: () -> Void

    var body: some View {
        HStack(spacing: 2) {
            if failed {
                Text("Couldn't update")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.white.opacity(0.7))
                    .shadow(color: .black.opacity(0.6), radius: 6)
                    .transition(.opacity)
            }
            Button(action: action) {
                Image(systemName: isFavorite ? "heart.fill" : "heart")
                    .font(.title3.weight(.medium))
                    .contentTransition(.symbolEffect(.replace))
                    .foregroundStyle(.white.opacity(isFavorite ? 0.8 : 0.55))
                    .shadow(color: .black.opacity(0.6), radius: 6)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isFavorite ? "Unfavorite" : "Favorite")
        }
        .animation(.easeInOut, value: failed)
    }
}

/// The slideshow's swipe and step rules (unit-tested).
enum SlideshowStep {
    enum Swipe: Equatable { case next, previous }

    /// How far a finger has to travel sideways for a swipe.
    static let swipeDistance: CGFloat = 60

    /// Left is next, right is previous. Mostly-sideways only, so a drag up or down still counts as a tap.
    static func swipe(_ translation: CGSize) -> Swipe? {
        let across = abs(translation.width)
        guard across >= swipeDistance, across > abs(translation.height) * 1.5 else { return nil }
        return translation.width < 0 ? .next : .previous
    }

    /// The order and index after stepping `step` (+1 or -1) away from `index`, wrapping at both ends.
    /// When `dropping`, the photo being left is taken out of the order first.
    static func leave(_ order: [String], at index: Int, by step: Int, dropping: Bool) -> (order: [String], index: Int) {
        var order = order
        var i = index
        if dropping, order.indices.contains(i) {
            order.remove(at: i)
            if step > 0 { i -= 1 } // the next photo has slid into this spot
        }
        guard !order.isEmpty else { return ([], 0) }
        let n = order.count
        return (order, ((i + step) % n + n) % n)
    }
}

/// A quiet "where · when" line in the corner, e.g. "Santa Fe, NM · June 14, 2019".
private struct PhotoCaption: View {
    let details: PhotoLibrary.Details

    var body: some View {
        if details.taken != nil || details.place != nil {
            HStack(spacing: 6) {
                if let place = details.place {
                    Image(systemName: "mappin.and.ellipse").imageScale(.small)
                    Text(place)
                }
                if details.place != nil, details.taken != nil { Text("·") }
                if let taken = details.taken {
                    Text(taken, format: .dateTime.month(.wide).day().year())
                }
            }
            .font(.title3.weight(.medium))
            .lineLimit(1)
            .foregroundStyle(.white.opacity(0.8))
            .shadow(color: .black.opacity(0.6), radius: 6)
            .allowsHitTesting(false)
        }
    }
}

/// One slide. Photos close to the screen's shape fill it; anything else is shown whole over a blurred
/// copy of itself, so a portrait photo on a landscape iPad keeps everyone's heads.
private struct SlideshowPhoto: View {
    let frame: SlideshowFrame
    let screen: CGSize
    let zoom: Bool

    var body: some View {
        if SlideshowFit.fillsScreen(photo: frame.photo.size, screen: screen) {
            filled(frame.photo, zoomedTo: 1.04)
        } else {
            ZStack {
                filled(frame.backdrop ?? frame.photo, zoomedTo: 1.08)
                    .overlay(Color.black.opacity(0.2))
                Image(uiImage: frame.photo)
                    .resizable()
                    .scaledToFit()
                    .frame(width: screen.width, height: screen.height)
                    .shadow(color: .black.opacity(0.35), radius: 24)
            }
        }
    }

    private func filled(_ image: UIImage, zoomedTo amount: CGFloat) -> some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFill()
            .frame(width: screen.width, height: screen.height)
            .scaleEffect(zoom ? amount : 1) // gentle Ken Burns
            .clipped()
    }
}

enum SlideshowFit {
    /// True when filling the screen would trim only a sliver of the photo.
    static func fillsScreen(photo: CGSize, screen: CGSize) -> Bool {
        guard photo.width > 0, photo.height > 0, screen.width > 0, screen.height > 0 else { return true }
        let photoShape = photo.width / photo.height
        let screenShape = screen.width / screen.height
        return min(photoShape, screenShape) / max(photoShape, screenShape) >= 0.88
    }

    /// A small, already-blurred copy, cheap enough to crossfade and zoom on an older iPad.
    static func backdrop(of photo: UIImage) async -> UIImage? {
        await Task.detached(priority: .utility) { makeBackdrop(photo) }.value
    }

    private static func makeBackdrop(_ photo: UIImage) -> UIImage? {
        guard photo.size.width > 0 else { return nil }
        let width: CGFloat = 240
        let size = CGSize(width: width, height: (photo.size.height * width / photo.size.width).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            photo.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let input = CIImage(image: small), let blur = CIFilter(name: "CIGaussianBlur") else { return small }
        blur.setValue(input.clampedToExtent(), forKey: kCIInputImageKey)
        blur.setValue(8.0, forKey: kCIInputRadiusKey)
        guard let output = blur.outputImage?.cropped(to: input.extent),
              let rendered = CIContext().createCGImage(output, from: input.extent) else { return small }
        return UIImage(cgImage: rendered)
    }
}

/// Night mode: near-black screen with a soft clock.
struct SleepClockView: View {
    var body: some View {
        ZStack {
            Color.black
            TimelineView(.everyMinute) { ctx in
                VStack(spacing: 6) {
                    Text(ctx.date, format: .dateTime.hour().minute())
                        .font(.system(size: 120, weight: .light, design: .rounded))
                        .monospacedDigit()
                    Text(ctx.date, format: .dateTime.weekday(.wide).month(.wide).day())
                        .font(.title2)
                }
                .foregroundStyle(.white.opacity(0.35))
            }
        }
        .ignoresSafeArea()
        .statusBarHidden()
    }
}
