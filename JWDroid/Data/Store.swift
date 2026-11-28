import Foundation

/// All database operations live here, mirroring the Android activities' SQL.
final class Store {
    static let shared = Store()

    private let db = DB.shared
    private let settings = Settings.shared

    // MARK: - Territories

    func territories() -> [Territory] {
        let rows = db.rows("""
            SELECT ROWID AS id, name, strftime('%s', started) AS started,
                   strftime('%s', finished) AS finished
            FROM territory ORDER BY started DESC
            """)
        var items = rows.compactMap { row -> Territory? in
            let id = Int64(row.int("id"))
            guard id > 0 else { return nil }
            return Territory(
                id: id,
                name: row.string("name"),
                started: self.dateFromSeconds(row["started"]),
                finished: self.dateFromSeconds(row["finished"])
            )
        }

        let colors = db.rows("SELECT territory_id, color1 FROM door ORDER BY territory_id, group_id, order_num")
        var byTerritory: [Int64: [Int]] = [:]
        for row in colors {
            let id = Int64(row.int("territory_id"))
            byTerritory[id, default: []].append(row.int("color1"))
        }
        for index in items.indices {
            items[index].doorColors = byTerritory[items[index].id] ?? []
        }
        return items
    }

    func addTerritory(name: String) {
        db.run("INSERT INTO territory (name, created, started) VALUES (?, datetime('now'), datetime('now'))", [name])
    }

    func renameTerritory(_ id: Int64, name: String) {
        db.run("UPDATE territory SET name = ? WHERE ROWID = ?", [name, id])
    }

    func deleteTerritory(_ id: Int64) {
        db.transaction {
            db.run("DELETE FROM person WHERE door_id IN (SELECT ROWID FROM door WHERE territory_id = ?)", [id])
            db.run("DELETE FROM door WHERE territory_id = ?", [id])
            db.run("DELETE FROM visit WHERE territory_id = ?", [id])
            db.run("DELETE FROM territory WHERE ROWID = ?", [id])
        }
    }

    func territoryName(_ id: Int64) -> String {
        db.scalarString("SELECT name AS v FROM territory WHERE ROWID = ?", [id]) ?? ""
    }

    func territoryInfo(_ id: Int64) -> TerritoryInfo {
        guard let row = db.rows("""
            SELECT name, notes, strftime('%s', started) AS started,
                   strftime('%s', finished) AS finished, strftime('%s', modified) AS modified
            FROM territory WHERE ROWID = ?
            """, [id]).first else {
            return TerritoryInfo(name: "", notes: "", started: nil, finished: nil, modified: nil)
        }
        return TerritoryInfo(
            name: row.string("name"),
            notes: row.string("notes"),
            started: dateFromSeconds(row["started"]),
            finished: dateFromSeconds(row["finished"]),
            modified: dateFromSeconds(row["modified"])
        )
    }

    func saveTerritoryInfo(_ id: Int64, notes: String, started: Date?, finished: Date?) {
        db.run("UPDATE territory SET notes = ?, started = ?, finished = ? WHERE ROWID = ?", [
            notes,
            started.map { ISO.string($0) },
            finished.map { ISO.string($0) },
            id
        ])
    }

    // MARK: - Doors

    func doors(territory id: Int64, group: Int? = nil) -> [Door] {
        var sql = """
            SELECT ROWID AS id, territory_id, group_id, order_num, col, row, name,
                   color1, color2, visits_num, last_person_name, last_desc,
                   last_person_reject, manual_color, strftime('%s', last_date) AS last_date,
                   strftime('%s', last_modified_date) AS last_modified_date
            FROM door WHERE territory_id = ?
            """
        var args: [Any?] = [id]
        if let group {
            sql += " AND group_id = ?"
            args.append(group)
        }
        sql += " ORDER BY group_id, order_num ASC"

        return db.rows(sql, args).compactMap { row in
            let doorId = Int64(row.int("id"))
            guard doorId > 0 else { return nil }
            return Door(
                id: doorId,
                territoryId: Int64(row.int("territory_id")),
                groupId: row.int("group_id"),
                orderNum: row.int("order_num"),
                col: row.int("col"),
                row: row.int("row"),
                name: row.string("name"),
                color1: row.int("color1"),
                color2: row.int("color2"),
                visitsNum: row.int("visits_num"),
                lastDate: dateFromSeconds(row["last_date"]),
                lastPersonName: row.string("last_person_name"),
                lastDesc: row.string("last_desc"),
                lastPersonReject: row.int("last_person_reject"),
                manualColor: row.int("manual_color"),
                lastModified: dateFromSeconds(row["last_modified_date"])
            )
        }
    }

