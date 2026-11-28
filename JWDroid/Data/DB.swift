import Foundation
import SQLite3

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// Thin SQLite wrapper. Uses plain SQL so the Android database schema is reused as is,
/// including the backup file format.
final class DB {
    static let shared = DB()

    private var handle: OpaquePointer?

    private init() {
        let fm = FileManager.default
        let dir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("jwdroid.sqlite")

        guard sqlite3_open(url.path, &handle) == SQLITE_OK else {
            NSLog("JWDroid: cannot open database at %@", url.path)
            return
        }
        createSchema()
    }

    private func createSchema() {
        let statements = [
            """
            CREATE TABLE IF NOT EXISTS territory (
                name TEXT NOT NULL, notes TEXT, created TEXT NOT NULL,
                started INTEGER, finished INTEGER, modified INTEGER
            )
            """,
            """
            CREATE TABLE IF NOT EXISTS door (
                territory_id INTEGER NOT NULL, group_id INTEGER NOT NULL,
                col INTEGER NOT NULL, row INTEGER NOT NULL, name TEXT NOT NULL,
                color1 INTEGER NOT NULL, color2 INTEGER NOT NULL,
                visits_num INTEGER NOT NULL, last_date INTEGER,
                last_person_name TEXT, last_desc TEXT, last_person_reject INTEGER,
                order_num INTEGER NOT NULL DEFAULT 0,
                manual_color INTEGER NOT NULL DEFAULT 0, last_modified_date INTEGER
            )
            """,
            "CREATE INDEX IF NOT EXISTS door_territory_id ON door (territory_id, group_id, order_num)",
            "CREATE TABLE IF NOT EXISTS person (door_id INTEGER NOT NULL, name TEXT NOT NULL, reject INTEGER NOT NULL DEFAULT 0)",
            "CREATE INDEX IF NOT EXISTS person_door_id ON person (door_id)",
            """
            CREATE TABLE IF NOT EXISTS visit (
                territory_id INTEGER NOT NULL, door_id INTEGER NOT NULL,
                person_id INTEGER NOT NULL, date INTEGER NOT NULL, desc TEXT NOT NULL,
                type INTEGER NOT NULL DEFAULT 0, calc_auto INTEGER NOT NULL DEFAULT 1,
                brochures INTEGER NOT NULL DEFAULT 0, books INTEGER NOT NULL DEFAULT 0,
                magazines INTEGER NOT NULL DEFAULT 0, tracts INTEGER, publications INTEGER,
                videos INTEGER
            )
            """,
            "CREATE INDEX IF NOT EXISTS visit_door_id ON visit (door_id, person_id, date DESC)",
            "CREATE INDEX IF NOT EXISTS visit_territory_id ON visit (territory_id)",
            "CREATE INDEX IF NOT EXISTS visit_date ON visit (date)",
            """
            CREATE TABLE IF NOT EXISTS session (
                date INTEGER NOT NULL, desc TEXT, minutes INTEGER NOT NULL,
                books INTEGER NOT NULL, brochures INTEGER NOT NULL,
                returns TEXT NOT NULL, magazines INTEGER NOT NULL,
                tracts INTEGER NOT NULL DEFAULT 0,
                publications INTEGER NOT NULL DEFAULT 0,
                videos INTEGER NOT NULL DEFAULT 0
            )
            """,
            "CREATE INDEX IF NOT EXISTS session_date ON session (date)"
        ]
        for sql in statements {
            if !exec(sql) { NSLog("JWDroid: schema statement failed") }
        }
    }

    // MARK: - Low level

    @discardableResult
    func exec(_ sql: String) -> Bool {
        guard let handle = handle else { return false }
        var errorMessage: UnsafeMutablePointer<Int8>?
        let rc = sqlite3_exec(handle, sql, nil, nil, &errorMessage)
        if rc != SQLITE_OK {
            let message = errorMessage.map { String(cString: $0) } ?? "unknown"
            NSLog("JWDroid SQL error: %@ (%@)", message, sql)
            sqlite3_free(errorMessage)
            return false
        }
        return true
    }

