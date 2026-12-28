import Foundation

/// Prime SmartStrength settings. Each moves where in the rep the load peaks, so
/// the same weight is a different load at each one.
/// Source: primefitnessusa.com/pages/smart-strength-technology
enum CurveSetting {
    static let all = 1...5

    static func region(_ setting: Int) -> String {
        switch setting {
        case 1: return "Middle"
        case 2: return "End"
        case 3: return "Beginning"
        case 4: return "Middle + End"
        case 5: return "Middle + Beginning"
        default: return ""
        }
    }

    /// Where the plates or the lever go for this setting.
    static func placement(_ setting: Int, loading: Machine.Loading) -> String {
        switch loading {
        case .selectorized:
            return "Lever on \(setting)"
        case .plateLoaded:
            switch setting {
            case 4: return "Split plates across pegs 1 and 2"
            case 5: return "Split plates across pegs 1 and 3"
            default: return "Plates on peg \(setting)"
            }
        }
    }
}
