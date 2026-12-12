//
//  AppLog.swift
//  Trallet
//
//  Structured, sanitized logging. Never log amounts, wallet names, notes,
//  receipts, precise locations, credentials or managed object descriptions.
//

import Foundation
import os

enum AppLog {
    private static let subsystem = "com.nkwxn.Trallet"

    static let persistence = Logger(subsystem: subsystem, category: "persistence")
    static let ledger = Logger(subsystem: subsystem, category: "ledger")
    static let media = Logger(subsystem: subsystem, category: "media")
    static let ui = Logger(subsystem: subsystem, category: "ui")
    static let location = Logger(subsystem: subsystem, category: "location")
    static let fx = Logger(subsystem: subsystem, category: "fx")
}