    @discardableResult
    func run(_ sql: String, _ args: [Any?] = []) -> Bool {
        guard let stmt = prepare(sql, args) else { return false }
        defer { sqlite3_finalize(stmt) }
        let rc = sqlite3_step(stmt)
        if rc != SQLITE_DONE && rc != SQLITE_ROW {
            NSLog("JWDroid step error %d: %@", rc, sql)
            return false
        }
        return true
    }

    func rows(_ sql: String, _ args: [Any?] = []) -> [[String: Any]] {
        guard let stmt = prepare(sql, args) else { return [] }
        defer { sqlite3_finalize(stmt) }

        var result: [[String: Any]] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            var row: [String: Any] = [:]
            for index in 0..<sqlite3_column_count(stmt) {
                let key = String(cString: sqlite3_column_name(stmt, index))
                switch sqlite3_column_type(stmt, index) {
                case SQLITE_INTEGER:
                    row[key] = sqlite3_column_int64(stmt, index)
                case SQLITE_FLOAT:
                    row[key] = sqlite3_column_double(stmt, index)
                case SQLITE_NULL:
                    row[key] = NSNull()
                default:
                    if let text = sqlite3_column_text(stmt, index) {
                        row[key] = String(cString: text)
                    } else {
                        row[key] = NSNull()
                    }
                }
            }
            result.append(row)
        }
        return result
    }

    func scalarInt(_ sql: String, _ args: [Any?] = []) -> Int? {
        guard let row = rows(sql, args).first, let value = row["v"] else { return nil }
        if value is NSNull { return nil }
        if let number = value as? Int64 { return Int(number) }
        if let number = value as? Int { return number }
        if let text = value as? String { return Int(text) }
        return nil
    }

    func scalarString(_ sql: String, _ args: [Any?] = []) -> String? {
        guard let row = rows(sql, args).first, let value = row["v"] else { return nil }
        if value is NSNull { return nil }
        return value as? String
    }

    var lastInsertId: Int64 {
        Int64(scalarInt("SELECT last_insert_rowid() AS v") ?? 0)
    }

    func transaction(_ body: () -> Void) {
        exec("BEGIN IMMEDIATE")
        body()
        exec("COMMIT")
    }

    private func prepare(_ sql: String, _ args: [Any?]) -> OpaquePointer? {
        guard let handle = handle else { return nil }
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &stmt, nil) == SQLITE_OK else {
            NSLog("JWDroid prepare failed: %@", sql)
            return nil
        }
        for (offset, argument) in args.enumerated() {
            let index = Int32(offset + 1)
            if argument == nil || argument is NSNull {
                sqlite3_bind_null(stmt, index)
            } else if let value = argument as? Int {
                sqlite3_bind_int64(stmt, index, Int64(value))
            } else if let value = argument as? Int64 {
                sqlite3_bind_int64(stmt, index, value)
            } else if let value = argument as? Double {
                sqlite3_bind_double(stmt, index, value)
            } else if let value = argument as? Bool {
                sqlite3_bind_int64(stmt, index, value ? 1 : 0)
            } else if let value = argument as? String {
                sqlite3_bind_text(stmt, index, value, -1, SQLITE_TRANSIENT)
            } else {
                sqlite3_bind_null(stmt, index)
            }
        }
        return stmt
    }
}

/// Android stores dates either as ISO-8601 UTC ("2024-05-01T10:00:00")
/// or as SQLite datetime ("2024-05-01 10:00:00"). Both are accepted.
enum ISO {
    private static let iso: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return formatter
    }()

    private static let sql: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()

    static func string(_ date: Date) -> String {
        iso.string(from: date)
    }

    static func date(_ value: String?) -> Date? {
        guard let value, !value.isEmpty else { return nil }
        return iso.date(from: value) ?? sql.date(from: value)
    }
}
