import SwiftUI
import UIKit

// One set of measures for every screen. Everything in the app was drawn for an iPhone lying down
// (852 x 393 points); an iPad is as wide in proportion but much taller, so the menus grow with its
// width, and the booth gives the extra height to the room.

enum Layout {
    /// 1 on an iPhone; on an iPad how much wider it is than the iPhone the screens were drawn for.
    static let scale: CGFloat = {
        guard UIDevice.current.userInterfaceIdiom == .pad else { return 1 }
        let screen = UIScreen.main.bounds
        return min(1.6, max(1, max(screen.width, screen.height) / 852))
    }()
    /// Keeps the corner buttons off the side of the screen: an iPad has no safe area there.
    static let edge: CGFloat = UIDevice.current.userInterfaceIdiom == .pad ? 14 : 0
}

/// A measure drawn for the iPhone, in this screen's points (text sizes, paddings, frames).
func pt(_ measure: CGFloat) -> CGFloat { measure * Layout.scale }

/// Where the gear ends and the room begins, shared by the booth scene and what is drawn over it.
struct BoothLayout {
    /// The gear's own unit: its panels are drawn 210 (iPhone) or 241.5 (iPad) units high.
    let unit: CGFloat
    /// Height of the panels, and of the line where the room starts, from the bottom of the screen.
    let gearHeight: CGFloat
    let gearTop: CGFloat

    /// `size` is the whole screen; the insets are its safe area (the booth keeps at least a small edge).
    init(size: CGSize, leading: CGFloat, trailing: CGFloat, bottom: CGFloat) {
        let edge = max(bottom, 8)
        let phoneTop = size.height * 0.58
        if size.width < size.height * 1.65 {
            // iPad: as wide as an iPhone in units (767), so two decks and a mixer sit side by side
            // the same way, and tall enough for the platters to fill their panels.
            let width = size.width - max(leading, 10) - max(trailing, 10)
            unit = max(0.1, min(width / 767, (phoneTop - 6 - edge) / 241.5))
            gearHeight = 241.5 * unit
            gearTop = gearHeight + 6 + edge
        } else {
            gearTop = phoneTop
            gearHeight = phoneTop - 6 - edge
            unit = gearHeight / 210
        }
    }
}
