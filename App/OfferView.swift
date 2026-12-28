import SwiftUI
import HeadlinerCore

/// The offer, once, after the first party (1.3.0): what the rest of the career is and what it
/// costs, with the free way on just as big. Before this the price was only seen at the door of
/// chapter 3, two full nights in. The door of chapter 3 still has its own (`ChapterView.unlockCard`).
struct OfferView: View {
    @EnvironmentObject var game: Game
    @EnvironmentObject var store: Store
    @EnvironmentObject var pack: CareerPack

    private struct Stop: Identifiable {
        var symbol: String
        var title: String
        var detail: String
        var id: String { title }
    }
    private static let ahead = [
        Stop(symbol: "opticaldisc.fill", title: "THE RECORD SHOP", detail: "Real vinyl, mixed by ear"),
        Stop(symbol: "dot.radiowaves.left.and.right", title: "RADIO AND CLUBS", detail: "On air, then resident"),
        Stop(symbol: "airplane", title: "ON THE ROAD", detail: "Berlin, Ibiza, Detroit"),
        Stop(symbol: "person.3.fill", title: "MERIDIAN", detail: "Sixty thousand people"),
    ]

    var body: some View {
        VStack(spacing: pt(10)) {
            Text(store.careerOpen ? "FULL CAREER UNLOCKED" : "FIRST PARTY DONE")
                .font(.system(size: pt(12), weight: .heavy))
                .tracking(pt(5))
                .foregroundStyle(GroovelineLogo.teal)
            Text(store.careerOpen ? "SEE YOU AT MERIDIAN" : "WHERE THIS IS GOING")
                .font(.custom("Orbitron-Black", size: pt(30)))
                .tracking(pt(2))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            HStack(spacing: pt(8)) {
                ForEach(Self.ahead) { stop in
                    VStack(spacing: pt(5)) {
                        Image(systemName: stop.symbol)
                            .font(.system(size: pt(20), weight: .bold))
                            .foregroundStyle(GroovelineLogo.teal)
                            .frame(height: pt(26))
                        Text(stop.title)
                            .font(.system(size: pt(11), weight: .heavy))
                            .tracking(pt(1.2))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text(stop.detail)
                            .font(.system(size: pt(11), weight: .medium))
                            .foregroundStyle(.white.opacity(0.7))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .padding(.horizontal, pt(8))
                    .padding(.vertical, pt(10))
                    .frame(maxWidth: .infinity)
                    .background(RoundedRectangle(cornerRadius: pt(12)).fill(.black.opacity(0.6)))
                    .overlay(RoundedRectangle(cornerRadius: pt(12)).stroke(.white.opacity(0.14), lineWidth: 1))
                }
            }
            if store.careerOpen { bought } else { offer }
        }
        .frame(maxWidth: pt(680))
        .padding(.horizontal, pt(16))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // In the background, so the picture (wider than the screen) cannot make the screen wider.
        .background { backdrop }
        .task { await store.loadProduct() }
    }

    @ViewBuilder private var offer: some View {
        Text("Chapter 2 is free too.\nAfter it: 10 more chapters and 60+ original records. One purchase, no ads, no account.")
            .font(.system(size: pt(13), weight: .medium))
            .foregroundStyle(.white.opacity(0.85))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        HStack(spacing: pt(12)) {
            if let price = store.priceText {
                Button { Task { await store.buy() } } label: {
                    label("UNLOCK CAREER  ·  \(price)")
                        .foregroundStyle(.black)
                        .background(Capsule().fill(GroovelineLogo.teal))
                }
                .disabled(store.busy)
            }
            Button(action: goOn) {
                label("KEEP PLAYING FREE")
                    .foregroundStyle(.white)
                    .background(Capsule().fill(.white.opacity(0.12)))
                    .overlay(Capsule().stroke(.white.opacity(0.7), lineWidth: 1.5))
            }
            .disabled(store.busy)
        }
        .padding(.top, pt(2))
        HStack(spacing: pt(14)) {
            if !CareerPack.isBundled {
                Text("Chapters 3–12 are a ~\(CareerPack.estimatedDownloadMB) MB download after unlocking.")
                    .font(.system(size: pt(11), weight: .medium))
                    .foregroundStyle(.white.opacity(0.6))
            }
            Button { Task { await store.restore() } } label: {
                Text("RESTORE PURCHASE")
                    .font(.system(size: pt(11), weight: .heavy))
                    .tracking(pt(1.5))
                    .foregroundStyle(.white.opacity(0.8))
            }
            .disabled(store.busy)
        }
        if let message = store.message {
            Text(message)
                .font(.system(size: pt(11), weight: .medium))
                .foregroundStyle(Color(Palette.orange))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Bought (or restored) here: the download can run while chapter 2 is played.
    @ViewBuilder private var bought: some View {
        Text("Chapter 2 first: the garage. Every chapter after it is yours.")
            .font(.system(size: pt(13), weight: .medium))
            .foregroundStyle(.white.opacity(0.85))
        HStack(spacing: pt(12)) {
            if !pack.isReady && store.hasVerifiedTransaction {
                if pack.state == .downloading {
                    Text("DOWNLOADING  ·  \(pack.downloadedMB) / \(pack.totalMB) MB")
                        .font(.system(size: pt(12), weight: .heavy).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(width: pt(270))
                } else {
                    Button { Task { @MainActor in pack.startDownload(store: store) } } label: {
                        label("\(downloadWord)  ·  \(pack.remainingMB) MB")
                            .foregroundStyle(.white)
                            .background(Capsule().fill(.white.opacity(0.12)))
                            .overlay(Capsule().stroke(.white.opacity(0.7), lineWidth: 1.5))
                    }
                }
            }
            Button(action: goOn) {
                label("CHAPTER 2  →")
                    .foregroundStyle(.black)
                    .background(Capsule().fill(GroovelineLogo.teal))
            }
        }
        .padding(.top, pt(2))
        if case .failed(let why) = pack.state {
            Text(why)
                .font(.system(size: pt(11), weight: .medium))
                .foregroundStyle(Color(Palette.orange))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var downloadWord: String {
        switch pack.state {
        case .failed: return "TRY AGAIN"
        case .paused: return "RESUME"
        default: return "DOWNLOAD NOW"
        }
    }

    /// Both answers are the same size on purpose.
    private func label(_ text: String) -> some View {
        Text(text)
            .font(.system(size: pt(14), weight: .heavy))
            .tracking(pt(2))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, pt(14))
            .frame(width: pt(270), height: pt(46))
    }

    private func goOn() { game.screen = .chapter(2) }

    private var backdrop: some View {
        ZStack {
            Color(Palette.night)
            if let art = Art.image("room-meridian") {
                Image(uiImage: art).resizable().scaledToFill().opacity(0.45)
            }
            LinearGradient(colors: [.black.opacity(0.25), .black.opacity(0.85)], startPoint: .top, endPoint: .bottom)
        }
        .ignoresSafeArea()
    }
}
