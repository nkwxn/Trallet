import Foundation
import os

/// Lightweight signposts used by DEBUG UI performance tests to measure
/// app-side intervals independently of XCUITest automation overhead.
enum PerformanceSignposts {
    static let log = OSLog(subsystem: "com.nkwxn.Trallet", category: "Performance")

    #if DEBUG
    private static let launchSignpostID = OSSignpostID(log: log)
    private static var launchOpen = false

    static func beginLaunchToList() {
        guard !launchOpen else { return }
        launchOpen = true
        os_signpost(.begin, log: log, name: "LaunchToList", signpostID: launchSignpostID)
    }

    static func endLaunchToList() {
        guard launchOpen else { return }
        launchOpen = false
        os_signpost(.end, log: log, name: "LaunchToList", signpostID: launchSignpostID)
    }

    private static let saveSignpostID = OSSignpostID(log: log)
    private static var saveOpen = false

    static func beginSaveCommit() {
        guard !saveOpen else { return }
        saveOpen = true
        os_signpost(.begin, log: log, name: "SaveCommit", signpostID: saveSignpostID)
    }

    static func endSaveCommit() {
        guard saveOpen else { return }
        saveOpen = false
        os_signpost(.end, log: log, name: "SaveCommit", signpostID: saveSignpostID)
    }
    #else
    static func beginLaunchToList() {}
    static func endLaunchToList() {}
    static func beginSaveCommit() {}
    static func endSaveCommit() {}
    #endif
}
