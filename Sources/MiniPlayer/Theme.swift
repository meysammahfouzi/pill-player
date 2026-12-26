import SwiftUI

/// The looks the player can have. All theme colours live here.
enum Theme: String, CaseIterable, Identifiable {
    case gloss, softSheen, crystal, classic, light, amber

    static let key = "theme"
    /// The saved choice, or Gloss when nothing valid is saved.
    static var saved: Theme {
        UserDefaults.standard.string(forKey: key).flatMap(Theme.init(rawValue:)) ?? .gloss
    }

    var id: String { rawValue }

    var name: String {
        switch self {
        case .gloss: "Gloss"
        case .softSheen: "Soft Sheen"
        case .crystal: "Crystal"
        case .classic: "Classic"
        case .light: "Light"
        case .amber: "Amber"
        }
    }

    var isLight: Bool { self == .light }
    /// The glass themes have a shaded, raised play button. The others are flat.
    var isGlossy: Bool { self == .gloss || self == .softSheen || self == .crystal }

    var backgroundFill: AnyShapeStyle {
        switch self {
        case .gloss:
            AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x2a2c33), Color(hex: 0x15161a)],
                                         startPoint: .top, endPoint: .bottom))
        case .softSheen:
            AnyShapeStyle(LinearGradient(stops: [
                .init(color: Color(hex: 0x3a3d45), location: 0),
                .init(color: Color(hex: 0x24262c), location: 0.45),
                .init(color: Color(hex: 0x1b1c21), location: 1),
            ], startPoint: .top, endPoint: .bottom))
        case .crystal:
            AnyShapeStyle(EllipticalGradient(stops: [
                .init(color: Color(hex: 0x35506b), location: 0),
                .init(color: Color(hex: 0x1d222b), location: 0.55),
                .init(color: Color(hex: 0x16181d), location: 1),
            ], center: UnitPoint(x: 0.5, y: 1.15), startRadiusFraction: 0, endRadiusFraction: 1))
        case .classic, .amber:
            AnyShapeStyle(Color(hex: 0x1f2024))
        case .light:
            AnyShapeStyle(Color(hex: 0xf6f6f7))
        }
    }

    var accent: Color {
        switch self {
        case .light: Color(hex: 0x0a63d6)
        case .amber: Color(hex: 0xffb340)
        default: Color(hex: 0x7cc4ff)
        }
    }

    var playFill: AnyShapeStyle {
        guard isGlossy else { return AnyShapeStyle(accent) }
        return AnyShapeStyle(LinearGradient(stops: [
            .init(color: Color(hex: 0xc3e5ff), location: 0),
            .init(color: Color(hex: 0x7cc4ff), location: 0.52),
            .init(color: Color(hex: 0x57a9ee), location: 1),
        ], startPoint: .top, endPoint: .bottom))
    }

    var playSymbol: Color { isLight ? .white : Color(hex: 0x1f2024) }
    var text: Color { Color(hex: isLight ? 0x1d1d1f : 0xf2f2f4) }
    var error: Color { Color(hex: isLight ? 0xc62828 : 0xff8a80) }

    var dim: Color {
        if isGlossy { return .white.opacity(0.45) }
        return Color(hex: isLight ? 0xa6a9b0 : 0x6b6e77)
    }

    var chip: Color {
        if isGlossy { return .white.opacity(0.16) }
        return Color(hex: isLight ? 0xe3e4e8 : 0x383a41)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 0xFF) / 255,
                  green: Double(hex >> 8 & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}
