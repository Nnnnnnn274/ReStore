#if os(iOS)
import UIKit
import SwiftUI

@MainActor
enum ReStoreBrand {
    static let actionFill = UIColor(red: 0.14, green: 0.29, blue: 0.78, alpha: 1)

    static let cobalt = UIColor { traits in
        if traits.userInterfaceStyle == .dark {
            return UIColor(red: 0.66, green: 0.74, blue: 1.0, alpha: 1)
        }
        return UIColor(red: 0.14, green: 0.29, blue: 0.78, alpha: 1)
    }

    static let cobaltWash = UIColor { traits in
        if traits.userInterfaceStyle == .dark {
            return UIColor(red: 0.15, green: 0.20, blue: 0.37, alpha: 1)
        }
        return UIColor(red: 0.90, green: 0.93, blue: 1.0, alpha: 1)
    }

    // Brand accent from the original monogram. Used against the dark hero surface.
    static let mint = Color(red: 0.44, green: 0.94, blue: 0.85)
    static let navy = Color(red: 0.06, green: 0.10, blue: 0.23)
    static let deepBlue = Color(red: 0.11, green: 0.23, blue: 0.55)

    static var mark: UIImage? {
        UIImage(named: "ReStore")?.withRenderingMode(.alwaysOriginal)
            ?? UIImage(systemName: "r.square.fill")
    }
}

#endif
