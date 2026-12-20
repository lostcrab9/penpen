import ActivityKit
import Foundation

enum LiveActivityStartError: Error, LocalizedError {
    case disabledBySystem
    case requestFailed(String)

    var errorDescription: String? {
        switch self {
        case .disabledBySystem:
            return "请在系统「设置 → 喷喷 → 实时活动」中允许实时活动，才能原地后台录音。"
        case .requestFailed(let reason):
            return "无法启动灵动岛实时活动：\(reason)"
        }
    }
}

@MainActor
final class LiveActivityManager {
    private var currentActivityID: String?
    private var dismissTask: Task<Void, Never>?
    private var lastLiveUpdateAt: Date = .distantPast
    private var startedAt: Date = Date()

    func start(sessionID: String, modeLabel: String, required: Bool) throws {
        dismissTask?.cancel()
        dismissTask = nil

        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            if required {
                throw LiveActivityStartError.disabledBySystem
            }
            return
        }

        let staleIDs = Activity<PenPenActivityAttributes>.activities.map(\.id)
        if !staleIDs.isEmpty {
            Task.detached {
                await Self.endActivities(ids: staleIDs, content: nil)
            }
        }

        let now = Date()
        startedAt = now
        lastLiveUpdateAt = now

        let attributes = PenPenActivityAttributes(sessionID: sessionID)
        let state = PenPenActivityAttributes.ContentState(
            phase: .recording,
            modeLabel: modeLabel,
            statusText: "正在听…",
            previewText: "",
            startedAt: now
        )
        let content = ActivityContent(state: state, staleDate: now.addingTimeInterval(600))
        do {
            let created = try Activity.request(attributes: attributes, content: content, pushType: nil)
            currentActivityID = created.id
        } catch {
            if required {
                throw LiveActivityStartError.requestFailed(error.localizedDescription)
            }
        }
    }

    func update(
        phase: PenPenActivityAttributes.Phase,
        modeLabel: String,
        statusText: String,
        previewText: String,
        throttled: Bool = false
    ) {
        guard let targetID = currentActivityID ?? Activity<PenPenActivityAttributes>.activities.first?.id else {
            return
        }
        currentActivityID = targetID

        let now = Date()
        if throttled && now.timeIntervalSince(lastLiveUpdateAt) < 0.45 {
            return
        }
        lastLiveUpdateAt = now

        let clipped = clipPreview(previewText)
        let state = PenPenActivityAttributes.ContentState(
            phase: phase,
            modeLabel: modeLabel,
            statusText: statusText,
            previewText: clipped,
            startedAt: startedAt
        )
        let content = ActivityContent(state: state, staleDate: now.addingTimeInterval(300))
        Task.detached {
            await Self.updateActivity(id: targetID, content: content)
        }
    }

    func finish(
        phase: PenPenActivityAttributes.Phase,
        modeLabel: String,
        statusText: String,
        previewText: String,
        dismissAfterSeconds: Double = 3.5
    ) {
        dismissTask?.cancel()
        guard let targetID = currentActivityID ?? Activity<PenPenActivityAttributes>.activities.first?.id else {
            return
        }
        currentActivityID = nil

        let clipped = clipPreview(previewText)
        let state = PenPenActivityAttributes.ContentState(
            phase: phase,
            modeLabel: modeLabel,
            statusText: statusText,
            previewText: clipped,
            startedAt: startedAt
        )
        let content = ActivityContent(state: state, staleDate: nil)

        if dismissAfterSeconds <= 0 {
            Task.detached {
                await Self.endActivities(ids: [targetID], content: content)
            }
            return
        }

        dismissTask = Task.detached {
            await Self.updateActivity(id: targetID, content: content)
            try? await Task.sleep(for: .seconds(dismissAfterSeconds))
            await Self.endActivities(ids: [targetID], content: content)
        }
    }

    func dismissImmediately() {
        dismissTask?.cancel()
        dismissTask = nil
        let ids = Activity<PenPenActivityAttributes>.activities.map(\.id)
        currentActivityID = nil
        if !ids.isEmpty {
            Task.detached {
                await Self.endActivities(ids: ids, content: nil)
            }
        }
    }

    private nonisolated static func updateActivity(
        id: String,
        content: ActivityContent<PenPenActivityAttributes.ContentState>
    ) async {
        guard let activity = Activity<PenPenActivityAttributes>.activities.first(where: { $0.id == id }) else {
            return
        }
        await activity.update(content)
    }

    private nonisolated static func endActivities(
        ids: [String],
        content: ActivityContent<PenPenActivityAttributes.ContentState>?
    ) async {
        let idSet = Set(ids)
        for activity in Activity<PenPenActivityAttributes>.activities where idSet.contains(activity.id) {
            await activity.end(content, dismissalPolicy: .immediate)
        }
    }

    private func clipPreview(_ text: String) -> String {
        let single = text
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard single.count > 72 else { return single }
        return "…" + String(single.suffix(71))
    }
}
