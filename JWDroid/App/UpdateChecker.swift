import Foundation
import UIKit

/// One record from update.json in the repository root.
struct AppUpdate: Identifiable {
    let id = UUID()
    let version: String
    let notes: String
    let url: URL?
}

/// Version check without push notifications: reads a small JSON file from GitHub.
/// Free Apple IDs cannot receive push, so the app asks the file itself.
@MainActor
final class UpdateChecker: ObservableObject {
    static let shared = UpdateChecker()

    @Published private(set) var available: AppUpdate?
    @Published var manualMessage: String?

    private let feed = URL(string: "https://raw.githubusercontent.com/PeVitamin/jwdroid-ios/main/update.json")!
    private let seenKey = "update_seen_version"
    private let lastCheckKey = "update_last_check"
    private var running = false

    var currentVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "0"
    }

    /// Quiet check at start: at most once in six hours, one alert per version.
    func checkOnLaunch() async {
        let last = UserDefaults.standard.object(forKey: lastCheckKey) as? Date ?? .distantPast
        guard Date().timeIntervalSince(last) > 6 * 60 * 60 else { return }
        await perform(manual: false)
    }

    func manualCheck() async {
        await perform(manual: true)
    }

    func dismiss() {
        if let version = available?.version {
            UserDefaults.standard.set(version, forKey: seenKey)
        }
        available = nil
    }

    func openDownloadPage(_ update: AppUpdate) {
        if let url = update.url {
            UIApplication.shared.open(url)
        }
        dismiss()
    }

    // MARK: - Private

    private func perform(manual: Bool) async {
        guard !running else { return }
        running = true
        defer { running = false }

        UserDefaults.standard.set(Date(), forKey: lastCheckKey)

        guard let update = await fetch() else {
            if manual { manualMessage = L.t("update_check_failed") }
            return
        }

        guard isNewer(update.version, than: currentVersion) else {
            if manual { manualMessage = L.t("update_current") }
            return
        }

        if !manual, UserDefaults.standard.string(forKey: seenKey) == update.version {
            return
        }
        available = update
    }

    private func fetch() async -> AppUpdate? {
        var request = URLRequest(url: feed)
        request.timeoutInterval = 10
        request.cachePolicy = .reloadIgnoringLocalCacheData

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let version = object["version"] as? String, !version.isEmpty else {
                return nil
            }
            let notes = object["notes"] as? String ?? ""
            let link = object["url"] as? String ?? "https://github.com/PeVitamin/jwdroid-ios/actions"
            return AppUpdate(version: version, notes: notes, url: URL(string: link))
        } catch {
            return nil
        }
    }

    private func isNewer(_ remote: String, than local: String) -> Bool {
        let remoteParts = remote.split(separator: ".").map { Int($0) ?? 0 }
        let localParts = local.split(separator: ".").map { Int($0) ?? 0 }
        for index in 0..<max(remoteParts.count, localParts.count) {
            let a = index < remoteParts.count ? remoteParts[index] : 0
            let b = index < localParts.count ? localParts[index] : 0
            if a != b { return a > b }
        }
        return false
    }
}
