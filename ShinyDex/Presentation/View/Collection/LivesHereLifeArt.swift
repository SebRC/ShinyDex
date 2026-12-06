import UIKit

enum LivesHereEmote {
    case heart
    case note

    var image: UIImage {
        switch self {
        case .heart: return LivesHereLifeArt.heart
        case .note: return LivesHereLifeArt.note
        }
    }
}

enum LivesHereLifeArt {
    static let heart = PixelSprites.make([
        ".kk.kk.",
        "krrkrrk",
        "krwrrrk",
        "krrrrrk",
        ".krrrk.",
        "..krk..",
        "...k...",
    ], palette: ["k": 0x5A1020, "r": 0xF0507A, "w": 0xFFC8D8])

    static let note = PixelSprites.make([
        "...kkkk",
        "...kbbk",
        "...k..k",
        "...k..k",
        ".kkk.kk",
        "kbbkkbk",
        ".kk..k.",
    ], palette: ["k": 0x1A2240, "b": 0x6AA8F0])

    static let splashFrames: [UIImage] = [
        PixelSprites.make([
            "..w..",
            ".w.w.",
            "..w..",
        ], palette: ["w": 0xDCEBFF]),
        PixelSprites.make([
            ".w...w.",
            "w.....w",
            ".w...w.",
        ], palette: ["w": 0xC4DAF4]),
        PixelSprites.make([
            "w.......w",
            ".........",
            "w.......w",
        ], palette: ["w": 0xA8C4E8]),
    ]
}