    func door(_ id: Int64) -> Door? {
        doors(territory: Int64(db.scalarInt("SELECT territory_id AS v FROM door WHERE ROWID = ?", [id]) ?? 0))
            .first { $0.id == id }
    }

    func groups(territory id: Int64) -> [Int] {
        let maxGroup = db.scalarInt("SELECT MAX(group_id) AS v FROM door WHERE territory_id = ?", [id]) ?? 0
        return Array(0...max(maxGroup, 0))
    }

    @discardableResult
    func addDoor(territory: Int64, group: Int, name: String) -> Int64 {
        let orderNum: Int
        if settings.addSorted {
            orderNum = sortedOrderNum(territory: territory, group: group, name: name)
        } else {
            orderNum = (db.scalarInt("SELECT MAX(order_num) AS v FROM door WHERE territory_id = ? AND group_id = ?", [territory, group]) ?? 0) + 1
        }

        var row = db.scalarInt("SELECT MAX(row) AS v FROM door WHERE territory_id = ? AND group_id = ?", [territory, group]) ?? -1
        if row < 0 { row = 0 }
        var col = db.scalarInt("SELECT MAX(col) + 1 AS v FROM door WHERE territory_id = ? AND group_id = ? AND row = ?", [territory, group, row]) ?? 0

        var cols = 6
        if row > 0 {
            cols = db.scalarInt("SELECT MAX(col) + 1 AS v FROM door WHERE territory_id = ? AND group_id = ?", [territory, group]) ?? 6
        }
        if col >= cols {
            col = 0
            row += 1
        }

        db.run("UPDATE door SET order_num = order_num + 1 WHERE territory_id = ? AND group_id = ? AND order_num >= ?", [territory, group, orderNum])
        db.run("""
            INSERT INTO door (territory_id, group_id, order_num, col, row, name,
                              color1, color2, visits_num, last_person_name, last_date, last_desc)
            VALUES (?, ?, ?, ?, ?, ?, 0, 0, 0, NULL, NULL, NULL)
            """, [territory, group, orderNum, col, row, name])
        return db.lastInsertId
    }

    func addDoors(territory: Int64, group: Int, from: Int, to: Int) {
        guard from <= to else { return }
        for number in from...to {
            addDoor(territory: territory, group: group, name: String(number))
        }
    }

    func deleteDoor(_ id: Int64) {
        let territory = Int64(db.scalarInt("SELECT territory_id AS v FROM door WHERE ROWID = ?", [id]) ?? 0)
        let group = db.scalarInt("SELECT group_id AS v FROM door WHERE ROWID = ?", [id]) ?? 0
        db.transaction {
            db.run("DELETE FROM visit WHERE door_id = ?", [id])
            db.run("DELETE FROM person WHERE door_id = ?", [id])
            db.run("DELETE FROM door WHERE ROWID = ?", [id])
        }
        fixOrderNums(territory: territory, group: group)
    }

    func renameDoor(_ id: Int64, name: String) {
        db.run("UPDATE door SET name = ? WHERE ROWID = ?", [name, id])
    }

    func setDoorColor(_ id: Int64, color1: Int, color2: Int) {
        db.run("UPDATE door SET color1 = ?, color2 = ?, manual_color = 1 WHERE ROWID = ?", [color1, color2, id])
    }

    /// Shifts every door of a group, like «Сдвинуть» in the Android menu.
    func shiftGroup(territory: Int64, group: Int, dRow: Int, dCol: Int) {
        db.run("UPDATE door SET row = row + ?, col = col + ? WHERE territory_id = ? AND group_id = ?",
               [dRow, dCol, territory, group])
    }

