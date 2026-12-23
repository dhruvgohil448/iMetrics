import SwiftUI

enum Theme {
    static let spacing: CGFloat = 8
    static let margin: CGFloat = 16
    static let radius: CGFloat = 28
    static let target: CGFloat = 44

    static func adaptive(_ light: Int, _ dark: Int, contrast: UIColor) -> Color {
        Color(uiColor: UIColor { traits in
            if traits.accessibilityContrast == .high { return contrast.resolvedColor(with: traits) }
            let rgb = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(rgb >> 16) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        })
    }

    static let background = adaptive(0xF5F4F9, 0x0B1018, contrast: .systemBackground)
    static let surface = adaptive(0xFFFFFF, 0x161E29, contrast: .secondarySystemBackground)
    static let ink = adaptive(0x17212B, 0xF0F4F8, contrast: .label)
    static let muted = adaptive(0x536374, 0xB8C5D3, contrast: .label)
    static let peach = adaptive(0xF3E6DE, 0x392D2B, contrast: .secondarySystemBackground)
    static let lilac = adaptive(0xBEC9FA, 0x303857, contrast: .secondarySystemBackground)
    static let yellow = adaptive(0xF4E28D, 0x494024, contrast: .secondarySystemBackground)
    static let mint = adaptive(0xCBE3DE, 0x1F403E, contrast: .secondarySystemBackground)
    static let coral = adaptive(0xF5C6B5, 0x502E2B, contrast: .secondarySystemBackground)
    static let solid = adaptive(0x19181B, 0xF5F4FA, contrast: .label)
    static let inverse = adaptive(0xFFFFFF, 0x141416, contrast: .systemBackground)
    static let accent = adaptive(0x176FE5, 0x176FE5, contrast: .systemBlue)
}
