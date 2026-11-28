import SwiftUI

/// Persisted preferences, mirroring the Android SharedPreferences keys.
final class Settings: ObservableObject {
    static let shared = Settings()

    private let defaults = UserDefaults.standard

    @Published var themeMode: String {
        didSet { defaults.set(themeMode, forKey: "theme_mode") }
    }
    @Published var language: String {
        didSet {
            defaults.set(language, forKey: "language")
            L.apply(language)
        }
    }
    @Published var listTextRows: Int {
        didSet { defaults.set(listTextRows, forKey: "list_text_rows") }
    }
    @Published var tableButtonSize: Int {
        didSet { defaults.set(tableButtonSize, forKey: "table_button_size") }
    }
    @Published var hideVisited: Bool {
        didSet { defaults.set(hideVisited, forKey: "hide_visited") }
    }
    @Published var addSorted: Bool {
        didSet { defaults.set(addSorted, forKey: "object_add_sorted") }
    }
    @Published var autosetColor: Bool {
        didSet { defaults.set(autosetColor, forKey: "autoset_color") }
    }
    @Published var colorReject: Int {
        didSet { defaults.set(colorReject, forKey: "color_reject") }
    }
    @Published var colorVisit: Int {
        didSet { defaults.set(colorVisit, forKey: "color_visit") }
    }
    @Published var colorReturn: Int {
        didSet { defaults.set(colorReturn, forKey: "color_return_visit") }
    }
    @Published var colorStudy: Int {
        didSet { defaults.set(colorStudy, forKey: "color_study") }
    }
    @Published var autobackup: Bool {
        didSet { defaults.set(autobackup, forKey: "autobackup") }
    }
    @Published var numBackups: Int {
        didSet { defaults.set(numBackups, forKey: "num_backups") }
    }
    @Published var displayTable: Bool {
        didSet { defaults.set(displayTable, forKey: "doorDisplayMode") }
    }

    private init() {
        themeMode = defaults.string(forKey: "theme_mode") ?? "system"
        language = defaults.string(forKey: "language") ?? "system"
        listTextRows = defaults.object(forKey: "list_text_rows") as? Int ?? 2
        tableButtonSize = defaults.object(forKey: "table_button_size") as? Int ?? 2
        hideVisited = defaults.object(forKey: "hide_visited") as? Bool ?? false
        addSorted = defaults.object(forKey: "object_add_sorted") as? Bool ?? true
        autosetColor = defaults.object(forKey: "autoset_color") as? Bool ?? true
        colorReject = defaults.object(forKey: "color_reject") as? Int ?? 4
        colorVisit = defaults.object(forKey: "color_visit") as? Int ?? 3
        colorReturn = defaults.object(forKey: "color_return_visit") as? Int ?? 2
        colorStudy = defaults.object(forKey: "color_study") as? Int ?? 1
        autobackup = defaults.object(forKey: "autobackup") as? Bool ?? true
        numBackups = defaults.object(forKey: "num_backups") as? Int ?? 20
        displayTable = defaults.object(forKey: "doorDisplayMode") as? Bool ?? false

        L.apply(language)
    }

    var colorScheme: ColorScheme? {
        switch themeMode {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    var doorCellSize: CGFloat {
        switch tableButtonSize {
        case 1: return 44
        case 3: return 74
        default: return 58
        }
    }
}

/// Bumps every time the database changes, so open screens reload.
final class AppModel: ObservableObject {
    static let shared = AppModel()
    @Published private(set) var revision = 0

    func changed() {
        revision += 1
    }
}