    /// Arranges the group into a grid with the given column count and direction.
    func arrange(territory: Int64, group: Int, cols: Int, topDown: Bool, leftRight: Bool) {
        guard cols > 0 else { return }
        let ids = db.rows("SELECT ROWID AS id FROM door WHERE territory_id = ? AND group_id = ? ORDER BY order_num ASC", [territory, group])
            .map { Int64($0.int("id")) }
        guard !ids.isEmpty else { return }

        let rowsCount = Int(ceil(Double(ids.count) / Double(cols)))
        var col = leftRight ? 0 : cols - 1
        var row = topDown ? 0 : rowsCount - 1

        for id in ids {
            db.run("UPDATE door SET col = ?, row = ? WHERE ROWID = ?", [col, row, id])
            if leftRight {
                col += 1
                if col >= cols {
                    col = 0
                    row += topDown ? 1 : -1
                }
            } else {
                col -= 1
                if col < 0 {
                    col = cols - 1
                    row += topDown ? 1 : -1
                }
            }
        }
    }

    func sortDoors(territory: Int64, group: Int) {
        let items = db.rows("SELECT ROWID AS id, name FROM door WHERE territory_id = ? AND group_id = ?", [territory, group])
            .map { (id: Int64($0.int("id")), name: $0.string("name")) }
            .sorted { NaturalSort.less($0.name, $1.name) }
        for (index, item) in items.enumerated() {
            db.run("UPDATE door SET order_num = ? WHERE ROWID = ?", [index, item.id])
        }
    }

    func moveDoor(_ id: Int64, dRow: Int, dCol: Int) {
        guard let door = door(id) else { return }
        let newRow = door.row + dRow
        let newCol = door.col + dCol
        if let other = db.rows("SELECT ROWID AS id FROM door WHERE territory_id = ? AND group_id = ? AND row = ? AND col = ?",
                                [door.territoryId, door.groupId, newRow, newCol]).first {
            db.run("UPDATE door SET row = ?, col = ? WHERE ROWID = ?", [door.row, door.col, other.int("id")])
        }
        db.run("UPDATE door SET row = ?, col = ? WHERE ROWID = ?", [newRow, newCol, id])
    }

    func setDoorPosition(_ id: Int64, row: Int, col: Int) {
        guard let door = door(id) else { return }
        if let other = db.rows("SELECT ROWID AS id FROM door WHERE territory_id = ? AND group_id = ? AND row = ? AND col = ?",
                                [door.territoryId, door.groupId, row, col]).first {
            db.run("UPDATE door SET row = ?, col = ? WHERE ROWID = ?", [door.row, door.col, other.int("id")])
        }
        db.run("UPDATE door SET row = ?, col = ? WHERE ROWID = ?", [row, col, id])
    }

    func moveDoorInList(_ id: Int64, up: Bool) {
        guard let door = door(id) else { return }
        let other = up
            ? db.rows("SELECT ROWID AS id, order_num FROM door WHERE territory_id = ? AND group_id = ? AND order_num < ? ORDER BY order_num DESC LIMIT 1",
                      [door.territoryId, door.groupId, door.orderNum]).first
            : db.rows("SELECT ROWID AS id, order_num FROM door WHERE territory_id = ? AND group_id = ? AND order_num > ? ORDER BY order_num ASC LIMIT 1",
                      [door.territoryId, door.groupId, door.orderNum]).first
        guard let other else { return }
        db.run("UPDATE door SET order_num = ? WHERE ROWID = ?", [other.int("order_num"), id])
        db.run("UPDATE door SET order_num = ? WHERE ROWID = ?", [door.orderNum, other.int("id")])
    }

    func setDoorListPosition(_ id: Int64, newOrder: Int) {
        guard let door = door(id) else { return }
        let target = max(0, newOrder - 1)
        if target < door.orderNum {
            db.run("UPDATE door SET order_num = order_num + 1 WHERE territory_id = ? AND group_id = ? AND order_num >= ? AND order_num <= ?",
                   [door.territoryId, door.groupId, target, door.orderNum - 1])
        } else if target > door.orderNum {
            db.run("UPDATE door SET order_num = order_num - 1 WHERE territory_id = ? AND group_id = ? AND order_num >= ? AND order_num <= ?",
                   [door.territoryId, door.groupId, door.orderNum + 1, target])
        }
        db.run("UPDATE door SET order_num = ? WHERE ROWID = ?", [target, id])
    }

