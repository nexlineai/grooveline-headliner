import SwiftUI

struct TitleView: View {
    @EnvironmentObject var game: Game
    @State private var toast: String?

    private func small(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: pt(11), weight: .heavy))
                .tracking(pt(2))
                .foregroundStyle(.white.opacity(0.85))
                .padding(.horizontal, pt(16))
                .padding(.vertical, pt(8))
                .background(Capsule().stroke(.white.opacity(0.4), lineWidth: 1))
        }
    }

    var body: some View {
        VStack(spacing: pt(4)) {
            Spacer()
            GroovelineLogo(height: pt(30))
                .padding(.bottom, pt(6))
                // Hidden: hold for three seconds to open (or lock again) every chapter, for testing.
                .onLongPressGesture(minimumDuration: 3) {
                    guard game.store.devUnlockAllowed else { return }
                    game.toggleUnlock()
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    toast = game.unlockAll ? "EVERY CHAPTER OPEN" : "CHAPTERS IN ORDER"
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { toast = nil }
                }
            Text("HEADLINER")
                .font(.custom("Orbitron-Black", size: pt(58)))
                .tracking(pt(4))
                .foregroundStyle(.white)
                .shadow(color: Color(Palette.magenta).opacity(0.9), radius: pt(16))
            Text("From the bedroom to the main stage")
                .font(.system(size: pt(15), weight: .medium))
                .foregroundStyle(.white.opacity(0.75))
            Button {
                game.play()
            } label: {
                Text("PLAY")
                    .font(.system(size: pt(17), weight: .heavy))
                    .tracking(pt(6))
                    .foregroundStyle(.black)
                    .padding(.horizontal, pt(54))
                    .padding(.vertical, pt(13))
                    .background(Capsule().fill(Color(Palette.teal)))
            }
            .padding(.top, pt(16))
            HStack(spacing: pt(12)) {
                small("FREE PLAY") { game.run([.booth]) }
            }
            .padding(.top, pt(10))
            .padding(.bottom, pt(game.unlockAll ? 4 : 24))
            // Only with Zé's hidden unlock on: which build this is (players never see it).
            if game.unlockAll {
                Text("Build \(game.build)")
                    .font(.system(size: pt(11), weight: .medium))
                    .foregroundStyle(.white.opacity(0.45))
                    .padding(.bottom, pt(12))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .top) {
            if let toast {
                Text(toast)
                    .font(.system(size: pt(12), weight: .heavy))
                    .tracking(pt(3))
                    .foregroundStyle(.black)
                    .padding(.horizontal, pt(16))
                    .padding(.vertical, pt(8))
                    .background(Capsule().fill(Color(Palette.teal)))
                    .padding(.top, pt(14))
            }
        }
        .background {
            ZStack {
                if let art = Art.image("title-floor") {
                    Image(uiImage: art).resizable().scaledToFill()
                }
                LinearGradient(colors: [.black.opacity(0.05), .black.opacity(0.88)], startPoint: .top, endPoint: .bottom)
            }
            .ignoresSafeArea()
        }
    }
}
