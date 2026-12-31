import SwiftUI

struct AppTheme {
    let isDark: Bool

    // Unified borderless warm-paper canvas (#F5F4EF light / #1D1C1A dark)
    var canvas: Color { isDark ? Color(hex: 0x1D1C1A) : Color(hex: 0xF5F4EF) }
    var elevated: Color { isDark ? Color(hex: 0x242320) : Color(hex: 0xFAF9F5) }

    // Flat tonal surfaces (zero harsh borders or heavy shadows)
    var surfaceSoft: Color {
        isDark ? Color(hex: 0xF5F4EF, alpha: 0.038) : Color(hex: 0x302D26, alpha: 0.032)
    }
    var surfaceComposer: Color {
        isDark ? Color(hex: 0xF5F4EF, alpha: 0.052) : Color(hex: 0x302D26, alpha: 0.045)
    }
    var hover: Color {
        isDark ? Color(hex: 0xF5F4EF, alpha: 0.06) : Color(hex: 0x302D26, alpha: 0.05)
    }
    var pill: Color {
        isDark ? Color(hex: 0xF5F4EF, alpha: 0.06) : Color(hex: 0x302D26, alpha: 0.048)
    }
    var pillHover: Color {
        isDark ? Color(hex: 0xF5F4EF, alpha: 0.10) : Color(hex: 0x302D26, alpha: 0.085)
    }
    var hairline: Color {
        isDark ? Color(hex: 0xF5F4EF, alpha: 0.09) : Color(hex: 0x302D26, alpha: 0.09)
    }

    // Warm charcoal typography
    var textPrimary: Color { isDark ? Color(hex: 0xEFECE6) : Color(hex: 0x262522) }
    var textSecondary: Color { isDark ? Color(hex: 0xA6A29A) : Color(hex: 0x62605A) }
    var textMuted: Color { isDark ? Color(hex: 0x706D66) : Color(hex: 0x98958C) }

    // Warm terracotta accent & organic status tones
    var accent: Color { isDark ? Color(hex: 0xD67A56) : Color(hex: 0xB85D3B) }
    var accentSoft: Color {
        isDark ? Color(hex: 0xD67A56, alpha: 0.17) : Color(hex: 0xB85D3B, alpha: 0.11)
    }
    var selected: Color {
        isDark ? Color(hex: 0xD67A56, alpha: 0.20) : Color(hex: 0xB85D3B, alpha: 0.12)
    }
    var green: Color { isDark ? Color(hex: 0x72A880) : Color(hex: 0x4E7C5B) }
    var greenSoft: Color {
        isDark ? Color(hex: 0x72A880, alpha: 0.16) : Color(hex: 0x4E7C5B, alpha: 0.12)
    }
    var red: Color { isDark ? Color(hex: 0xD66B63) : Color(hex: 0xB84A42) }
    var redSoft: Color {
        isDark ? Color(hex: 0xD66B63, alpha: 0.16) : Color(hex: 0xB84A42, alpha: 0.12)
    }

    // Warm muted palette for storage bar
    var storagePalette: [Color] {
        [
            Color(hex: 0xC46543),
            Color(hex: 0xD49A4A),
            Color(hex: 0x5F8D6B),
            Color(hex: 0x6B7FA6),
            Color(hex: 0x9A749E),
            Color(hex: 0x7FA6A0)
        ]
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}
