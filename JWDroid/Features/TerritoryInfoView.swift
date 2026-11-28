import SwiftUI

struct TerritoryInfoView: View {
    let territoryId: Int64

    @EnvironmentObject private var model: AppModel

    @State private var info: TerritoryInfo?
    @State private var notes = ""
    @State private var started = Date()
    @State private var hasStarted = false
    @State private var finished = Date()
    @State private var hasFinished = false
    @State private var loaded = false

    var body: some View {
        Form {
            Section(L.t("lbl_territory_name")) {
                Text(info?.name ?? "")
                    .foregroundStyle(Palette.textPrimary)
            }

            Section(L.t("lbl_territory_notes")) {
                TextEditor(text: $notes)
                    .frame(minHeight: 120)
            }

            Section(L.t("lbl_territory_got")) {
                Toggle(L.t("lbl_territory_got"), isOn: $hasStarted)
                if hasStarted {
                    DatePicker(L.t("lbl_visit_date"), selection: $started, displayedComponents: .date)
                }
            }

            Section(L.t("lbl_territory_finished")) {
                Toggle(L.t("lbl_territory_finished"), isOn: $hasFinished)
                if hasFinished {
                    DatePicker(L.t("lbl_visit_date"), selection: $finished, displayedComponents: .date)
                }
            }

            if let modified = info?.modified {
                Section(L.t("lbl_territory_last_visit")) {
                    Text(modified.formatted(date: .abbreviated, time: .shortened))
                        .foregroundStyle(Palette.textSecondary)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .navigationTitle(L.t("action_territory_info"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(L.t("btn_ok")) { save() }
            }
        }
        .task(id: model.revision) { load() }
    }

    private func load() {
        let value = Store.shared.territoryInfo(territoryId)
        info = value
        notes = value.notes
        if let date = value.started {
            started = date
            hasStarted = true
        }
        if let date = value.finished {
            finished = date
            hasFinished = true
        }
        loaded = true
    }

    private func save() {
        Store.shared.saveTerritoryInfo(
            territoryId,
            notes: notes,
            started: hasStarted ? started : nil,
            finished: hasFinished ? finished : nil
        )
        model.changed()
    }
}
