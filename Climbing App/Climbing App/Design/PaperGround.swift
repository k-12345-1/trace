import SwiftUI

/// The page.
///
/// It used to be the logo's paper with the logo's grain multiplied over it,
/// which is where the app's cream came from: the tile carries the paper's own
/// color, so a white ground under it still came out tan. The ground is white
/// now, the same white the website stands on, so there is nothing to multiply.
struct PaperGround: View {
    /// It takes taps, the way the plain color it replaced did. It is always the
    /// bottom layer, so a tap that reaches it is a tap on empty page, and the
    /// add panel's scrim relies on exactly that to close itself.
    var body: some View {
        Theme.ground
            .ignoresSafeArea()
    }
}

/// The same ground, for a header that has to be opaque over scrolling text.
///
/// A pinned header needs to hide the paragraphs passing under it, so it cannot
/// be clear.
struct PaperBand: View {
    var body: some View {
        Theme.ground
            .ignoresSafeArea(edges: .top)
    }
}


/// The page fading out as it passes under the clock.
///
/// This replaced a band of paper painted over the top of the page. The band
/// was the page's own ground drawn again, and on the phone it came out a shade
/// darker than the page beneath it. Two drawings of the same ground can
/// disagree; one cannot. So nothing is painted: the content itself is masked
/// to fade over fourteen points as it reaches the status bar, and what shows
/// through is the one ground the whole app sits on.
///
/// `amount` scales the fade from nothing (0) to the full height (1), for a
/// screen that wants the fade to arrive as something scrolls away.
struct FadesUnderTheTop: ViewModifier {
    var amount: Double = 1

    /// The real status bar height, read off the window rather than the
    /// geometry around this view.
    ///
    /// `geo.safeAreaInsets.top` is the obvious source and is wrong here. The
    /// pages that use this modifier put `.ignoresSafeArea(edges: .top)` above
    /// it, so that they can run footage to the very top of the screen, and a
    /// reader inside something ignoring the top inset is told the inset is
    /// zero. The clear band then collapsed from about 59 points to 3, and the
    /// page's own text showed through behind the clock and the island.
    private var statusBar: CGFloat {
        (UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
            ?? UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }.first)?
            .windows.first { $0.isKeyWindow }?
            .safeAreaInsets.top ?? 59
    }

    func body(content: Content) -> some View {
        content.mask {
            GeometryReader { _ in
                VStack(spacing: 0) {
                    Color.clear.frame(height: max(0, (statusBar + 3) * amount))
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: 14 * amount)
                    Color.black
                }
                .ignoresSafeArea()
            }
        }
    }
}

extension View {
    func fadesUnderTheTop(_ amount: Double = 1) -> some View {
        modifier(FadesUnderTheTop(amount: amount))
    }
}
