import UIKit
import SwiftUI

// MARK: - CalendarCollectionView


class VGRCalendarCollectionView: UICollectionView {

    private var isProgrammaticScroll = false

    override var scrollsToTop: Bool {
        get { return false }
        set {}
    }

    /// Scrolls to a cell without being prevented by the VoiceOver lock.
    func scrollProgrammatically(to indexPath: IndexPath, animated: Bool) {
        isProgrammaticScroll = true
        defer { isProgrammaticScroll = false }
        scrollToItem(at: indexPath, at: .centeredVertically, animated: animated)
    }

    /// Prevent VoiceOver-triggered scrolling
    override func setContentOffset(_ contentOffset: CGPoint, animated: Bool) {
        if UIAccessibility.isVoiceOverRunning && !isProgrammaticScroll {
            let delta = abs(contentOffset.y - self.contentOffset.y)
            /// Block large jumps (VoiceOver trying to scroll to off-screen element)
            /// Allow small scrolls (user swiping between elements)
            if delta > bounds.height {
                return
            }
        }

        super.setContentOffset(contentOffset, animated: animated)
    }
}
