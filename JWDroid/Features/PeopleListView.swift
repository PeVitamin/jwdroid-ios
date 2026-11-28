import SwiftUI

struct PeopleListView: View {
    @EnvironmentObject private var model: AppModel

    @State private var people: [Person] = []
    @State private var showAdd = false
    @State private var personName = ""
    @State private var renameTarget: Person?
    @State private var deleteTarget: Person?
    @State private var colorTarget: Person?

    var body: some View {
        List {
            if people.isEmpty {
                Text(L.t("lbl_people_list_empty"))
                    .foregroundStyle(Palette.textSecondary)
            }

            ForEach(people) { person in
                NavigationLink(value: Route.door(person.doorId)) {
                    HStack(spacing: 10) {
                        Circle()
                            .fill(Palette.doorColor(person.color1))
                            .frame(width: 10, height: 10)

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(person.name.isEmpty ? "—" : person.name)
                                    .font(.body.weight(.medium))
                                if person.reject != 0 {
                                    Image(systemName: "hand.raised.fill")
                                        .font(.caption2)
                                        .foregroundStyle(Palette.textSecondary)
                                }
                            }
                            Text(subtitle(person))
                                .font(.caption)
                                .foregroundStyle(Palette.textSecondary)
                                .lineLimit(1)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .listRowBackground(Palette.surface)
                .contextMenu {
                    Button {
                        personName = person.name
                        renameTarget = person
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
                    Button {
                        colorTarget = person
                    } label: {
                        Label(L.t("action_object_change_color"), systemImage: "paintpalette")
                    }
                    Button(role: .destructive) {
                        deleteTarget = person
                    } label: {
                        Label(L.t("action_person_delete"), systemImage: "trash")
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .navigationTitle(L.t("title_people"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    personName = ""
                    showAdd = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .alert(L.t("lbl_person_add_from_people"), isPresented: $showAdd) {
            TextField(L.t("msg_person"), text: $personName)
            Button(L.t("btn_cancel"), role: .cancel) {}
            Button(L.t("btn_ok")) {
                let trimmed = personName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return }
                _ = Store.shared.addStandalonePerson(name: trimmed)
                model.changed()
                load()
            }
        }
        .alert(L.t("action_person_change"), isPresented: Binding(
            get: { renameTarget != nil },
            set: { if !$0 { renameTarget = nil } }
        )) {
            TextField(L.t("msg_person"), text: $personName)
            Button(L.t("btn_cancel"), role: .cancel) { renameTarget = nil }
            Button(L.t("btn_ok")) {
                if let target = renameTarget {
                    let trimmed = personName.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty { Store.shared.renamePerson(target.id, name: trimmed) }
                    model.changed()
                }
                renameTarget = nil
                load()
            }
        }
        .alert(L.t("msg_delete_person"), isPresented: Binding(
            get: { deleteTarget != nil },
            set: { if !$0 { deleteTarget = nil } }
        )) {
            Button(L.t("btn_cancel"), role: .cancel) { deleteTarget = nil }
            Button(L.t("btn_ok"), role: .destructive) {
                if let target = deleteTarget {
                    Store.shared.deletePerson(target.id)
                    model.changed()
                }
                deleteTarget = nil
                load()
            }
        }
        .sheet(item: $colorTarget) { person in
            ColorPickerSheet(color1: person.color1) { color in
                Store.shared.setDoorColor(person.doorId, color1: color, color2: color)
                model.changed()
                load()
            }
        }
        .task(id: model.revision) { load() }
    }

    private func subtitle(_ person: Person) -> String {
        var parts: [String] = []
        if !person.territoryName.isEmpty { parts.append(person.territoryName) }
        if !person.doorName.isEmpty { parts.append(person.doorName) }
        return parts.joined(separator: " · ")
    }

    private func load() {
        people = Store.shared.allPersons()
    }
}
