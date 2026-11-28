import Foundation

/// Reads and writes the same backup format as the Android app: a zip with one XML file per table.
enum BackupService {
    struct Table {
        let name: String
        let columns: [String]
    }

    static let tables: [Table] = [
        Table(name: "door", columns: ["territory_id", "group_id", "col", "row", "name", "color1", "color2",
                                      "visits_num", "last_date", "last_person_name", "last_desc",
                                      "last_person_reject", "order_num", "manual_color", "last_modified_date"]),
        Table(name: "person", columns: ["door_id", "name", "reject"]),
        Table(name: "territory", columns: ["name", "notes", "created", "started", "finished", "modified"]),
        Table(name: "visit", columns: ["territory_id", "door_id", "person_id", "date", "desc", "type",
                                       "calc_auto", "brochures", "books", "magazines", "tracts", "videos",
                                       "publications"]),
        Table(name: "session", columns: ["date", "minutes", "books", "brochures", "magazines", "tracts",
                                         "returns", "desc", "videos", "publications"])
    ]

    // MARK: - Export

    static func makeArchive() -> Data {
        var entries: [(name: String, data: Data)] = []
        for table in tables {
            entries.append((name: "\(table.name).xml", data: tableXML(table)))
        }
        return Zip.archive(entries)
    }

    static func suggestedFileName() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd-HH-mm-ss"
        return "jwdroid_\(formatter.string(from: Date())).zip"
    }

    private static func tableXML(_ table: Table) -> Data {
        var xml = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<document>\n"
        let columns = table.columns.map { $0 }.joined(separator: ",")
        let rows = DB.shared.rows("SELECT ROWID,\(columns) FROM \(table.name)")

        for row in rows {
            xml += "\t<\(table.name)>\n"
            xml += "\t\t<ROWID>\(row.int("ROWID"))</ROWID>\n"
            for column in table.columns {
                xml += "\t\t<\(column)>\(escape(row.string(column)))</\(column)>\n"
            }
            xml += "\t</\(table.name)>\n"
        }
        xml += "</document>\n"
        return Data(xml.utf8)
    }

    private static func escape(_ value: String) -> String {
        value
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }

    // MARK: - Import

    static func restore(from archive: Data) throws {
        let files = Zip.extract(archive)
        guard !files.isEmpty else { throw BackupError.invalidArchive }

        var parsed: [String: [[String: String]]] = [:]
        for (name, contents) in files where name.hasSuffix(".xml") {
            let table = String(name.dropLast(4))
            guard tables.contains(where: { $0.name == table }) else {
                throw BackupError.invalidArchive
            }
            let parser = RecordsParser()
            let xmlParser = XMLParser(data: contents)
            xmlParser.delegate = parser
            guard xmlParser.parse() else { throw BackupError.invalidArchive }
            parsed[table] = parser.records[table] ?? []
        }

        guard !parsed.isEmpty else { throw BackupError.invalidArchive }

        DB.shared.exec("BEGIN IMMEDIATE")
        for table in tables {
            guard let records = parsed[table.name] else { continue }
            DB.shared.run("DELETE FROM \(table.name)")
            for record in records {
                var names = ["ROWID"]
                var values: [Any?] = [Int(record["ROWID"] ?? "") ?? 0]
                var placeholders = ["?"]
                for column in table.columns {
                    names.append(column)
                    placeholders.append("?")
                    let raw = record[column]
                    if raw == nil || raw == "null" {
                        values.append(nil)
                    } else {
                        values.append(raw)
                    }
                }
                DB.shared.run("INSERT INTO \(table.name) (\(names.joined(separator: ","))) VALUES (\(placeholders.joined(separator: ",")))",
                              values)
            }
        }
        DB.shared.exec("COMMIT")
    }

    enum BackupError: LocalizedError {
        case invalidArchive

        var errorDescription: String? {
            L.t("msg_restore_backup_failed")
        }
    }
}

/// Parses `<document><table>...</table></document>` into dictionaries.
private final class RecordsParser: NSObject, XMLParserDelegate {
    private(set) var records: [String: [[String: String]]] = [:]

    private var recordTag: String?
    private var current: [String: String] = [:]
    private var text = ""

    func parser(_ parser: XMLParser, didStartElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?,
                attributes attributeDict: [String: String] = [:]) {
        text = ""
        if elementName == "document" { return }
        if recordTag == nil {
            recordTag = elementName
            current = [:]
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        text += string
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?) {
        if elementName == recordTag, let tag = recordTag {
            records[tag, default: []].append(current)
            recordTag = nil
            current = [:]
        } else if recordTag != nil {
            current[elementName] = text
        }
        text = ""
    }
}
