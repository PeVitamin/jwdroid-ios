import Foundation

// MARK: - Row helpers

extension Dictionary where Key == String, Value == Any {
    func int(_ key: String, _ fallback: Int = 0) -> Int {
        if let value = self[key] as? Int64 { return Int(value) }
        if let value = self[key] as? Int { return value }
        if let value = self[key] as? Double { return Int(value) }
        if let value = self[key] as? String { return Int(value) ?? fallback }
        return fallback
    }

    func intOpt(_ key: String) -> Int? {
        if value(for: key) == nil { return nil }
        return int(key)
    }

    func string(_ key: String, _ fallback: String = "") -> String {
        if let value = self[key] as? String { return value }
        if let value = self[key] as? Int64 { return String(value) }
        return fallback
    }

    func stringOpt(_ key: String) -> String? {
        if let value = self[key] as? String, !value.isEmpty { return value }
        return nil
    }

    func date(_ key: String) -> Date? {
        ISO.date(stringOpt(key))
    }

    private func value(for key: String) -> Any? {
        guard let value = self[key] else { return nil }
        if value is NSNull { return nil }
        return value
    }
}

// MARK: - Models

struct Territory: Identifiable {
    let id: Int64
    let name: String
    let started: Date?
    let finished: Date?
    var doorColors: [Int] = []
}

struct TerritoryInfo {
    let name: String
    var notes: String
    var started: Date?
    var finished: Date?
    var modified: Date?
}

struct Door: Identifiable {
    let id: Int64
    let territoryId: Int64
    let groupId: Int
    let orderNum: Int
    let col: Int
    let row: Int
    let name: String
    let color1: Int
    let color2: Int
    let visitsNum: Int
    let lastDate: Date?
    let lastPersonName: String
    let lastDesc: String
    let lastPersonReject: Int
    let manualColor: Int
    let lastModified: Date?
}

struct Person: Identifiable {
    let id: Int64
    let doorId: Int64
    let name: String
    let reject: Int
    let doorName: String
    let territoryId: Int64
    let territoryName: String
    let color1: Int
    let color2: Int
}

struct Visit: Identifiable {
    let id: Int64
    let territoryId: Int64
    let doorId: Int64
    let personId: Int64
    let date: Date?
    let desc: String
    let type: Int
    let brochures: Int
    let books: Int
    let magazines: Int
    let tracts: Int
    let publications: Int
    let videos: Int
}

struct Session: Identifiable {
    let id: Int64
    let date: Date?
    let desc: String
    let minutes: Int
    let books: Int
    let brochures: Int
    let magazines: Int
    let tracts: Int
    let returns: Int
    let publications: Int
    let videos: Int
}

enum VisitType: Int, CaseIterable, Identifiable {
    case na = 0
    case firstVisit = 1
    case returnVisit = 2
    case study = 3

    var id: Int { rawValue }

    var title: String { L.t("visit_type_\(rawValue)") }

    var symbol: String {
        switch self {
        case .na: return "minus.circle"
        case .firstVisit: return "hand.wave"
        case .returnVisit: return "arrow.uturn.left"
        case .study: return "book"
        }
    }
}

/// Report keeps the old publications/books split: before 2016 the counts came from
/// books/brochures/magazines/tracts, from 2016 on from publications/videos.
enum ReportYear {
    static let newFormat = 2016

    static func usesNewCounters(year: Int) -> Bool {
        year >= newFormat
    }
}

enum Counters {
    static func format(_ value: Int) -> String {
        String(value)
    }
}

// MARK: - Natural sort

/// Sorts door names the way people number them (2 before 10).
enum NaturalSort {
    static func less(_ lhs: String, _ rhs: String) -> Bool {
        lhs.compare(rhs, options: [.numeric, .caseInsensitive], locale: Locale.current) == .orderedAscending
    }
}