    // MARK: - Persons

    func persons(door id: Int64) -> [Person] {
        db.rows("SELECT ROWID AS id, door_id, name, reject FROM person WHERE door_id = ? ORDER BY ROWID", [id])
            .compactMap { row in
                let personId = Int64(row.int("id"))
                guard personId > 0 else { return nil }
                return Person(id: personId, doorId: id, name: row.string("name"), reject: row.int("reject"),
                              doorName: "", territoryId: 0, territoryName: "", color1: 0, color2: 0)
            }
    }

    func allPersons() -> [Person] {
        db.rows("""
            SELECT person.ROWID AS id, person.door_id, person.name, person.reject,
                   door.name AS door_name, door.territory_id, door.color1, door.color2,
                   territory.name AS territory_name
            FROM person
            LEFT JOIN door ON door.ROWID = person.door_id
            LEFT JOIN territory ON territory.ROWID = door.territory_id
            ORDER BY person.name COLLATE NOCASE
            """).compactMap { row in
            let id = Int64(row.int("id"))
            guard id > 0 else { return nil }
            return Person(
                id: id,
                doorId: Int64(row.int("door_id")),
                name: row.string("name"),
                reject: row.int("reject"),
                doorName: row.string("door_name"),
                territoryId: Int64(row.int("territory_id")),
                territoryName: row.string("territory_name"),
                color1: row.int("color1"),
                color2: row.int("color2")
            )
        }
    }

    func addPerson(door: Int64, name: String) -> Int64 {
        db.run("INSERT INTO person (door_id, name) VALUES (?, ?)", [door, name])
        return db.lastInsertId
    }

    /// Person added from the people screen: Android creates a door with territory 0.
    func addStandalonePerson(name: String) -> Int64 {
        db.run("""
            INSERT INTO door (territory_id, group_id, col, row, name, color1, color2, visits_num, order_num)
            VALUES (0, 0, 0, 0, '', 0, 0, 0, 0)
            """)
        let doorId = db.lastInsertId
        db.run("INSERT INTO person (door_id, name) VALUES (?, ?)", [doorId, name])
        return db.lastInsertId
    }

    func renamePerson(_ id: Int64, name: String) {
        db.run("UPDATE person SET name = ? WHERE ROWID = ?", [name, id])
    }

    func toggleReject(person id: Int64) {
        db.run("UPDATE person SET reject = 1 - reject WHERE ROWID = ?", [id])
        if let doorId = db.scalarInt("SELECT door_id AS v FROM person WHERE ROWID = ?", [id]) {
            updateDoorColor(Int64(doorId))
        }
    }

    func deletePerson(_ id: Int64) {
        let doorId = Int64(db.scalarInt("SELECT door_id AS v FROM person WHERE ROWID = ?", [id]) ?? 0)
        db.transaction {
            db.run("DELETE FROM visit WHERE person_id = ?", [id])
            db.run("DELETE FROM person WHERE ROWID = ?", [id])
        }
        updateVisits(door: doorId)
    }

    // MARK: - Visits

    func visits(door: Int64) -> [Visit] {
        db.rows("""
            SELECT ROWID AS id, territory_id, door_id, person_id, strftime('%s', date) AS date,
                   desc, type, brochures, books, magazines, tracts, publications, videos
            FROM visit WHERE door_id = ? ORDER BY person_id ASC, date DESC
            """, [door]).compactMap { row in
            let id = Int64(row.int("id"))
            guard id > 0 else { return nil }
            return Visit(
                id: id,
                territoryId: Int64(row.int("territory_id")),
                doorId: door,
                personId: Int64(row.int("person_id")),
                date: self.dateFromSeconds(row["date"]),
                desc: row.string("desc"),
                type: row.int("type"),
                brochures: row.int("brochures"),
                books: row.int("books"),
                magazines: row.int("magazines"),
                tracts: row.int("tracts"),
                publications: row.int("publications"),
                videos: row.int("videos")
            )
        }
    }

