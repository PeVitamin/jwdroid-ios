import SwiftUI

struct VisitEditorView: View {
    let doorId: Int64
    let personId: Int64
    let visitId: Int64?

    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var door: Door?
    @State private var personName = ""
    @State private var type: VisitType = .firstVisit
    @State private var date = Date()
    @State private var desc = ""
    @State private var counts: [String: Int] = VisitEditorView.emptyCounts
    @State private var loaded = false
    @State private var showDelete = false

    private static let emptyCounts: [String: Int] = [
        "books": 0, "brochures": 0, "magazines": 0,
        "tracts": 0, "publications": 0, "videos": 0
    ]

    private static let oldCounters = ["books", "brochures", "magazines", "tracts"]
    private static let newCounters = ["publications", "videos"]

    var body: some View {
        Form {
            Section {
                Picker(L.t("lbl_visit_type"), selection: $type) {
                    ForEach(VisitType.allCases) { value in
                        Label(value.title, systemImage: value.symbol).tag(value)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }

            if type != .na {
                Section(L.t("lbl_visit_text")) {
                    TextEditor(text: $desc)
                        .frame(minHeight: 90)
                }

                Section(L.t("lbl_visit_date")) {
                    DatePicker(L.t("lbl_visit_date"), selection: $date,
                               displayedComponents: [.date, .hourAndMinute])
                }

                countersSection
            } else {
                Section(L.t("lbl_visit_date")) {
                    DatePicker(L.t("lbl_visit_date"), selection: $date,
                               displayedComponents: [.date, .hourAndMinute])
                }
            }

            if visitId != nil {
                Section {
                    Button(role: .destructive) {
                        showDelete = true
                    } label: {
                        Label(L.t("action_visit_delete"), systemImage: "trash")
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .navigationTitle(personName.isEmpty ? (door?.name ?? L.t("title_visit")) : personName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(L.t("btn_ok")) { save() }
            }
        }
        .alert(L.t("msg_delete_visit"), isPresented: $showDelete) {
            Button(L.t("btn_cancel"), role: .cancel) {}
            Button(L.t("btn_ok"), role: .destructive) {
                if let visitId {
                    Store.shared.deleteVisit(visitId)
                    model.changed()
                }
                dismiss()
            }
        }
        .task { load() }
    }

    private var useNewCounters: Bool {
        let year = Calendar.current.component(.year, from: date)
        return ReportYear.usesNewCounters(year: year)
    }

    private var countersSection: some View {
        Section(L.t("lbl_visit_type")) {
            ForEach(useNewCounters ? Self.newCounters : Self.oldCounters, id: \.self) { key in
                counterRow(key)
            }
        }
    }

    private func counterRow(_ key: String) -> some View {
        HStack {
            Text(counterTitle(key))
                .foregroundStyle(Palette.textPrimary)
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
                .multilineTextAlignment(.center)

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
        default: return key
        }
    }

    private func load() {
        guard !loaded else { return }
        door = Store.shared.door(doorId)
        personName = Store.shared.persons(door: doorId).first { $0.id == personId }?.name ?? ""

        if let visitId, let visit = Store.shared.visit(visitId) {
            type = VisitType(rawValue: visit.type) ?? .firstVisit
            date = visit.date ?? Date()
            desc = visit.desc
            counts = [
                "books": visit.books, "brochures": visit.brochures, "magazines": visit.magazines,
                "tracts": visit.tracts, "publications": visit.publications, "videos": visit.videos
            ]
        } else {
            let previous = Store.shared.visits(door: doorId).filter { $0.personId == personId }
            let realVisits = previous.filter { $0.type != VisitType.na.rawValue }
            if realVisits.contains(where: { $0.type == VisitType.study.rawValue }) {
                type = .study
            } else if !realVisits.isEmpty {
                type = .returnVisit
            } else {
                type = .firstVisit
            }
            counts = Self.emptyCounts
        }
        loaded = true
    }

    private func save() {
        guard let door else { dismiss(); return }
        let payload = type == .na ? Self.emptyCounts : counts
        Store.shared.saveVisit(id: visitId, door: door, personId: personId, date: date,
                               type: type, desc: type == .na ? "" : desc, counts: payload)
        model.changed()
        dismiss()
    }
}
