//
//  Theme.swift
//  STUDIO CHERIE — Editorial Japanese fashion aesthetic
//

import SwiftUI

enum Theme {
    // Warm paper background
    static let paper = Color(red: 0.957, green: 0.929, blue: 0.875) // #F4ECDF
    static let paperDeep = Color(red: 0.929, green: 0.894, blue: 0.831)
    static let card = Color(red: 0.984, green: 0.969, blue: 0.937)

    // Ink for text
    static let ink = Color(red: 0.122, green: 0.102, blue: 0.090) // #1F1A17
    static let inkSoft = Color(red: 0.349, green: 0.310, blue: 0.275)
    static let inkMute = Color(red: 0.502, green: 0.471, blue: 0.435)

    // Accents
    static let gold = Color(red: 0.651, green: 0.545, blue: 0.357) // #A68B5B
    static let rose = Color(red: 0.780, green: 0.569, blue: 0.541) // #C7918A
    static let sage = Color(red: 0.580, green: 0.620, blue: 0.522)

    // Hairline
    static let hairline = Color(red: 0.804, green: 0.761, blue: 0.690)
}

extension Font {
    static func mincho(_ size: CGFloat, weight: Weight = .regular) -> Font {
        let name: String
        switch weight {
        case .bold, .heavy, .black: name = "HiraMinProN-W6"
        default: name = "HiraMinProN-W3"
        }
        return .custom(name, size: size)
    }
    static func gothic(_ size: CGFloat, weight: Weight = .regular) -> Font {
        let name: String
        switch weight {
        case .bold, .heavy, .black: name = "HiraginoSans-W6"
        case .medium, .semibold: name = "HiraginoSans-W5"
        default: name = "HiraginoSans-W3"
        }
        return .custom(name, size: size)
    }
    static func serifEditorial(_ size: CGFloat, weight: Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }
}

struct PaperBackground: View {
    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            // Subtle vignette
            RadialGradient(
                colors: [.clear, Color.black.opacity(0.05)],
                center: .center,
                startRadius: 200,
                endRadius: 600
            )
            .ignoresSafeArea()
            .blendMode(.multiply)
        }
    }
}

struct EditorialHeader: View {
    let kicker: String
    let title: String
    let subtitle: String?

    init(kicker: String, title: String, subtitle: String? = nil) {
        self.kicker = kicker
        self.title = title
        self.subtitle = subtitle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Rectangle().fill(Theme.gold).frame(width: 18, height: 1)
                Text(kicker)
                    .font(.serifEditorial(11, weight: .medium))
                    .tracking(4)
                    .foregroundStyle(Theme.gold)
            }
            Text(title)
                .font(.mincho(30, weight: .bold))
                .foregroundStyle(Theme.ink)
            if let subtitle {
                Text(subtitle)
                    .font(.gothic(12))
                    .foregroundStyle(Theme.inkMute)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct PaperCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .background(Theme.card)
            .clipShape(.rect(cornerRadius: 4))
            .overlay {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(Theme.hairline.opacity(0.6), lineWidth: 0.5)
            }
            .shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 4)
    }
}

struct InkButtonStyle: ButtonStyle {
    var filled: Bool = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.gothic(14, weight: .semibold))
            .tracking(2)
            .foregroundStyle(filled ? Theme.paper : Theme.ink)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity)
            .background(filled ? Theme.ink : Color.clear)
            .overlay {
                if !filled {
                    Rectangle().strokeBorder(Theme.ink, lineWidth: 1)
                }
            }
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct GoldChipStyle: ButtonStyle {
    var selected: Bool = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.gothic(12, weight: .medium))
            .foregroundStyle(selected ? Theme.paper : Theme.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(selected ? Theme.ink : Theme.card)
            .clipShape(Capsule())
            .overlay {
                Capsule().strokeBorder(selected ? Theme.ink : Theme.hairline, lineWidth: 0.5)
            }
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}
