import ActivityKit
import Foundation

@available(iOS 16.1, *)
public struct REINConversionActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var progress: Double
        public var phase: String
        public var elapsedSeconds: Int

        public init(progress: Double, phase: String, elapsedSeconds: Int) {
            self.progress = min(max(progress, 0), 100)
            self.phase = phase
            self.elapsedSeconds = max(0, elapsedSeconds)
        }
    }

    public var inputName: String

    public init(inputName: String) {
        self.inputName = inputName
    }
}
