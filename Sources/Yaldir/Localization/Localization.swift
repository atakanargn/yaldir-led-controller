import Foundation
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case tr = "TR"
    case en = "EN"

    var id: String { rawValue }
}

@MainActor
final class LanguageManager: ObservableObject {
    static let shared = LanguageManager()

    @Published var language: AppLanguage {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: storageKey)
        }
    }

    private let storageKey = "Yaldir.AppLanguage"

    private init() {
        if let saved = UserDefaults.standard.string(forKey: storageKey),
           let lang = AppLanguage(rawValue: saved) {
            language = lang
        } else {
            let preferred = Locale.preferredLanguages.first?.lowercased() ?? "tr"
            language = preferred.hasPrefix("tr") ? .tr : .en
        }
    }

    func toggle() {
        language = (language == .tr) ? .en : .tr
    }

    func text(_ tr: String, _ en: String) -> String {
        language == .tr ? tr : en
    }
}

/// Shorthand localization helper for concise bilingual strings.
@MainActor
func L(_ tr: String, _ en: String) -> String {
    LanguageManager.shared.text(tr, en)
}

/// Translates Turkish preset/engine/music labels to English when EN mode is active.
@MainActor
func LLabel(_ tr: String) -> String {
    guard LanguageManager.shared.language == .en else { return tr }
    return presetTranslations[tr] ?? tr
}

private let presetTranslations: [String: String] = [
    // Categories
    "Atmosfer": "Ambient",
    "Dinamik": "Dynamic",
    "Efekt": "Effects",
    "Parti": "Party",

    // Animation preset names & subtitles
    "Kuzey Işıkları": "Northern Lights",
    "Turkuaz ve zümrüt akış": "Cyan and emerald aurora flow",
    "Gün Batımı": "Sunset Drift",
    "Sıcak mercan ve altın geçiş": "Warm coral and golden blend",
    "Derin Okyanus": "Deep Ocean",
    "Sakin lacivert ve camgöbeği": "Calm deep blue and turquoise",
    "Sakura Rüzgarı": "Sakura Breeze",
    "Yumuşak kiraz çiçeği ve beyaz": "Soft cherry blossom and white",
    "Şömine Ateşi": "Fireplace Ember",
    "Köz ve alev titreşimi": "Warm glowing embers and flame",
    "Orman Esintisi": "Forest Breeze",
    "Yeşil ve nane tonları": "Lush green and mint flow",
    "Neon pembe ve elektrik mavi": "Neon magenta and electric cyan",
    "Retro gün batımı ve elektrik mor": "Retro sunset and electric violet",
    "Gökkuşağı Dalga": "Rainbow Wave",
    "Tam spektrum akıcı gökkuşağı": "Full-spectrum smooth rainbow",
    "Biyolüminesans": "Bioluminescence",
    "Karanlık denizde parlayan planktonlar": "Glowing plankton in deep sea",
    "Lav Akışı": "Magma Flow",
    "Volkanik kırmızı ve altın damarlar": "Volcanic crimson and gold veins",
    "Altın Meteor": "Golden Meteor",
    "Kuyruklu yıldız akışı": "Luminous comet tail stream",
    "Buz Kuyruklu": "Ice Comet",
    "Parlak buz mavisi meteor": "Crisp ice-blue shooting comet",
    "Çift Lazer": "Dual Laser",
    "Kırmızı ve turkuaz ikiz kuyruklu": "Twin crimson and cyan comets",
    "Matrix Kodu": "Matrix Code",
    "Dijital yeşil akış ve beyaz parıltı": "Digital green code and white sparks",
    "Şimşek Fırtınası": "Thunder Storm",
    "Koyu fırtına bulutunda ani çakmalar": "Storm cloud with sudden strikes",
    "Yıldızlı Gece": "Starry Night",
    "Gece mavisi üzerinde altın yıldızlar": "Golden stars over midnight blue",
    "Renk Takibi": "Color Chase",
    "Klasik çok renkli yürüyüş": "Classic multi-color marquee chase",
    "Synth Nabız": "Synth Pulse",
    "Mor ve turkuaz enerji dalgası": "Violet and cyan energy pulse",
    "Neon Şeker": "Neon Candy",
    "Hızlı neon şeker blokları": "Fast pastel neon color blocks",

    // Segment presets
    "Gökkuşağı": "Rainbow",
    "Sıcak Oda": "Cozy Warm",
    "Ateş & Buz": "Fire & Ice",

    // Hardware engine modes
    "Mod 1 (Sabit/Geçiş)": "Mode 1 (Static / Fade)",
    "Mod 2 (Meteor / Akış)": "Mode 2 (Meteor / Stream)",
    "Mod 3 (Şerit / Dalga)": "Mode 3 (Ribbon / Wave)",
    "Mod 4 (Yığılma / Alev)": "Mode 4 (Stack / Flame)",
    "Mod 5 (Su Akışı)": "Mode 5 (Flowing Water)",
    "Mod 6 (Yumuşak Geçiş)": "Mode 6 (Smooth Blend)",
    "Mod 7 (Takip / Marquee)": "Mode 7 (Chase / Marquee)",
    "Mod 8 (Döngü)": "Mode 8 (Cycle)",
    "Mod 9 (Nefes)": "Mode 9 (Breathe)",
    "Mod 10 (Sıçrama)": "Mode 10 (Jump)",
    "Mod 11 (Çakma)": "Mode 11 (Flash)",
    "Mod 12 (Yıldız)": "Mode 12 (Twinkle)",

    // Hardware music modes
    "Spektrum": "Spectrum",
    "Yansıma": "Rebound",
    "Enerji Patlaması": "Energy Burst",
    "Strobe Ritim": "Strobe Beat",
    "Ritim Zıplama": "Beat Jump",
    "Parlaklık Nabzı": "Brightness Pulse",
    "Davul Vuruşu": "Drum Hit",
    "Ateşböceği": "Firefly",
    "Kayan Ritim": "Scrolling Rhythm",
    "Renk Değişimi": "Color Shift",
    "Renkli Flaş": "Color Flash",
    "Yıldız Parıltısı": "Star Sparkle"
]
