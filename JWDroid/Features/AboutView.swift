import SwiftUI
import UIKit

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var showCopied = false

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(L.t("app_name"))
                        .font(.largeTitle.bold())
                    Text(version)
                        .font(.subheadline)
                        .foregroundStyle(Palette.textSecondary)

                    Text(L.t("app_description"))
                        .font(.body)

                    Text(L.t("lbl_thanks"))
                        .font(.caption)
                        .foregroundStyle(Palette.textSecondary)

                    Text("Неофициальная сборка для личного использования. Оригинал: JW Droid.")
                        .font(.caption2)
                        .foregroundStyle(Palette.textSecondary)

                    Divider()

                    VStack(alignment: .leading, spacing: 10) {
                        Text(L.t("menu_support_author"))
                            .font(.headline)

                        Button {
                            UIPasteboard.general.string = MainMenuView.supportPhone
                            showCopied = true
                        } label: {
                            Text("Kaspi: \(MainMenuView.supportPhone)")
                                .font(.subheadline)
                        }

                        Text(L.t("support_author_note"))
                            .font(.caption)
                            .foregroundStyle(Palette.textSecondary)

                        Link(destination: MainMenuView.siteURL) {
                            Text(L.t("menu_site"))
                                .font(.subheadline)
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .alert(L.t("support_copied"), isPresented: $showCopied) {
                Button(L.t("btn_ok"), role: .cancel) {}
            } message: {
                Text(MainMenuView.supportPhone)
            }
            .background(Palette.background)
            .navigationTitle(L.t("menu_about"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L.t("btn_ok")) { dismiss() }
                }
            }
        }
    }
}

struct ChangelogView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(L.t("msg_revision_notes_1_5"))
                    .font(.body)
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Palette.background)
            .navigationTitle(L.t("msg_revision_notes"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L.t("btn_ok")) { dismiss() }
                }
            }
        }
    }
}
