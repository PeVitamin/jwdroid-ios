import SwiftUI

private struct GridCell: Hashable {
    let row: Int
    let col: Int
}

struct TerritoryView: View {
    let territoryId: Int64

    @EnvironmentObject private var settings: Settings
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var doors: [Door] = []
    @State private var groups: [Int] = [0]
    @State private var group = 0

    @State private var showAddSingle = false
    @State private var showAddRange = false
    @State private var newDoorName = ""
    @State private var rangeFrom = ""
    @State private var rangeTo = ""

    @State private var showArrange = false
    @State private var arrangeCols = "6"
    @State private var arrangeTopDown = true
    @State private var arrangeLeftRight = true

    @State private var renameTarget: Door?
    @State private var colorTarget: Door?
    @State private var deleteTarget: Door?
    @State private var positionTarget: Door?
    @State private var positionRow = ""
    @State private var positionCol = ""

    @State private var showRenameTerritory = false
    @State private var showDeleteTerritory = false
    @State private var showInfo = false

    var body: some View {
        Group {
            if doors.isEmpty {
                emptyState
            } else if settings.displayTable {
                tableView
            } else {
                listView
            }
        }
        .background(Palette.background)
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        newDoorName = ""
                        showAddSingle = true
                    } label: {
                        Label(L.t("action_add_single_object"), systemImage: "plus.square")
                    }
                    Button {
                        rangeFrom = ""
                        rangeTo = ""
                        showAddRange = true
                    } label: {
                        Label(L.t("action_add_many_objects"), systemImage: "square.grid.3x3")
                    }

                    Divider()

                    Button {
                        showArrange = true
                    } label: {
                        Label(L.t("menu_territory_arrange"), systemImage: "square.grid.2x2")
                    }
                    Button {
                        Store.shared.sortDoors(territory: territoryId, group: group)
                        model.changed()
                    } label: {
                        Label(L.t("menu_territory_sort"), systemImage: "arrow.up.arrow.down")
                    }

                    Menu {
                        Button(L.t("menu_territory_shift_up")) { shift(-1, 0) }
                        Button(L.t("menu_territory_shift_down")) { shift(1, 0) }
                        Button(L.t("menu_territory_shift_left")) { shift(0, -1) }
                        Button(L.t("menu_territory_shift_right")) { shift(0, 1) }
                    } label: {
                        Label(L.t("menu_territory_arrange"), systemImage: "arrow.up.and.down.and.arrow.left.and.right")
                    }

                    Divider()

