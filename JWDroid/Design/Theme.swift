import SwiftUI
import UIKit

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: 1.0
        )
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(UIColor(hex: hex))
    }

    /// Color that follows the light/dark appearance, like values / values-night on Android.
    static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        })
    }
}

enum Palette {
    static let background = Color.adaptive(light: 0xF5F6F8, dark: 0x111318)
    static let surface = Color.adaptive(light: 0xFFFFFF, dark: 0x1A1D24)
    static let surfaceAlt = Color.adaptive(light: 0xEEF0F3, dark: 0x242833)
    static let textPrimary = Color.adaptive(light: 0x16181D, dark: 0xE9EBEF)
    static let textSecondary = Color.adaptive(light: 0x6E7683, dark: 0x9AA3B2)
    static let divider = Color.adaptive(light: 0xE2E5EA, dark: 0x2C313B)
    static let accent = Color.adaptive(light: 0x4B63E4, dark: 0x7B8CF0)
    static let buttonBg = Color.adaptive(light: 0xECEFF4, dark: 0x252A34)

    /// Door palette; index -> (base, light). Mirrors res/values/colors.xml.
    static let doorColors: [(base: UInt32, light: UInt32)] = [
        (0x999999, 0xCBCBCB), // 0 gray
        (0x557799, 0x73A1CF), // 1 blue
        (0x559955, 0x6FC76F), // 2 green
        (0x999555, 0xCFCA73), // 3 yellow
        (0x995555, 0xD07474), // 4 red
        (0xD8D8D8, 0xF8F8F8), // 5 lightgray
        (0x408FDE, 0x49A4FF), // 6 lightblue
        (0x4ED44E, 0x5EFF5E), // 7 lightgreen
        (0xD5CC40, 0xFFF54D), // 8 lightyellow
        (0xD64444, 0xFF5151)  // 9 lightred
    ]

    static func doorColor(_ index: Int) -> Color {
        let i = max(0, min(doorColors.count - 1, index))
        return Color(hex: doorColors[i].base)
    }

    static func doorLightColor(_ index: Int) -> Color {
        let i = max(0, min(doorColors.count - 1, index))
        return Color(hex: doorColors[i].light)
    }
}

/// Visual helpers shared by the screens.
enum Style {
    static let corner: CGFloat = 12

    static func card(_ view: some View) -> some View {
        view
            .padding(12)
            .background(Palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
    }
}

/// Door swatch used in grids, lists and pickers: two triangles like TriangleButton on Android.
struct DoorSwatch: View {
    let name: String
    let color1: Int
    let color2: Int
    let size: CGFloat

    var body: some View {
        ZStack {
            GeometryReader { geo in
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addLine(to: CGPoint(x: geo.size.width, y: 0))
                    path.addLine(to: CGPoint(x: 0, y: geo.size.height))
                    path.closeSubpath()
                }
                .fill(Palette.doorColor(color1))

                Path { path in
                    path.move(to: CGPoint(x: geo.size.width, y: 0))
                    path.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height))
                    path.addLine(to: CGPoint(x: 0, y: geo.size.height))
                    path.closeSubpath()
                }
                .fill(Palette.doorColor(color2))
            }

            Text(name)
                .font(.system(size: max(9, size * 0.4), weight: .semibold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.35), radius: 1, x: 0, y: 1)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(2)
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
    }
}
