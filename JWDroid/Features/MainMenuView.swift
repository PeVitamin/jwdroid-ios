import SwiftUI

/// Every screen reachable from the main menu.
enum Route: Hashable {
    case territories
    case territory(Int64)
    case territoryInfo(Int64)
    case door(Int64)
    case visit(doorId: Int64, personId: Int64, visitId: Int64?)
    case people
    case chrono
    case reports
    case report(String)
    case session(Int64?)
    case backups
    case settings
    case about
}

struct MainMenuView: View {
    @EnvironmentObject private var settings: Settings
    @EnvironmentObject private var model: AppModel

    @State private var path: [Route] = []
    @State private var showChangelog = false
    @State private var showAbout = false
    @AppStorage("revision_notes_1_6") private var revisionNotesShown = false

    private struct Tile: Identifiable {
        let id: String
        let route: Route
        let icon: String
    }

    private let tiles: [Tile] = [
        Tile(id: "title_territory_list", route: .territories, icon: "map"),
        Tile(id: "title_people", route: .people, icon: "person.2"),
        Tile(id: "title_chrono", route: .chrono, icon: "timer"),
        Tile(id: "title_reports", route: .reports, icon: "chart.bar"),
        Tile(id: "menu_backups", route: .backups, icon: "externaldrive.badge.timemachine")
    ]

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(tiles) { tile in
                        NavigationLink(value: tile.route) {
                            MenuTile(title: L.t(tile.id), systemImage: tile.icon)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
            .background(Palette.background)
            .navigationTitle(L.t("app_name"))
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            path.append(.settings)
                        } label: {
                            Label(L.t("title_preferences"), systemImage: "gearshape")
                        }
                        Button {
                            showAbout = true
                        } label: {
                            Label(L.t("menu_about"), systemImage: "info.circle")
                        }
                        Button {
                            showChangelog = true
                        } label: {
                            Label(L.t("msg_revision_notes"), systemImage: "sparkles")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .navigationDestination(for: Route.self) { route in
                destination(for: route)
            }
            .sheet(isPresented: $showAbout) {
                AboutView()
            }
            .sheet(isPresented: $showChangelog) {
                ChangelogView()
            }
        }
        .onAppear {
            if !revisionNotesShown {
                revisionNotesShown = true
                showChangelog = true
            }
        }
    }

    @ViewBuilder
    private func destination(for route: Route) -> some View {
        switch route {
        case .territories:
            TerritoryListView()
        case .territory(let id):
            TerritoryView(territoryId: id)
        case .territoryInfo(let id):
            TerritoryInfoView(territoryId: id)
        case .door(let id):
            DoorView(doorId: id)
        case .visit(let doorId, let personId, let visitId):
            VisitEditorView(doorId: doorId, personId: personId, visitId: visitId)
        case .people:
            PeopleListView()
        case .chrono:
            ChronoView()
        case .reports:
            ReportListView()
        case .report(let month):
            ReportView(month: month)
        case .session(let id):
            SessionEditorView(sessionId: id)
        case .backups:
            BackupView()
        case .settings:
            SettingsView()
        case .about:
            AboutView()
        }
    }
}

private struct MenuTile: View {
    let title: String
    let systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 26, weight: .regular))
                .foregroundStyle(Palette.accent)
            Text(title)
                .font(.headline)
                .foregroundStyle(Palette.textPrimary)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
        .background(Palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: Style.corner, style: .continuous))
    }
}

