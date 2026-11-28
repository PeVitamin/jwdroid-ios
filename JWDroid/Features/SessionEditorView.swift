import SwiftUI

struct SessionEditorView: View {
    let sessionId: Int64?

    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var date = Date()
    @State private var desc = ""
    @State private var minutes = 0
    @State private var counts: [String: Int] = SessionEditorView.emptyCounts
    @State private var loaded = false
    @State private var showDelete = false

    private static let emptyCounts: [String: Int] = [
        "magazines": 0, "brochures": 0, "books": 0, "tracts": 0,
        "publications": 0, "videos": 0, "returns": 0
    ]

    private static let oldCounters = ["books", "brochures", "magazines", "tracts", "returns"]
    private static let newCounters = ["publications", "videos", "returns"]

    var body: some View {
        Form {
            Section {
                DatePicker(L.t("lbl_visit_date"), selection: $date,
                           displayedComponents: [.date, .hourAndMinute])
                Stepper(value: $minutes, in: 0...2880, step: 5) {
                    HStack {
                        Text(L.t("lbl_hours"))
                        Spacer()
                        Text("\(minutes / 60) ч \(minutes % 60) мин")
                            .foregroundStyle(Palette.textSecondary)
                            .monospacedDigit()
                    }
                }
                TextField(L.t("lbl_session_desc"), text: $desc, axis: .vertical)
            }

            Section(L.t("title_session")) {
                ForEach(useNewCounters ? Self.newCounters : Self.oldCounters, id: \.self) { key in
                    counterRow(key)
                }
            }

            if sessionId != nil {
                Section {
                    Button(role: .destructive) {
                        showDelete = true
                    } label: {
                        Label(L.t("action_session_delete"), systemImage: "trash")
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .navigationTitle(L.t("title_session"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(L.t("btn_ok")) { save() }
            }
        }
        .alert(L.t("msg_delete_session"), isPresented: $showDelete) {
            Button(L.t("btn_cancel"), role: .cancel) {}
            Button(L.t("btn_ok"), role: .destructive) {
                if let sessionId {
                    Store.shared.deleteSession(sessionId)
                    model.changed()
                }
                dismiss()
            }
        }
        .task { load() }
    }

    private var useNewCounters: Bool {
        ReportYear.usesNewCounters(year: Calendar.current.component(.year, from: date))
    }

    private func counterRow(_ key: String) -> some View {
        HStack {
            Text(counterTitle(key))
            Spacer()
            Button {
                counts[key] = max(0, (counts[key] ?? 0) - 1)
            } label: {
                Image(systemName: "minus.circle")
            }
            .buttonStyle(.plain)
            .foregroundStyle(Palette.accent)

            Text(String(counts[key] ?? 0))
                .frame(minWidth: 28)
                .monospacedDigit()

            Button {
                counts[key] = (counts[key] ?? 0) + 1
            } label: {
                Image(systemName: "plus.circle")
            }
            .buttonStyle(.plain)
            .foregroundStyle(Palette.accent)
        }
    }

    private func counterTitle(_ key: String) -> String {
        switch key {
        case "books": return L.t("lbl_books")
        case "brochures": return L.t("lbl_brochures")
        case "magazines": return L.t("lbl_magazines")
        case "tracts": return L.t("lbl_tracts")
        case "publications": return L.t("lbl_publications")
        case "videos": return L.t("lbl_videos")
        case "returns": return L.t("lbl_returns")
        default: return key
        }
    }

    private func load() {
        guard !loaded else { return }
        if let sessionId, let session = Store.shared.session(sessionId) {
            date = session.date ?? Date()
            desc = session.desc
            minutes = session.minutes
            counts = [
                "magazines": session.magazines, "brochures": session.brochures,
                "books": session.books, "tracts": session.tracts,
                "publications": session.publications, "videos": session.videos,
                "returns": session.returns
            ]
        }
        loaded = true
    }

    private func save() {
        Store.shared.saveSession(
            id: sessionId,
            date: date,
            desc: desc,
            minutes: minutes,
            magazines: counts["magazines"] ?? 0,
            brochures: counts["brochures"] ?? 0,
            books: counts["books"] ?? 0,
            returns: counts["returns"] ?? 0,
            tracts: counts["tracts"] ?? 0,
            publications: counts["publications"] ?? 0,
            videos: counts["videos"] ?? 0
        )
        model.changed()
        dismiss()
    }
}