    func visit(_ id: Int64) -> Visit? {
        guard let row = db.rows("""
            SELECT ROWID AS id, territory_id, door_id, person_id, strftime('%s', date) AS date,
                   desc, type, brochures, books, magazines, tracts, publications, videos
            FROM visit WHERE ROWID = ?
            """, [id]).first else { return nil }
        return Visit(
            id: id,
            territoryId: Int64(row.int("territory_id")),
            doorId: Int64(row.int("door_id")),
            personId: Int64(row.int("person_id")),
            date: dateFromSeconds(row["date"]),
            desc: row.string("desc"),
            type: row.int("type"),
            brochures: row.int("brochures"),
            books: row.int("books"),
            magazines: row.int("magazines"),
            tracts: row.int("tracts"),
            publications: row.int("publications"),
            videos: row.int("videos")
        )
    }

    func saveVisit(id: Int64?, door: Door, personId: Int64, date: Date, type: VisitType,
                   desc: String, counts: [String: Int]) {
        let values: [Any?] = [
            desc, type.rawValue, ISO.string(date),
            counts["magazines"] ?? 0, counts["brochures"] ?? 0, counts["books"] ?? 0,
            counts["tracts"] ?? 0, counts["publications"] ?? 0, counts["videos"] ?? 0
        ]
        if let id {
            db.run("""
                UPDATE visit SET desc = ?, type = ?, date = ?, magazines = ?, brochures = ?,
                       books = ?, tracts = ?, publications = ?, videos = ? WHERE ROWID = ?
                """, values + [id])
        } else {
            db.run("""
                INSERT INTO visit (territory_id, door_id, person_id, desc, calc_auto, type, date,
                                   magazines, brochures, books, tracts, publications, videos)
                VALUES (?, ?, ?, ?, 0, ?, ?, ?, ?, ?, ?, ?, ?)
                """, [door.territoryId, door.id, personId] + values)
        }
        updateVisits(door: door.id)
    }

    func deleteVisit(_ id: Int64) {
        guard let visit = visit(id) else { return }
        db.run("DELETE FROM visit WHERE ROWID = ?", [id])
        updateVisits(door: visit.doorId)
    }

    /// Recalculates door counters and the automatic color, like Door.updateVisits.
    func updateVisits(door id: Int64) {
        guard let row = db.rows("SELECT territory_id FROM door WHERE ROWID = ?", [id]).first else { return }
        let territoryId = Int64(row.int("territory_id"))

        let last = db.rows("""
            SELECT date, desc, person.name AS person_name, person.reject AS person_reject
            FROM visit LEFT JOIN person ON person.ROWID = visit.person_id
            WHERE visit.door_id = ? AND visit.type != ? ORDER BY date DESC LIMIT 1
            """, [id, VisitType.na.rawValue]).first

        if let last {
            db.run("UPDATE door SET last_date = ?, last_desc = ?, last_person_name = ?, last_person_reject = ? WHERE ROWID = ?", [
                last.stringOpt("date"), last.stringOpt("desc"),
                last.stringOpt("person_name"), last.intOpt("person_reject"), id
            ])
        } else {
            db.run("UPDATE door SET last_date = NULL, last_desc = NULL, last_person_name = NULL, last_person_reject = NULL WHERE ROWID = ?", [id])
        }

        db.run("UPDATE door SET last_modified_date = (SELECT date FROM visit WHERE door_id = door.ROWID ORDER BY date DESC LIMIT 1) WHERE ROWID = ?", [id])
        db.run("UPDATE door SET visits_num = (SELECT COUNT(*) FROM visit WHERE door_id = ?) WHERE ROWID = ?", [id, id])
        db.run("UPDATE territory SET modified = (SELECT date FROM visit WHERE territory_id = territory.ROWID ORDER BY date DESC LIMIT 1) WHERE ROWID = ?", [territoryId])

        updateDoorColor(id)
    }

