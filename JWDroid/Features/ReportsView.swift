import SwiftUI

struct ReportListView: View {
    @EnvironmentObject private var model: AppModel

    @State private var months: [String] = []

    var body: some View {
        List {
            if months.isEmpty {
                Text(L.t("lbl_report_list_empty"))
                    .foregroundStyle(Palette.textSecondary)
            }

            ForEach(months, id: \.self) { month in
                let summary = Store.shared.monthSummary(month)
                NavigationLink(value: Route.report(month)) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(MonthTitle.format(month))
                            .font(.headline)
                        Text(ReportView.minutesString(summary.minutes))
                            .font(.caption)
                            .foregroundStyle(Palette.textSecondary)
                        HStack(spacing: 10) {
                            if summary.publications > 0 {
                                Text("\(L.t("lbl_publications")): \(summary.publications)")
                            }
                            if summary.videos > 0 {
                                Text("\(L.t("lbl_videos")): \(summary.videos)")
                            }
                            if summary.returns > 0 {
                                Text("\(L.t("lbl_returns")): \(summary.returns)")
                            }
                        }
                        .font(.caption2)
                        .foregroundStyle(Palette.textSecondary)
                    }
                    .padding(.vertical, 3)
                }
                .listRowBackground(Palette.surface)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .navigationTitle(L.t("title_reports"))
        .task(id: model.revision) { months = Store.shared.months() }
    }
}

struct ReportView: View {
    let month: String

    @EnvironmentObject private var model: AppModel

    @State private var sessions: [Session] = []

    var body: some View {
        List {
            Section(L.t("lbl_report_summary")) {
                let summary = Store.shared.monthSummary(month)
                row(L.t("lbl_hours"), "\(summary.minutes / 60) / \(summary.minutes % 60)")
                row(L.t("lbl_publications"), String(summary.publications))
                row(L.t("lbl_videos"), String(summary.videos))
                row(L.t("lbl_returns"), String(summary.returns))
                row(L.t("lbl_magazines"), String(summary.magazines))
                row(L.t("lbl_brochures"), String(summary.brochures))
                row(L.t("lbl_books"), String(summary.books))
                row(L.t("lbl_tracts"), String(summary.tracts))
                row(L.t("title_visit"), String(summary.visits))
            }

            Section(L.t("title_session")) {
                if sessions.isEmpty {
                    Text(L.t("lbl_report_no_data"))
                        .foregroundStyle(Palette.textSecondary)
                }
                ForEach(sessions) { session in
                    NavigationLink(value: Route.session(session.id)) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(minutes(session.minutes))
                                    .font(.body.weight(.medium))
                                Spacer()
                                if let date = session.date {
                                    Text(date.formatted(date: .numeric, time: .shortened))
                                        .font(.caption)
                                        .foregroundStyle(Palette.textSecondary)
                                }
                            }
                            if !session.desc.isEmpty {
                                Text(session.desc)
                                    .font(.caption)
                                    .foregroundStyle(Palette.textSecondary)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .listRowBackground(Palette.surface)
                    .swipeActions {
                        Button(role: .destructive) {
                            Store.shared.deleteSession(session.id)
                            model.changed()
                            load()
                        } label: {
                            Label(L.t("action_session_delete"), systemImage: "trash")
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .navigationTitle(MonthTitle.format(month))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: Route.session(nil)) {
                    Image(systemName: "plus")
                }
            }
        }
        .task(id: model.revision) { load() }
    }

    private func load() {
        sessions = Store.shared.sessions(month: month)
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(Palette.textPrimary)
            Spacer()
            Text(value)
                .foregroundStyle(Palette.textSecondary)
                .monospacedDigit()
        }
    }

    private func minutes(_ total: Int) -> String {
        Self.minutesString(total)
    }

    static func minutesString(_ total: Int) -> String {
        "\(total / 60) ч \(total % 60) мин"
    }
}

enum MonthTitle {
    static func format(_ month: String) -> String {
        let parser = DateFormatter()
        parser.dateFormat = "yyyyMM"
        guard let date = parser.date(from: month) else { return month }
        let formatter = DateFormatter()
        formatter.dateFormat = "LLLL yyyy"
        return formatter.string(from: date).capitalized
    }
}
