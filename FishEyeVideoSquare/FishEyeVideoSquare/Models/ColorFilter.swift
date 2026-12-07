import Foundation

/// Catalogo completo dei 9 filtri colore reali dell'app originale (condivisi tra Photo, Video e Foto Importate).
enum ColorFilter: UInt32, CaseIterable, Identifiable, Sendable {
    case none = 0
    case mono = 1
    case negative = 2
    case solarize = 3
    case sepia = 4
    case posterize = 5
    case aqua = 6
    case blackboard = 7
    case whiteboard = 8

    var id: UInt32 { rawValue }

    /// Nome UI esatto fedele agli screenshot 10-11 (lowercase originale).
    var displayName: String {
        switch self {
        case .none: return "none"
        case .mono: return "mono"
        case .negative: return "negative"
        case .solarize: return "solarize"
        case .sepia: return "sepia"
        case .posterize: return "posterize"
        case .aqua: return "aqua"
        case .blackboard: return "blackboard"
        case .whiteboard: return "whiteboard"
        }
    }

    static func from(name: String) -> ColorFilter {
        allCases.first(where: { $0.displayName == name }) ?? .none
    }
}