    /// Automatic color rules from Door.updateColor.
    func updateDoorColor(_ id: Int64) {
        let manual = db.scalarInt("SELECT manual_color AS v FROM door WHERE ROWID = ?", [id]) ?? 0
        guard settings.autosetColor, manual == 0 else { return }

        let personsCount = db.scalarInt("SELECT COUNT(*) AS v FROM person WHERE door_id = ?", [id]) ?? 0
        guard personsCount > 0 else {
            db.run("UPDATE door SET color1 = 0, color2 = 0 WHERE ROWID = ?", [id])
            return
        }

        if settings.colorReject != -1 {
            let nonRejected = db.scalarInt("SELECT COUNT(*) AS v FROM person WHERE door_id = ? AND reject = 0", [id]) ?? 0
            if nonRejected == 0 {
                db.run("UPDATE door SET color1 = ?, color2 = ? WHERE ROWID = ?", [settings.colorReject, settings.colorReject, id])
                return
            }
        }

        let maxType = db.scalarInt("""
            SELECT MAX(visit.type) AS v FROM visit
            LEFT JOIN person ON person.ROWID = visit.person_id
            WHERE person.reject = 0 AND visit.door_id = ?
            """, [id])

        var color: Int?
        if let maxType {
            if maxType == VisitType.firstVisit.rawValue {
                color = settings.colorVisit
            } else if maxType == VisitType.returnVisit.rawValue {
                color = settings.colorReturn
            } else if maxType == VisitType.study.rawValue {
                color = settings.colorStudy
            }
        }

        if let color, color != -1 {
            db.run("UPDATE door SET color1 = ?, color2 = ? WHERE ROWID = ?", [color, color, id])
        } else {
            db.run("UPDATE door SET color1 = 0, color2 = 0 WHERE ROWID = ?", [id])
        }
    }

    // MARK: - Sessions and reports

    func session(_ id: Int64) -> Session? {
        guard let row = db.rows("""
            SELECT ROWID AS id, strftime('%s', date) AS date, desc, minutes, books, brochures,
                   magazines, tracts, returns, publications, videos
            FROM session WHERE ROWID = ?
            """, [id]).first else { return nil }
        return Session(
            id: id,
            date: dateFromSeconds(row["date"]),
            desc: row.string("desc"),
            minutes: row.int("minutes"),
            books: row.int("books"),
            brochures: row.int("brochures"),
            magazines: row.int("magazines"),
            tracts: row.int("tracts"),
            returns: row.int("returns"),
            publications: row.int("publications"),
            videos: row.int("videos")
        )
    }

    func sessions(month: String) -> [Session] {
        db.rows("""
            SELECT ROWID AS id, strftime('%s', date) AS date, desc, minutes, books, brochures,
                   magazines, tracts, returns, publications, videos
            FROM session WHERE strftime('%Y%m', date, 'localtime') = ? ORDER BY date DESC
            """, [month]).compactMap { row in
            let id = Int64(row.int("id"))
            guard id > 0 else { return nil }
            return Session(
                id: id,
                date: self.dateFromSeconds(row["date"]),
                desc: row.string("desc"),
                minutes: row.int("minutes"),
                books: row.int("books"),
                brochures: row.int("brochures"),
                magazines: row.int("magazines"),
                tracts: row.int("tracts"),
                returns: row.int("returns"),
                publications: row.int("publications"),
                videos: row.int("videos")
            )
        }
    }

    func saveSession(id: Int64?, date: Date, desc: String, minutes: Int,
                     magazines: Int, brochures: Int, books: Int, returns: Int,
                     tracts: Int, publications: Int, videos: Int) {
        let values: [Any?] = [ISO.string(date), desc, minutes, magazines, books, brochures,
                              String(returns), tracts, publications, videos]
        if let id {
            db.run("""
                UPDATE session SET date = ?, desc = ?, minutes = ?, magazines = ?, books = ?,
                       brochures = ?, returns = ?, tracts = ?, publications = ?, videos = ?
                WHERE ROWID = ?
                """, values + [id])
        } else {
            db.run("""
                INSERT INTO session (date, desc, minutes, magazines, books, brochures, returns,
                                     tracts, publications, videos)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """, values)
        }
    }

    func deleteSession(_ id: Int64) {
        db.run("DELETE FROM session WHERE ROWID = ?", [id])
    }

    struct MonthSummary: Identifiable {
        let month: String
        let minutes: Int
        let magazines: Int
        let brochures: Int
        let books: Int
        let tracts: Int
        let publications: Int
        let videos: Int
        let returns: Int
        let sessions: Int
        let visits: Int

        var id: String { month }
    }

