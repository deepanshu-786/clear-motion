import os

enum Log {
    static let general = Logger(subsystem: "com.deepanshu.clearmotion", category: "General")
    static let video = Logger(subsystem: "com.deepanshu.clearmotion", category: "Video")
    static let storage = Logger(subsystem: "com.deepanshu.clearmotion", category: "Storage")
    static let login = Logger(subsystem: "com.deepanshu.clearmotion", category: "LaunchAtLogin")
    static let update = Logger(subsystem: "com.deepanshu.clearmotion", category: "Update")
}
