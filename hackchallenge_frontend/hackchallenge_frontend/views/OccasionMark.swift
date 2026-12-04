import SwiftUI

struct OccasionMark: View {
    let kind: String?

    private var symbol: (icon: String, tint: Color) {
        switch kind {
        case "birthday": ("birthday.cake.fill", .pink)
        case "festival": ("sparkles", .orange)
        case "event": ("party.popper.fill", .teal)
        default: ("calendar", .accentColor)
        }
    }

    var body: some View {
        Image(systemName: symbol.icon)
            .font(.body.weight(.semibold))
            .foregroundStyle(symbol.tint)
            .frame(width: 36, height: 36)
            .background(symbol.tint.opacity(0.13), in: RoundedRectangle(cornerRadius: 12))
            .accessibilityHidden(true)
    }
}
