import SwiftUI
import UIKit

extension String {
    var localized: String {
        AppLocalizer.localizedString(for: self)
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.replacingOccurrences(of: "#", with: "")
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)

        let r, g, b, a: Double
        switch cleaned.count {
        case 8:
            r = Double((value & 0xFF000000) >> 24) / 255
            g = Double((value & 0x00FF0000) >> 16) / 255
            b = Double((value & 0x0000FF00) >> 8) / 255
            a = Double(value & 0x000000FF) / 255
        default:
            r = Double((value & 0xFF0000) >> 16) / 255
            g = Double((value & 0x00FF00) >> 8) / 255
            b = Double(value & 0x0000FF) / 255
            a = 1
        }

        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}

extension Date {
    func isSameCalendarDay(as other: Date, calendar: Calendar = .current) -> Bool {
        calendar.isDate(self, inSameDayAs: other)
    }
}

extension Collection {
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

extension UIImage {
    static func placeholderArtworkImage(size: CGSize = CGSize(width: 1200, height: 1200), accent: UIColor) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            let rect = CGRect(origin: .zero, size: size)
            UIColor.white.setFill()
            context.fill(rect)

            let insetRect = rect.insetBy(dx: 100, dy: 100)
            let path = UIBezierPath(roundedRect: insetRect, cornerRadius: 64)
            UIColor(red: 0.93, green: 0.96, blue: 0.99, alpha: 1).setFill()
            path.fill()

            let symbolConfiguration = UIImage.SymbolConfiguration(pointSize: 360, weight: .regular)
            let image = UIImage(systemName: "sparkles", withConfiguration: symbolConfiguration)?
                .withTintColor(accent, renderingMode: .alwaysOriginal)
            image?.draw(in: CGRect(x: 360, y: 340, width: 480, height: 480))
        }
    }
}
