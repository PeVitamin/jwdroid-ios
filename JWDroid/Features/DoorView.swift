import SwiftUI

private struct VisitTarget: Hashable {
    let doorId: Int64
    let personId: Int64
    let visitId: Int64?
}

struct DoorView: View {
    let doorId: Int64

    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var door: Door?
    @State private var persons: [Person] = []
    @State private var selectedPerson: Int64?
    @State private var visits: [Visit] = []

    @State private var showAddPerson = false
    @State private var personName = ""
    @State private var renamePersonTarget: Person?
    @State private var colorTarget: Door?
    @State private var showRenameDoor = false
    @State private var doorName = ""
    @State private var showDeleteDoor = false
    @State private var visitTarget: VisitTarget?
    @State private var deleteVisitTarget: Visit?

    var body: some View {
        List {
            Section {
                summary
            }

            Section(L.t("title_people")) {
                personChips
            }

            Section(L.t("title_visit")) {
                if visitsForSelection.isEmpty {
                    Text(L.t("lbl_door_empty"))
                        .foregroundStyle(Palette.textSecondary)
                }
                ForEach(visitsForSelection) { visit in
                    Button {
                        visitTarget = VisitTarget(doorId: doorId, personId: visit.personId, visitId: visit.id)
                    } label: {
                        visitRow(visit)
                    }
                    .buttonStyle(.plain)
                    .swipeActions {
                        Button(role: .destructive) {
                            deleteVisitTarget = visit
                        } label: {
                            Label(L.t("action_visit_delete"), systemImage: "trash")
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .navigationTitle(door?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        addVisit()
                    } label: {
                        Label(L.t("action_object_add_na_visit"), systemImage: "plus.bubble")
                    }
                    Button {
                        doorName = door?.name ?? ""
                        showRenameDoor = true
                    } label: {
                        Label(L.t("action_object_change_name"), systemImage: "pencil")
                    }
                    if let door {
                        Button {
                            colorTarget = door
                        } label: {
                            Label(L.t("action_object_change_color"), systemImage: "paintpalette")
                        }
                    }
                    Divider()
                    Button(role: .destructive) {
                        showDeleteDoor = true
                    } label: {
                        Label(L.t("action_object_delete"), systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .alert(L.t("msg_person"), isPresented: $showAddPerson) {
            TextField(L.t("msg_person"), text: $personName)
            Button(L.t("btn_cancel"), role: .cancel) {}
            Button(L.t("btn_ok")) {
                let trimmed = personName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return }
                selectedPerson = Store.shared.addPerson(door: doorId, name: trimmed)
                model.changed()
                load()
            }
        }
        .alert(L.t("action_person_change"), isPresented: Binding(
            get: { renamePersonTarget != nil },
            set: { if !$0 { renamePersonTarget = nil } }
        )) {
            TextField(L.t("msg_person"), text: $personName)
            Button(L.t("btn_cancel"), role: .cancel) { renamePersonTarget = nil }
            Button(L.t("btn_ok")) {
                if let target = renamePersonTarget {
                    let trimmed = personName.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty { Store.shared.renamePerson(target.id, name: trimmed) }
                    model.changed()
                }
                renamePersonTarget = nil
                load()
            }
        }
        .alert(L.t("action_object_change_name"), isPresented: $showRenameDoor) {
            TextField(L.t("msg_object_name"), text: $doorName)
            Button(L.t("btn_cancel"), role: .cancel) {}
            Button(L.t("btn_ok")) {
                let trimmed = doorName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    Store.shared.renameDoor(doorId, name: trimmed)
                    model.changed()
                    load()
                }
            }
        }
        .alert(L.t("msg_delete_object"), isPresented: $showDeleteDoor) {
            Button(L.t("btn_cancel"), role: .cancel) {}
            Button(L.t("btn_ok"), role: .destructive) {
                Store.shared.deleteDoor(doorId)
                model.changed()
                dismiss()
            }
        }
        .alert(L.t("msg_delete_visit"), isPresented: Binding(
            get: { deleteVisitTarget != nil },
            set: { if !$0 { deleteVisitTarget = nil } }
        )) {
            Button(L.t("btn_cancel"), role: .cancel) { deleteVisitTarget = nil }
            Button(L.t("btn_ok"), role: .destructive) {
                if let target = deleteVisitTarget {
                    Store.shared.deleteVisit(target.id)
                    model.changed()
                }
                deleteVisitTarget = nil
                load()
            }
        }
        .sheet(item: $colorTarget) { door in
            ColorPickerSheet(color1: door.color1) { color in
                Store.shared.setDoorColor(door.id, color1: color, color2: color)
                model.changed()
            }
        }
        .navigationDestination(item: $visitTarget) { target in
            VisitEditorView(doorId: target.doorId, personId: target.personId, visitId: target.visitId)
        }
        .task(id: model.revision) { load() }
    }

    // MARK: - Parts

    private var summary: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Palette.doorColor(door?.color1 ?? 0))
                    .frame(width: 8, height: 28)
                Text(door?.name ?? "")
                    .font(.headline)
                Spacer()
                if let count = door?.visitsNum, count > 0 {
                    Text("\(L.t("title_visit")): \(count)")
                        .font(.caption)
                        .foregroundStyle(Palette.textSecondary)
                }
            }

            if let last = door?.lastDate {
                Text(last.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(Palette.textSecondary)
            }
            if let door, !door.lastPersonName.isEmpty {
                Text("\(door.lastPersonName): \(door.lastDesc)")
                    .font(.caption)
                    .foregroundStyle(Palette.textSecondary)
            }
        }
        .padding(.vertical, 2)
    }

    private var personChips: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(persons) { person in
                        Button {
                            selectedPerson = person.id
                        } label: {
                            HStack(spacing: 6) {
                                if person.reject != 0 {
                                    Image(systemName: "hand.raised")
                                        .font(.caption2)
                                }
                                Text(person.name.isEmpty ? "—" : person.name)
                                    .font(.subheadline)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(selectedPerson == person.id ? Palette.accent : Palette.buttonBg)
                            .foregroundStyle(selectedPerson == person.id ? Color.white : Palette.textPrimary)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button {
                                personName = person.name
                                renamePersonTarget = person
                            } label: {
                                Label(L.t("action_person_change"), systemImage: "pencil")
                            }
                            Button {
                                Store.shared.toggleReject(person: person.id)
                                model.changed()
                                load()
                            } label: {
                                Label(person.reject == 0 ? L.t("action_person_reject") : L.t("action_person_nreject"),
                                      systemImage: "hand.raised")
                            }
                            Button(role: .destructive) {
                                Store.shared.deletePerson(person.id)
                                model.changed()
                                load()
                            } label: {
                                Label(L.t("action_person_delete"), systemImage: "trash")
                            }
                        }
                    }

                    Button {
                        personName = ""
                        showAddPerson = true
                    } label: {
                        Image(systemName: "plus")
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Palette.buttonBg)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func visitRow(_ visit: Visit) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: VisitType(rawValue: visit.type)?.symbol ?? "circle")
                .foregroundStyle(Palette.accent)
                .frame(width: 22)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(VisitType(rawValue: visit.type)?.title ?? "")
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    if let date = visit.date {
                        Text(date.formatted(date: .numeric, time: .shortened))
                            .font(.caption)
                            .foregroundStyle(Palette.textSecondary)
                    }
                }
                if !visit.desc.isEmpty {
                    Text(visit.desc)
                        .font(.caption)
                        .foregroundStyle(Palette.textSecondary)
                        .lineLimit(3)
                }
                let counters = counterSummary(visit)
                if !counters.isEmpty {
                    Text(counters)
                        .font(.caption2)
                        .foregroundStyle(Palette.textSecondary)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func counterSummary(_ visit: Visit) -> String {
        var parts: [String] = []
        if visit.publications > 0 { parts.append("\(L.t("lbl_publications")): \(visit.publications)") }
        if visit.videos > 0 { parts.append("\(L.t("lbl_videos")): \(visit.videos)") }
        if visit.books > 0 { parts.append("\(L.t("lbl_books")): \(visit.books)") }
        if visit.brochures > 0 { parts.append("\(L.t("lbl_brochures")): \(visit.brochures)") }
        if visit.magazines > 0 { parts.append("\(L.t("lbl_magazines")): \(visit.magazines)") }
        if visit.tracts > 0 { parts.append("\(L.t("lbl_tracts")): \(visit.tracts)") }
        return parts.joined(separator: " · ")
    }

    // MARK: - Data

    private var visitsForSelection: [Visit] {
        guard let selectedPerson else { return visits }
        return visits.filter { $0.personId == selectedPerson }
    }

    private func load() {
        door = Store.shared.door(doorId)
        persons = Store.shared.persons(door: doorId)
        visits = Store.shared.visits(door: doorId)
        if selectedPerson == nil || !persons.contains(where: { $0.id == selectedPerson }) {
            selectedPerson = persons.first?.id
        }
    }

    private func addVisit() {
        let personId: Int64
        if let selectedPerson {
            personId = selectedPerson
        } else {
            personId = Store.shared.addPerson(door: doorId, name: "")
            selectedPerson = personId
            model.changed()
            load()
        }
        visitTarget = VisitTarget(doorId: doorId, personId: personId, visitId: nil)
    }
}
