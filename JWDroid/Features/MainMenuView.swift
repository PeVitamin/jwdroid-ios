import SwiftUI
import UIKit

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

    @StateObject private var updates = UpdateChecker.shared

    @State private var path: [Route] = []
    @State private var showChangelog = false
    @State private var showAbout = false
    @State private var showCopied = false
    @AppStorage("revision_notes_1_6") private var revisionNotesShown = false

    static let supportPhone = "+7 708 245 7206"
    static let siteURL = URL(string: "https://sites.google.com/view/jdroid/full-page-embed?authuser=1")!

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
                        .buttonStyle(PressableStyle())
                    }
                }
                .padding(16)

                VStack(spacing: 14) {
                    Button {
                        UIApplication.shared.open(Self.siteURL)
                    } label: {
                        Label(L.t("menu_site"), systemImage: "safari")
                    }

                    Button {
                        UIPasteboard.general.string = Self.supportPhone
                        showCopied = true
                    } label: {
                        VStack(spacing: 2) {
                            Label(L.t("menu_support_author"), systemImage: "heart")
                            Text(Self.supportPhone)
                                .font(.caption)
                                .foregroundStyle(Palette.textSecondary)
                        }
                    }
                }
                .font(.footnote.weight(.medium))
                .foregroundStyle(Palette.accent)
                .buttonStyle(PressableStyle())
                .padding(.bottom, 24)
            }
            .background(Palette.background)
            .navigationTitle(L.t("app_name"))
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                // Settings stay one tap away: a direct gear button, not a hidden menu item.
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        path.append(.settings)
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel(L.t("title_preferences"))
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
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
                        Button {
                            Task { await updates.manualCheck() }
                        } label: {
                            Label(L.t("menu_check_updates"), systemImage: "arrow.triangle.2.circlepath")
                        }
                        Divider()
                        Button {
                            UIPasteboard.general.string = Self.supportPhone
                            showCopied = true
                        } label: {
                            Label(L.t("menu_support_author"), systemImage: "heart")
                        }
                        Button {
                            UIApplication.shared.open(Self.siteURL)
                        } label: {
                            Label(L.t("menu_site"), systemImage: "safari")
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
            .alert(L.t("support_copied"), isPresented: $showCopied) {
                Button(L.t("btn_ok"), role: .cancel) {}
            } message: {
                Text(Self.supportPhone)
            }
            .alert(L.t("update_available_title"), isPresented: Binding(
                get: { updates.available != nil },
                set: { if !$0 { updates.dismiss() } }
            ), presenting: updates.available) { update in
                Button(L.t("update_download")) { updates.openDownloadPage(update) }
                Button(L.t("btn_later"), role: .cancel) { updates.dismiss() }
            } message: { update in
                Text(update.notes.isEmpty
                     ? L.f("update_version_fmt", update.version, updates.currentVersion)
                     : update.notes)
            }
            .alert(L.t("menu_check_updates"), isPresented: Binding(
                get: { updates.manualMessage != nil },
                set: { if !$0 { updates.manualMessage = nil } }
            )) {
                Button(L.t("btn_ok"), role: .cancel) { updates.manualMessage = nil }
            } message: {
                Text(updates.manualMessage ?? "")
            }
        }
        .task {
            await updates.checkOnLaunch()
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
        .contentShape(RoundedRectangle(cornerRadius: Style.corner, style: .continuous))
    }
}