    func monthSummary(_ month: String) -> MonthSummary {
        let sessionRow = db.rows("""
            SELECT SUM(minutes) AS minutes, SUM(magazines) AS magazines, SUM(brochures) AS brochures,
                   SUM(books) AS books, SUM(tracts) AS tracts, SUM(publications) AS publications,
                   SUM(videos) AS videos, SUM(returns) AS returns, COUNT(*) AS cnt
            FROM session WHERE strftime('%Y%m', date, 'localtime') = ?
            """, [month]).first ?? [:]

        let visitRow = db.rows("""
            SELECT SUM(magazines) AS magazines, SUM(brochures) AS brochures, SUM(books) AS books,
                   SUM(tracts) AS tracts, SUM(publications) AS publications, SUM(videos) AS videos,
                   COUNT(*) AS cnt
            FROM visit WHERE strftime('%Y%m', date, 'localtime') = ?
            """, [month]).first ?? [:]

        return MonthSummary(
            month: month,
            minutes: sessionRow.int("minutes"),
            magazines: sessionRow.int("magazines") + visitRow.int("magazines"),
            brochures: sessionRow.int("brochures") + visitRow.int("brochures"),
            books: sessionRow.int("books") + visitRow.int("books"),
            tracts: sessionRow.int("tracts") + visitRow.int("tracts"),
            publications: sessionRow.int("publications") + visitRow.int("publications"),
            videos: sessionRow.int("videos") + visitRow.int("videos"),
            returns: sessionRow.int("returns"),
            sessions: sessionRow.int("cnt"),
            visits: visitRow.int("cnt")
        )
    }

    func months() -> [String] {
        let rows = db.rows("""
            SELECT DISTINCT strftime('%Y%m', date, 'localtime') AS m FROM session
            UNION SELECT DISTINCT strftime('%Y%m', date, 'localtime') FROM visit
            ORDER BY m DESC
            """)
        var set = Set(rows.map { $0.string("m") })
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMM"
        let now = Date()
        for offset in 0..<12 {
            if let date = Calendar.current.date(byAdding: .month, value: -offset, to: now) {
                set.insert(formatter.string(from: date))
            }
        }
        set.remove("")
        return set.sorted(by: >)
    }

    /// Autosums used by the chronometer, from visits made since the session started.
    func autoCounts(since begin: Date) -> (publications: Int, videos: Int, returns: Int) {
        let since = Int(begin.timeIntervalSince1970)
        let now = Int(Date().timeIntervalSince1970)
        let row = db.rows("""
            SELECT SUM(publications) AS publications, SUM(videos) AS videos
            FROM visit WHERE strftime('%s', date) >= ? AND strftime('%s', date) <= ?
            """, [since, now]).first ?? [:]
        let returns = db.scalarInt("""
            SELECT COUNT(*) AS v FROM visit WHERE type > 1
            AND strftime('%s', date) >= ? AND strftime('%s', date) <= ?
            """, [since, now]) ?? 0
        return (row.int("publications"), row.int("videos"), returns)
    }

    // MARK: - Helpers

    private func dateFromSeconds(_ value: Any?) -> Date? {
        guard let value else { return nil }
        if value is NSNull { return nil }
        var seconds: Double?
        if let number = value as? Int64 { seconds = Double(number) }
        if let number = value as? Int { seconds = Double(number) }
        if let text = value as? String { seconds = Double(text) }
        guard let seconds, seconds > 0 else { return nil }
        return Date(timeIntervalSince1970: seconds)
    }

    private func sortedOrderNum(territory: Int64, group: Int, name: String) -> Int {
        let items = db.rows("SELECT ROWID AS id, name, order_num FROM door WHERE territory_id = ? AND group_id = ? ORDER BY order_num",
                            [territory, group])
        for item in items where NaturalSort.less(name, item.string("name")) {
            return item.int("order_num")
        }
        return (items.last?.int("order_num") ?? 0) + 1
    }

    private func fixOrderNums(territory: Int64, group: Int) {
        let ids = db.rows("SELECT ROWID AS id FROM door WHERE territory_id = ? AND group_id = ? ORDER BY order_num", [territory, group])
        for (index, item) in ids.enumerated() {
            db.run("UPDATE door SET order_num = ? WHERE ROWID = ?", [index, item.int("id")])
        }
    }
}
