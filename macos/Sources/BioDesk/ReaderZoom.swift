import AppKit

enum ReaderZoom {
    static let minimum = 0.75
    static let maximum = 2.5
    static func clamped(_ value: Double) -> Double {
        value.isFinite ? min(maximum, max(minimum, value)) : 1
    }
    static func configure(_ scroll: NSScrollView) {
        scroll.allowsMagnification = true
        scroll.minMagnification = minimum
        scroll.maxMagnification = maximum
    }
    static func shouldApply(programmatic: Double, current: Double, whileLiveMagnifying: Bool) -> Bool {
        !whileLiveMagnifying && abs(programmatic - current) > 0.005
    }
}
