import SwiftUI

struct TerritoryListView: View {
    @EnvironmentObject private var model: AppModel

    @State private var territories: [Territory] = []
    @State private var showAdd = false
    @State private var newName = ""
    @State private var renameTarget: Territory?
    @State private var deleteTarget: Territory?

    var body: some View {
        List {
            if territories.isEmpty {
                Text(L.t("territory_list_empty"))
                    .foregroundStyle(Palette.textSecondary)
                    .listRowBackground(Color.clear)
            }

            ForEach(territories) { territory in
                NavigationLink(value: Route.territory(territory.id)) {
                    row(territory)
                }
                .listRowBackground(Palette.surface)
                .contextMenu {
                    Button {
                        renameTarget = territory
                        newName = territory.name
                    } label: {
                        Label(L.t("action_territory_change_name"), systemImage: "pencil")
                    }
                    NavigationLink(value: Route.territoryInfo(territory.id)) {
                        Label(L.t("action_territory_info"), systemImage: "info.circle")
                    }
                    Button(role: .destructive) {
                        deleteTarget = territory
                    } label: {
                        Label(L.t("action_territory_delete"), systemImage: "trash")
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .navigationTitle(L.t("title_territory_list"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    newName = ""
                    showAdd = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .alert(L.t("dlg_territory_add_label"), isPresented: $showAdd) {
            TextField(L.t("lbl_territory_name"), text: $newName)
            Button(L.t("btn_cancel"), role: .cancel) {}
            Button(L.t("btn_ok")) {
                let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { return }
                Store.shared.addTerritory(name: name)
                model.changed()
                load()
            }
        } message: {
            Text(L.t("dlg_territory_add_note"))
        }
        .alert(L.t("action_territory_change_name"), isPresented: Binding(
            get: { renameTarget != nil },
            set: { if !$0 { renameTarget = nil } }
        )) {
            TextField(L.t("lbl_territory_name"), text: $newName)
            Button(L.t("btn_cancel"), role: .cancel) { renameTarget = nil }
            Button(L.t("btn_ok")) {
                let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                if let target = renameTarget, !name.isEmpty {
                    Store.shared.renameTerritory(target.id, name: name)
                    model.changed()
                }
                renameTarget = nil
                load()
            }
        }
        .alert(L.t("dlg_territory_delete_title"), isPresented: Binding(
            get: { deleteTarget != nil },
            set: { if !$0 { deleteTarget = nil } }
        ), presenting: deleteTarget) { target in
            Button(L.t("btn_cancel"), role: .cancel) { deleteTarget = nil }
            Button(L.t("btn_ok"), role: .destructive) {
                Store.shared.deleteTerritory(target.id)
                deleteTarget = nil
                model.changed()
                load()
            }
        } message: { _ in
            Text(L.t("dlg_territory_delete_msg"))
        }
        .task(id: model.revision) { load() }
    }

    private func load() {
        territories = Store.shared.territories()
    }

    private func row(_ territory: Territory) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(territory.name)
                .font(.headline)
                .foregroundStyle(Palette.textPrimary)

            HStack(spacing: 12) {
                if let started = territory.started {
                    Label(started.formatted(date: .numeric, time: .omitted), systemImage: "calendar")
                        .font(.caption)
                        .foregroundStyle(Palette.textSecondary)
                }
                if let finished = territory.finished {
                    Label(finished.formatted(date: .numeric, time: .omitted), systemImage: "checkmark.circle")
                        .font(.caption)
                        .foregroundStyle(Palette.textSecondary)
                }
            }

            if !territory.doorColors.isEmpty {
                HistogramBar(colors: territory.doorColors)
            }
        }
        .padding(.vertical, 4)
    }
}

/// Door color histogram from the Android territory list.
struct HistogramBar: View {
    let colors: [Int]
    var height: CGFloat = 8

    var body: some View {
        Canvas { context, canvas in
            guard !colors.isEmpty, canvas.width > 0 else { return }
            let count = CGFloat(colors.count)
            let spacing = count > 1 ? CGFloat(1) : 0
            let segment = max(1, (canvas.width - spacing * (count - 1)) / count)
            var x: CGFloat = 0
            for color in colors {
                let rect = CGRect(x: x, y: 0, width: segment, height: canvas.height)
                context.fill(Path(roundedRect: rect, cornerRadius: 1),
                             with: .color(Palette.doorColor(color)))
                x += segment + spacing
            }
        }
        .allowsHitTesting(false)
        .frame(height: height)
    }
}
