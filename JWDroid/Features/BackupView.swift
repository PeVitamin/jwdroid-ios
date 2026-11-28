import SwiftUI
import UniformTypeIdentifiers

struct BackupView: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject private var dropbox = DropboxClient.shared

    @State private var localBackups: [URL] = []
    @State private var remoteBackups: [DropboxClient.BackupEntry] = []
    @State private var lastExport: URL?
    @State private var showImporter = false
    @State private var busy = false
    @State private var message: String?
    @State private var confirmRestore: URL?
    @State private var confirmRemote: DropboxClient.BackupEntry?

    var body: some View {
        List {
            Section(L.t("pref_title_backup")) {
                Button {
                    createBackup()
                } label: {
                    Label(L.t("msg_create_backup"), systemImage: "arrow.down.doc")
                }

                Button {
                    showImporter = true
                } label: {
                    Label(L.t("action_backup_restore"), systemImage: "arrow.up.doc")
                }
            }

            if let lastExport {
                Section(L.t("msg_backup_created")) {
                    ShareLink(item: lastExport) {
                        Label(lastExport.lastPathComponent, systemImage: "square.and.arrow.up")
                    }
                }
            }

            Section(L.t("menu_backups")) {
                if localBackups.isEmpty {
                    Text(L.t("lbl_backup_list_empty"))
                        .foregroundStyle(Palette.textSecondary)
                }
                ForEach(localBackups, id: \.self) { url in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(url.lastPathComponent)
                                .font(.subheadline)
                            if let size = fileSize(url) {
                                Text(size)
                                    .font(.caption2)
                                    .foregroundStyle(Palette.textSecondary)
                            }
                        }
                        Spacer()
                        ShareLink(item: url) {
                            Image(systemName: "square.and.arrow.up")
                        }
                    }
                    .contextMenu {
                        Button {
                            confirmRestore = url
                        } label: {
                            Label(L.t("action_backup_restore"), systemImage: "clock.arrow.circlepath")
                        }
                        Button(role: .destructive) {
                            try? FileManager.default.removeItem(at: url)
                            loadLocal()
                        } label: {
                            Label(L.t("action_backup_delete"), systemImage: "trash")
                        }
                    }
                }
            }

            Section("Dropbox") {
                if dropbox.connected {
                    HStack {
                        Label("Dropbox", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(Palette.accent)
                        Spacer()
                        Button(L.t("dropbox_disconnect")) { dropbox.disconnect() }
                            .font(.caption)
                    }

                    Button {
                        uploadToDropbox()
                    } label: {
                        Label(L.t("action_save_data"), systemImage: "icloud.and.arrow.up")
                    }
                    .disabled(busy || dropbox.busy)

                    if remoteBackups.isEmpty {
                        Text(L.t("lbl_backup_list_empty"))
                            .foregroundStyle(Palette.textSecondary)
                    }
                    ForEach(remoteBackups) { entry in
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(entry.name)
                                    .font(.subheadline)
                                if let modified = entry.modified {
                                    Text(modified.formatted(date: .numeric, time: .shortened))
                                        .font(.caption2)
                                        .foregroundStyle(Palette.textSecondary)
                                }
                            }
                            Spacer()
                            Button {
                                confirmRemote = entry
                            } label: {
                                Image(systemName: "arrow.down.circle")
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(Palette.accent)
                        }
                        .swipeActions {
                            Button(role: .destructive) {
                                deleteRemote(entry)
                            } label: {
                                Label(L.t("action_backup_delete"), systemImage: "trash")
                            }
                        }
                    }

                    Button {
                        refreshRemote()
                    } label: {
                        Label(L.t("action_backup_restore"), systemImage: "arrow.clockwise")
                    }
                    .disabled(busy || dropbox.busy)
                } else {
                    Button {
                        dropbox.connect()
                    } label: {
                        Label("Dropbox", systemImage: "link")
                    }
                }

                if let error = dropbox.errorText {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .navigationTitle(L.t("menu_backups"))
        .navigationBarTitleDisplayMode(.inline)
        .overlay {
            if busy {
                ProgressView()
                    .padding(24)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .alert(L.t("msg_restore_backup"), isPresented: Binding(
            get: { confirmRestore != nil || confirmRemote != nil },
            set: { if !$0 { confirmRestore = nil; confirmRemote = nil } }
        )) {
            Button(L.t("btn_cancel"), role: .cancel) { confirmRestore = nil; confirmRemote = nil }
            Button(L.t("btn_ok"), role: .destructive) {
                if let url = confirmRestore { restore(from: url) }
                if let entry = confirmRemote { download(entry) }
                confirmRestore = nil
                confirmRemote = nil
            }
        }
        .alert(message ?? "", isPresented: Binding(
            get: { message != nil },
            set: { if !$0 { message = nil } }
        )) {
            Button(L.t("btn_ok")) { message = nil }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.zip, .data]) { result in
            switch result {
            case .success(let url):
                restore(from: url)
            case .failure(let error):
                message = error.localizedDescription
            }
        }
        .task {
            loadLocal()
            if dropbox.connected { refreshRemote() }
        }
    }

    // MARK: - Actions

    private func createBackup() {
        let data = BackupService.makeArchive()
        let url = backupsDirectory().appendingPathComponent(BackupService.suggestedFileName())
        do {
            try data.write(to: url, options: .atomic)
            lastExport = url
            loadLocal()
            message = L.t("msg_backup_created")
            if dropbox.connected, Settings.shared.autobackup {
                Task {
                    try? await dropbox.upload(data, name: "backup_\(Int(Date().timeIntervalSince1970 * 1000)).zip")
                    refreshRemote()
                }
            }
        } catch {
            message = error.localizedDescription
        }
    }

    private func restore(from url: URL) {
        busy = true
        Task {
            defer { busy = false }
            do {
                let needsScope = url.startAccessingSecurityScopedResource()
                defer { if needsScope { url.stopAccessingSecurityScopedResource() } }
                let data = try Data(contentsOf: url)
                try BackupService.restore(from: data)
                model.changed()
                message = L.t("msg_restore_backup_success")
            } catch {
                message = L.t("msg_restore_backup_failed")
            }
            loadLocal()
        }
    }

    private func uploadToDropbox() {
        busy = true
        Task {
            defer { busy = false }
            do {
                let data = BackupService.makeArchive()
                try await dropbox.upload(data, name: "backup_\(Int(Date().timeIntervalSince1970 * 1000)).zip")
                remoteBackups = try await dropbox.listBackups()
                message = L.t("msg_backup_created")
            } catch {
                message = error.localizedDescription
            }
        }
    }

    private func refreshRemote() {
        busy = true
        Task {
            defer { busy = false }
            do {
                remoteBackups = try await dropbox.listBackups()
            } catch {
                message = error.localizedDescription
            }
        }
    }

    private func download(_ entry: DropboxClient.BackupEntry) {
        busy = true
        Task {
            defer { busy = false }
            do {
                let data = try await dropbox.download(entry.name)
                try BackupService.restore(from: data)
                model.changed()
                message = L.t("msg_restore_backup_success")
            } catch {
                message = L.t("msg_restore_backup_failed")
            }
        }
    }

    private func deleteRemote(_ entry: DropboxClient.BackupEntry) {
        Task {
            do {
                try await dropbox.delete(entry.name)
                remoteBackups = try await dropbox.listBackups()
            } catch {
                message = error.localizedDescription
            }
        }
    }

    // MARK: - Files

    private func backupsDirectory() -> URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let directory = documents.appendingPathComponent("backups", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func loadLocal() {
        let directory = backupsDirectory()
        let urls = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        localBackups = urls.sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    private func fileSize(_ url: URL) -> String? {
        guard let values = try? url.resourceValues(forKeys: [.fileSizeKey]),
              let size = values.fileSize else { return nil }
        let formatter = ByteCountFormatter()
        return formatter.string(fromByteCount: Int64(size))
    }
}
