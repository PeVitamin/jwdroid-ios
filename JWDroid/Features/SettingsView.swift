import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var settings: Settings

    @StateObject private var updates = UpdateChecker.shared

    @State private var showAbout = false
    @State private var showChangelog = false
    @State private var showCopied = false

    var body: some View {
        Form {
            Section(L.t("pref_title_appearance")) {
                Picker(L.t("pref_theme"), selection: $settings.themeMode) {
                    Text(L.t("pref_theme_system")).tag("system")
                    Text(L.t("pref_theme_light")).tag("light")
                    Text(L.t("pref_theme_dark")).tag("dark")
                }

                Picker(L.t("menu_language"), selection: $settings.language) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(language.title).tag(language.rawValue)
                    }
                }

                Stepper(value: $settings.listTextRows, in: 1...5) {
                    HStack {
                        Text(L.t("pref_list_text_rows"))
                        Spacer()
                        Text(String(settings.listTextRows))
                            .foregroundStyle(Palette.textSecondary)
                    }
                }

                Picker(L.t("pref_table_button_size"), selection: $settings.tableButtonSize) {
                    Text("S").tag(1)
                    Text("M").tag(2)
                    Text("L").tag(3)
                }
                .pickerStyle(.segmented)

                Toggle(L.t("pref_hide_visited"), isOn: $settings.hideVisited)
                Toggle(L.t("pref_object_add_sorted"), isOn: $settings.addSorted)
            }

            Section(L.t("pref_title_colors")) {
                Toggle(L.t("pref_autocolor"), isOn: $settings.autosetColor)

                if settings.autosetColor {
                    colorRow(L.t("pref_color_reject"), value: $settings.colorReject)
                    colorRow(L.t("pref_color_visit"), value: $settings.colorVisit)
                    colorRow(L.t("pref_color_return"), value: $settings.colorReturn)
                    colorRow(L.t("pref_color_study"), value: $settings.colorStudy)
                }
            }

            Section(L.t("pref_title_backup")) {
                Toggle(L.t("pref_autobackup"), isOn: $settings.autobackup)
                Stepper(value: $settings.numBackups, in: 1...100) {
                    HStack {
                        Text(L.t("pref_num_backups"))
                        Spacer()
                        Text(String(settings.numBackups))
                            .foregroundStyle(Palette.textSecondary)
                    }
                }
                NavigationLink(value: Route.backups) {
                    Label(L.t("pref_backups_manage"), systemImage: "externaldrive")
                }
            }

            Section(L.t("menu_support_author")) {
                Button {
                    UIPasteboard.general.string = MainMenuView.supportPhone
                    showCopied = true
                } label: {
                    HStack {
                        Label("Kaspi", systemImage: "creditcard")
                        Spacer()
                        Text(MainMenuView.supportPhone)
                            .foregroundStyle(Palette.textSecondary)
                    }
                }
                .tint(Palette.textPrimary)

                Link(destination: MainMenuView.siteURL) {
                    Label(L.t("menu_site"), systemImage: "safari")
                }
            }

            Section {
                Button {
                    Task { await updates.manualCheck() }
                } label: {
                    Label(L.t("menu_check_updates"), systemImage: "arrow.triangle.2.circlepath")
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
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .navigationTitle(L.t("title_preferences"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showAbout) { AboutView() }
        .sheet(isPresented: $showChangelog) { ChangelogView() }
        .alert(L.t("support_copied"), isPresented: $showCopied) {
            Button(L.t("btn_ok"), role: .cancel) {}
        } message: {
            Text(MainMenuView.supportPhone)
        }
        .alert(L.t("menu_check_updates"), isPresented: Binding(
            get: { updates.manualMessage != nil },
            set: { if !$0 { updates.manualMessage = nil } }
        )) {
            Button(L.t("btn_ok"), role: .cancel) { updates.manualMessage = nil }
        } message: {
            Text(updates.manualMessage ?? "")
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
    }

    private func colorRow(_ title: String, value: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(Palette.textPrimary)

            HStack(spacing: 10) {
                Button {
                    value.wrappedValue = -1
                } label: {
                    ZStack {
                        Circle().fill(Palette.buttonBg)
                        Image(systemName: "slash")
                            .font(.caption)
                            .foregroundStyle(Palette.textSecondary)
                    }
                    .frame(width: 26, height: 26)
                    .overlay {
                        if value.wrappedValue == -1 {
                            Circle().stroke(Palette.accent, lineWidth: 2)
                        }
                    }
                }
                .buttonStyle(.plain)

                ForEach(0..<Palette.doorColors.count, id: \.self) { index in
                    Button {
                        value.wrappedValue = index
                    } label: {
                        Circle()
                            .fill(Palette.doorColor(index))
                            .frame(width: 26, height: 26)
                            .overlay {
                                if value.wrappedValue == index {
                                    Circle().stroke(Palette.accent, lineWidth: 2)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