                    Button {
                        showInfo = true
                    } label: {
                        Label(L.t("action_territory_info"), systemImage: "info.circle")
                    }
                    Button {
                        newDoorName = name
                        showRenameTerritory = true
                    } label: {
                        Label(L.t("action_territory_change_name"), systemImage: "pencil")
                    }
                    Button {
                        settings.displayTable.toggle()
                    } label: {
                        Label(settings.displayTable ? L.t("menu_territory_layout") : L.t("menu_territory_layout"),
                              systemImage: settings.displayTable ? "list.bullet" : "square.grid.3x3")
                    }
                    Button(role: .destructive) {
                        showDeleteTerritory = true
                    } label: {
                        Label(L.t("action_territory_delete"), systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .alert(L.t("msg_object_name"), isPresented: $showAddSingle) {
            TextField(L.t("lbl_territory_name"), text: $newDoorName)
            Button(L.t("btn_cancel"), role: .cancel) {}
            Button(L.t("btn_ok")) { addSingle() }
        } message: {
            Text(L.t("dlg_add_single_object_note"))
        }
        .alert(L.t("action_add_many_objects"), isPresented: $showAddRange) {
            TextField(L.t("lbl_numbers_from"), text: $rangeFrom)
                .keyboardType(.numberPad)
            TextField(L.t("lbl_numbers_to"), text: $rangeTo)
                .keyboardType(.numberPad)
            Button(L.t("btn_cancel"), role: .cancel) {}
            Button(L.t("btn_ok")) { addRange() }
        }
        .alert(L.t("action_object_change_name"), isPresented: Binding(
            get: { renameTarget != nil },
            set: { if !$0 { renameTarget = nil } }
        )) {
            TextField(L.t("msg_object_name"), text: $newDoorName)
            Button(L.t("btn_cancel"), role: .cancel) { renameTarget = nil }
            Button(L.t("btn_ok")) {
                if let target = renameTarget {
                    let trimmed = newDoorName.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        Store.shared.renameDoor(target.id, name: trimmed)
                        model.changed()
                    }
                }
                renameTarget = nil
            }
        }
        .alert(L.t("msg_delete_object"), isPresented: Binding(
            get: { deleteTarget != nil },
            set: { if !$0 { deleteTarget = nil } }
        )) {
            Button(L.t("btn_cancel"), role: .cancel) { deleteTarget = nil }
            Button(L.t("btn_ok"), role: .destructive) {
                if let target = deleteTarget {
                    Store.shared.deleteDoor(target.id)
                    model.changed()
                }
                deleteTarget = nil
            }
        }
        .alert(L.t("menu_set_position"), isPresented: Binding(
            get: { positionTarget != nil },
            set: { if !$0 { positionTarget = nil } }
        )) {
            TextField(L.t("lbl_set_row"), text: $positionRow)
                .keyboardType(.numberPad)
            TextField(L.t("lbl_set_col"), text: $positionCol)
                .keyboardType(.numberPad)
            Button(L.t("btn_cancel"), role: .cancel) { positionTarget = nil }
            Button(L.t("btn_ok")) {
                if let target = positionTarget,
                   let row = Int(positionRow), let col = Int(positionCol) {
                    Store.shared.setDoorPosition(target.id, row: max(0, row - 1), col: max(0, col - 1))
                    model.changed()
                }
                positionTarget = nil
            }
        }
        .alert(L.t("action_territory_change_name"), isPresented: $showRenameTerritory) {
            TextField(L.t("lbl_territory_name"), text: $newDoorName)
            Button(L.t("btn_cancel"), role: .cancel) {}
            Button(L.t("btn_ok")) {
                let trimmed = newDoorName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    Store.shared.renameTerritory(territoryId, name: trimmed)
                    model.changed()
                    load()
                }
            }
        }
        .alert(L.t("dlg_territory_delete_title"), isPresented: $showDeleteTerritory) {
            Button(L.t("btn_cancel"), role: .cancel) {}
            Button(L.t("btn_ok"), role: .destructive) {
                Store.shared.deleteTerritory(territoryId)
                model.changed()
                dismiss()
            }
        } message: {
            Text(L.t("dlg_territory_delete_msg"))
        }
        .sheet(isPresented: $showArrange) {
            arrangeSheet
        }
        .sheet(isPresented: $showInfo) {
            NavigationStack {
                TerritoryInfoView(territoryId: territoryId)
            }
        }
        .sheet(item: $colorTarget) { door in
            ColorPickerSheet(color1: door.color1) { color in
                Store.shared.setDoorColor(door.id, color1: color, color2: color)
                model.changed()
            }
        }
        .task(id: model.revision) { load() }
    }

    // MARK: - Content

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "square.grid.3x3")
                .font(.system(size: 40))
                .foregroundStyle(Palette.textSecondary)
            Text(L.t("lbl_group_empty"))
                .foregroundStyle(Palette.textSecondary)
            Button {
                newDoorName = ""
                showAddSingle = true
            } label: {
                Label(L.t("action_add_single_object"), systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var tableView: some View {
        let cell = settings.doorCellSize
        let maxRow = doors.map(\.row).max() ?? 0
        let maxCol = doors.map(\.col).max() ?? 0
        var lookup: [GridCell: Door] = [:]
        for door in doors { lookup[GridCell(row: door.row, col: door.col)] = door }

        let columns = Array(repeating: GridItem(.fixed(cell), spacing: 6), count: max(1, maxCol + 1))

        return VStack(spacing: 0) {
            groupBar
            ScrollView([.horizontal, .vertical]) {
                LazyVGrid(columns: columns, alignment: .leading, spacing: 6) {
                    ForEach(0...max(0, maxRow), id: \.self) { row in
                        ForEach(0...max(0, maxCol), id: \.self) { col in
                            if let door = lookup[GridCell(row: row, col: col)] {
                                doorCell(door, size: cell)
                            } else {
                                Color.clear
                                    .frame(width: cell, height: cell)
                            }
                        }
                    }
                }
                .padding(16)
            }
        }
    }

    private var listView: some View {
        VStack(spacing: 0) {
            groupBar
            List {
                ForEach(doors) { door in
                    NavigationLink(value: Route.door(door.id)) {
                        HStack(spacing: 12) {
                            RoundedRectangle(cornerRadius: 3)
                                .fill(Palette.doorColor(door.color1))
                                .frame(width: 10, height: 34)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(door.name)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(Palette.textPrimary)
                                    .lineLimit(settings.listTextRows)

                                HStack(spacing: 8) {
                                    if let last = door.lastDate {
                                        Text(last.formatted(date: .numeric, time: .omitted))
                                    }
                                    if door.visitsNum > 0 {
                                        Text("\(L.t("title_visit")): \(door.visitsNum)")
                                    }
                                }
                                .font(.caption)
                                .foregroundStyle(Palette.textSecondary)

                                if !door.lastPersonName.isEmpty {
                                    Text("\(door.lastPersonName): \(door.lastDesc)")
                                        .font(.caption2)
                                        .foregroundStyle(Palette.textSecondary)
                                        .lineLimit(1)
                                }
                            }
                            Spacer()
                        }
                    }
                    .listRowBackground(Palette.surface)
                    .contextMenu { doorMenu(door) }
                    .swipeActions {
                        Button(role: .destructive) {
                            deleteTarget = door
                        } label: {
                            Label(L.t("action_object_delete"), systemImage: "trash")
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
    }

    private var groupBar: some View {
        HStack(spacing: 16) {
            Button {
                if group > 0 { group -= 1; load() }
            } label: {
                Image(systemName: "chevron.left")
            }
            .disabled(group <= 0)

            Text("\(group + 1) / \(groups.count)")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Palette.textSecondary)

            Button {
                if group + 1 < groups.count { group += 1; load() }
            } label: {
                Image(systemName: "chevron.right")
            }
            .disabled(group + 1 >= groups.count)

            Spacer()

            Button {
                let next = (groups.max() ?? 0) + 1
                Store.shared.addDoor(territory: territoryId, group: next, name: "")
                group = next
                model.changed()
                load()
            } label: {
                Label(L.t("btn_add"), systemImage: "plus.rectangle.on.rectangle")
                    .labelStyle(.titleAndIcon)
                    .font(.subheadline)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Palette.surface)
    }

    @ViewBuilder
    private func doorCell(_ door: Door, size: CGFloat) -> some View {
        NavigationLink(value: Route.door(door.id)) {
            DoorSwatch(name: door.name, color1: door.color1, color2: door.color2, size: size)
        }
        .buttonStyle(PressableStyle())
        .contextMenu { doorMenu(door) }
    }

    @ViewBuilder
    private func doorMenu(_ door: Door) -> some View {
        Button {
            newDoorName = door.name
            renameTarget = door
        } label: {
            Label(L.t("action_object_change_name"), systemImage: "pencil")
        }
        Button {
            colorTarget = door
        } label: {
            Label(L.t("action_object_change_color"), systemImage: "paintpalette")
        }
        Button {
            positionRow = String(door.row + 1)
            positionCol = String(door.col + 1)
            positionTarget = door
        } label: {
            Label(L.t("menu_set_position"), systemImage: "arrow.up.left.and.arrow.down.right")
        }
        Button {
            Store.shared.moveDoor(door.id, dRow: -1, dCol: 0)
            model.changed()
        } label: {
            Label(L.t("action_object_move_up"), systemImage: "arrow.up")
        }
        Button {
            Store.shared.moveDoor(door.id, dRow: 1, dCol: 0)
            model.changed()
        } label: {
            Label(L.t("action_object_move_down"), systemImage: "arrow.down")
        }
        Divider()
        Button(role: .destructive) {
            deleteTarget = door
        } label: {
            Label(L.t("action_object_delete"), systemImage: "trash")
        }
    }

    private var arrangeSheet: some View {
        NavigationStack {
            Form {
                TextField(L.t("lbl_cols"), text: $arrangeCols)
                    .keyboardType(.numberPad)
                Toggle(L.t("li_top_down"), isOn: $arrangeTopDown)
                Toggle(L.t("li_left_right"), isOn: $arrangeLeftRight)
            }
            .navigationTitle(L.t("menu_territory_arrange"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L.t("btn_cancel")) { showArrange = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L.t("btn_ok")) {
                        let cols = Int(arrangeCols) ?? 0
                        if cols > 0 {
                            Store.shared.arrange(territory: territoryId, group: group, cols: cols,
                                                 topDown: arrangeTopDown, leftRight: arrangeLeftRight)
                            model.changed()
                        }
                        showArrange = false
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }

    // MARK: - Data

    private func load() {
        name = Store.shared.territoryName(territoryId)
        groups = Store.shared.groups(territory: territoryId)
        if !groups.contains(group) {
            group = groups.first ?? 0
        }
        doors = Store.shared.doors(territory: territoryId, group: group)
    }

    private func addSingle() {
        let trimmed = newDoorName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        Store.shared.addDoor(territory: territoryId, group: group, name: trimmed)
        model.changed()
        load()
    }

    private func addRange() {
        guard let from = Int(rangeFrom), let to = Int(rangeTo), from <= to else { return }
        Store.shared.addDoors(territory: territoryId, group: group, from: from, to: to)
        model.changed()
        load()
    }

    private func shift(_ dRow: Int, _ dCol: Int) {
        Store.shared.shiftGroup(territory: territoryId, group: group, dRow: dRow, dCol: dCol)
        model.changed()
        load()
    }
}

struct ColorPickerSheet: View {
    let color1: Int
    var onPick: (Int) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                    ForEach(0..<Palette.doorColors.count, id: \.self) { index in
                        Button {
                            onPick(index)
                            dismiss()
                        } label: {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Palette.doorColor(index))
                                .frame(height: 56)
                                .overlay {
                                    if index == color1 {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(.white)
                                            .font(.headline)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
            .background(Palette.background)
            .navigationTitle(L.t("msg_choose_color"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L.t("btn_cancel")) { dismiss() }
                }
            }
        }
    }
}
