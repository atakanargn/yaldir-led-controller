import UIKit

@MainActor
enum IOSHaptics {
    private static let lightGen = UIImpactFeedbackGenerator(style: .light)
    private static let mediumGen = UIImpactFeedbackGenerator(style: .medium)
    private static let heavyGen = UIImpactFeedbackGenerator(style: .heavy)
    private static let notifGen = UINotificationFeedbackGenerator()
    private static let selectGen = UISelectionFeedbackGenerator()

    static func selection() {
        selectGen.selectionChanged()
    }

    static func light() {
        lightGen.impactOccurred()
    }

    static func medium() {
        mediumGen.impactOccurred()
    }

    static func heavy() {
        heavyGen.impactOccurred()
    }

    static func success() {
        notifGen.notificationOccurred(.success)
    }

    static func error() {
        notifGen.notificationOccurred(.error)
    }
}
