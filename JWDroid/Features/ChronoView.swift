import SwiftUI

struct ChronoView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @AppStorage("chronoStartTime") private var startTime: Double = 0
    @AppStorage("chronoAccum") private var accumulated: Double = 0
    @AppStorage("chronoPausedAt") private var pausedAt: Double = 0
    @AppStorage("chronoMinutes") private var manualMinutes: Int = 0
    @AppStorage("chronoPublications") private var publications: Int = 0
    @AppStorage("chronoVideos") private var videos: Int = 0
    @AppStorage("chronoReturns") private var returns: Int = 0
    @AppStorage("chronoCalcAuto") private var calcAuto: Bool = true

    @State private var createdSession: Int64?

    private var running: Bool { startTime > 0 }
    private var paused: Bool { pausedAt > 0 }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                timerCard
                controls
                countersCard
            }
            .padding(16)
        }
        .background(Palette.background)
        .navigationTitle(L.t("title_chrono"))
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $createdSession) { id in
            SessionEditorView(sessionId: id)
        }
    }

    private var timerCard: some View {
        VStack(spacing: 8) {
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                Text(formattedTime)
                    .font(.system(size: 56, weight: .light, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Palette.textPrimary)
            }

            if running, let start = startDate {
                Text(L.f("lbl_chrono_started_time", start.formatted(date: .omitted, time: .shortened)))
                    .font(.caption)
                    .foregroundStyle(Palette.textSecondary)
            } else {
                Text(L.t("lbl_chrono_stopped"))
                    .font(.caption)
                    .foregroundStyle(Palette.textSecondary)
            }

            HStack(spacing: 18) {
                Button {
                    manualMinutes = max(0, manualMinutes - 1)
                } label: {
                    Image(systemName: "minus.circle.fill").font(.title2)
                }
                .disabled(!running)
                .foregroundStyle(running ? Palette.accent : Palette.textSecondary)

                Text("\(displayMinutes / 60) ч \(displayMinutes % 60) мин")
                    .font(.caption2)
                    .foregroundStyle(Palette.textSecondary)

                Button {
                    manualMinutes += 1
                } label: {
                    Image(systemName: "plus.circle.fill").font(.title2)
                }
                .disabled(!running)
                .foregroundStyle(running ? Palette.accent : Palette.textSecondary)
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .background(Palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: Style.corner, style: .continuous))
    }

    private var controls: some View {
        HStack(spacing: 12) {
            if !running {
                Button {
                    start()
                } label: {
                    Label(L.t("btn_chrono_start"), systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            } else {
                Button {
                    paused ? resume() : pause()
                } label: {
                    Label(paused ? L.t("btn_chrono_resume") : L.t("btn_chrono_pause"),
                          systemImage: paused ? "play.fill" : "pause.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button {
                    finish()
                } label: {
                    Label(L.t("btn_chrono_finish"), systemImage: "checkmark")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private var countersCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Toggle(L.t("chk_visit_calc_auto"), isOn: $calcAuto)
                .font(.subheadline)

            counterRow(title: L.t("lbl_publications"), value: $publications, auto: auto.publications)
            counterRow(title: L.t("lbl_videos"), value: $videos, auto: auto.videos)
            counterRow(title: L.t("lbl_returns"), value: $returns, auto: auto.returns)
        }
        .padding(16)
        .background(Palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: Style.corner, style: .continuous))
    }

    private func counterRow(title: String, value: Binding<Int>, auto: Int) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(Palette.textPrimary)
            Spacer()
            if calcAuto && running {
                Text("+\(auto)")
                    .font(.caption)
                    .foregroundStyle(Palette.textSecondary)
            }
            Button {
                value.wrappedValue = max(0, value.wrappedValue - 1)
            } label: {
                Image(systemName: "minus.circle")
            }
            .buttonStyle(.plain)
            .foregroundStyle(running ? Palette.accent : Palette.textSecondary)

            Text(String(value.wrappedValue))
                .frame(minWidth: 26)
                .monospacedDigit()

            Button {
                value.wrappedValue += 1
            } label: {
                Image(systemName: "plus.circle")
            }
            .buttonStyle(.plain)
            .foregroundStyle(running ? Palette.accent : Palette.textSecondary)
        }
        .disabled(!running)
    }

    // MARK: - Timer

    private var startDate: Date? {
        guard startTime > 0 else { return nil }
        return Date(timeIntervalSince1970: startTime)
    }

    private var elapsedSeconds: Double {
        guard running else { return 0 }
        if paused { return accumulated }
        return accumulated + Date().timeIntervalSince1970 - (pausedAt > 0 ? pausedAt : startTime)
    }

    private var displayMinutes: Int {
        Int(elapsedSeconds / 60) + manualMinutes
    }

    private var formattedTime: String {
        let minutes = displayMinutes
        return String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    private var auto: (publications: Int, videos: Int, returns: Int) {
        guard running, calcAuto, let startDate else { return (0, 0, 0) }
        return Store.shared.autoCounts(since: startDate)
    }

    private func start() {
        let now = Date().timeIntervalSince1970
        startTime = now
        accumulated = 0
        pausedAt = 0
        manualMinutes = 0
        publications = 0
        videos = 0
        returns = 0
    }

    private func pause() {
        guard running, !paused else { return }
        pausedAt = Date().timeIntervalSince1970
    }

    private func resume() {
        guard running, paused else { return }
        accumulated += Date().timeIntervalSince1970 - pausedAt
        pausedAt = 0
    }

    private func finish() {
        guard let startDate else { return }
        let totals = auto
        let minutes = displayMinutes
        Store.shared.saveSession(
            id: nil,
            date: startDate,
            desc: "",
            minutes: minutes,
            magazines: 0,
            brochures: 0,
            books: 0,
            returns: returns + (calcAuto ? totals.returns : 0),
            tracts: 0,
            publications: publications + (calcAuto ? totals.publications : 0),
            videos: videos + (calcAuto ? totals.videos : 0)
        )
        let id = DB.shared.lastInsertId

        startTime = 0
        accumulated = 0
        pausedAt = 0
        manualMinutes = 0
        publications = 0
        videos = 0
        returns = 0

        model.changed()
        if id > 0 {
            createdSession = id
        } else {
            dismiss()
        }
    }
}
