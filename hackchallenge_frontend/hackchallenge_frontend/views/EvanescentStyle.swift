import CoreText
import SwiftUI

enum EvanescentStyle {
    static let background = color(0xF5F5F8, dark: 0x16141D)
    static let paper = color(0xFFFFFF, dark: 0x24212E)
    static let sheet = color(0xFCF8F4, dark: 0x1D1A25)
    static let ink = color(0x1D1B2C, dark: 0xF8F5FA)
    static let muted = color(0x5E5B70, dark: 0xC6C0D1)
    static let border = color(0xE0DFE9, dark: 0x494454)
    static let control = color(0xE8E7EE, dark: 0x363141)
    static let blush = color(0xF2EAE9, dark: 0x44333F)
    static let fieldBorder = color(0xE5D6D1, dark: 0x574A55)
    static let button = color(0x1D1B2C, dark: 0xEFE9F5)
    static let buttonText = color(0xFFFFFF, dark: 0x1D1B2C)
    static let ideaInk = color(0x933C54, dark: 0xF4A6BB)
    static let ideaBackground = color(0xF4E8EB, dark: 0x452B36)
    static let ideaButton = color(0x933C54, dark: 0x99435A)
    static let calendarSelection = color(0xC0A7D8)
    static let calendarSelectionText = color(0x1D1B2C)

    enum Face: String, CaseIterable {
        case regular = "Regular"
        case semibold = "SemiBold"
        case bold = "Bold"
        case extraBold = "ExtraBold"

        var name: String { "PlayfairDisplay-" + rawValue }
    }

    private static let registerFonts: Void = {
        for face in Face.allCases {
            guard let url = Bundle.main.url(forResource: face.name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }()

    static func font(_ size: CGFloat, _ face: Face = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        _ = registerFonts
        return .custom(face.name, size: size, relativeTo: style)
    }

    private static func color(_ light: UInt32, dark: UInt32? = nil) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? (dark ?? light) : light
            return UIColor(
                red: CGFloat((hex >> 16) & 255) / 255,
                green: CGFloat((hex >> 8) & 255) / 255,
                blue: CGFloat(hex & 255) / 255,
                alpha: 1
            )
        })
    }
}

struct EvanescentHeader: View {
    let title: String
    let actionLabel: String
    var disabled = false
    let action: () -> Void

    var body: some View {
        HStack {
            Text(title)
                .font(EvanescentStyle.font(30, .bold, relativeTo: .largeTitle))
                .foregroundStyle(EvanescentStyle.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 12)
            Button(action: action) {
                Image("DesignPlus")
                    .renderingMode(.template)
                    .foregroundStyle(EvanescentStyle.buttonText)
                    .frame(width: 44, height: 44)
                    .background(EvanescentStyle.button, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(disabled)
            .accessibilityLabel(actionLabel)
        }
    }
}
