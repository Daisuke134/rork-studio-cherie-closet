//
//  Theme.swift
//  STUDIO CHERIE — matches the official BASE shop
//  https://studiocherie.official.ec
//  Colors taken from the live shop on 2026-11-30:
//    body background #6A5B4B, gradient 90deg #8A7966 → #4B3E31
//    text/title #F5EFE6, light text #ffffff
//    primary #928452, accent #E88F0B
//

import SwiftUI

enum Theme {
    // BASE shop body / gradient
    static let paper = Color(red: 0x6A/255, green: 0x5B/255, blue: 0x4B/255) // #6A5B4B
    static let paperDeep = Color(red: 0x4B/255, green: 0x3E/255, blue: 0x31/255) // #4B3E31
    static let paperLight = Color(red: 0x8A/255, green: 0x79/255, blue: 0x66/255) // #8A7966
    static let card = Color(red: 0x5C/255, green: 0x4E/255, blue: 0x3F/255)

    // Cream / white text (shop --text-color / --light-text-color)
    static let ink = Color(red: 0xF5/255, green: 0xEF/255, blue: 0xE6/255) // #F5EFE6
    static let inkSoft = Color(red: 0xE8/255, green: 0xE0/255, blue: 0xD4/255)
    static let inkMute = Color(red: 0xC9/255, green: 0xBE/255, blue: 0xAD/255)

    // Shop primary and accent
    static let gold = Color(red: 0x92/255, green: 0x84/255, blue: 0x52/255) // #928452
    static let rose = Color(red: 0xE8/255, green: 0x8F/255, blue: 0x0B/255) // #E88F0B
    static let sage = Color(red: 0.580, green: 0.620, blue: 0.522)

    static let hairline = Color(red: 0xC4/255, green: 0xB3/255, blue: 0x96/255).opacity(0.55)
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
            LinearGradient(
                colors: [Theme.paperLight, Theme.paper, Theme.paperDeep],
                startPoint: .leading,
                endPoint: .trailing
            )
            .ignoresSafeArea()
            // Soft vertical depth so typography stays readable on a phone
            LinearGradient(
                colors: [Color.black.opacity(0.08), Color.clear, Color.black.opacity(0.18)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        }
        .preferredColorScheme(.dark)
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
            Text(tr(title))
                .font(.mincho(30, weight: .bold))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let subtitle {
                Text(tr(subtitle))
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
            .shadow(color: .black.opacity(0.18), radius: 8, x: 0, y: 4)
    }
}

struct InkButtonStyle: ButtonStyle {
    var filled: Bool = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.gothic(14, weight: .semibold))
            .tracking(2)
            .foregroundStyle(filled ? Theme.paperDeep : Theme.ink)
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
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(selected ? Theme.paperDeep : Theme.ink)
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
