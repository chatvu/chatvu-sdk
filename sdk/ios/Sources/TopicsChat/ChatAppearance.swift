import UIKit

struct ChatPalette {
    let canvas: UIColor
    let fill: UIColor
    let accent: UIColor
    let line: UIColor
    let ink = UIColor(red: 0.11, green: 0.13, blue: 0.17, alpha: 1)
    let secondary = UIColor(red: 0.31, green: 0.34, blue: 0.39, alpha: 1)

    static func named(_ name: String) -> Self {
        switch name {
        case "cobalt":
            return Self(
                canvas: rgb(0xF5F7FD), fill: rgb(0xE6ECFF),
                accent: rgb(0x304FA3), line: rgb(0xD6E0F6)
            )
        case "rose":
            return Self(
                canvas: rgb(0xFDF7F9), fill: rgb(0xFCE6ED),
                accent: rgb(0x873454), line: rgb(0xEED8E3)
            )
        default:
            return Self(
                canvas: rgb(0xF5F8F3), fill: rgb(0xE5F0E4),
                accent: rgb(0x235C41), line: rgb(0xDCE8DC)
            )
        }
    }

    private static func rgb(_ hex: UInt32) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 255) / 255,
            green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255,
            alpha: 1
        )
    }
}

struct ChatAction {
    let id: String
    let label: String
    let symbol: String

    static let all: [Self] = [
        .init(id: "photos", label: "Photo library", symbol: "photo"),
        .init(id: "documents", label: "Document", symbol: "doc"),
        .init(id: "realtime", label: "Live voice", symbol: "waveform.circle"),
        .init(id: "screen", label: "Screen snapshot", symbol: "rectangle.dashed"),
        .init(id: "video", label: "Video frames", symbol: "video"),
        .init(id: "reasoning", label: "Reasoning", symbol: "sparkle.magnifyingglass"),
    ]
}
