import CoreData
import UIKit

/// Whether iCloud sync has finished with the household database (pure rules, unit-tested).
struct SyncActivity {
    /// How long the database has to stay quiet before it counts as finished. Core Data writes its
    /// own bookkeeping just before it announces a sync and just after it ends, so "nothing in
    /// progress" isn't enough on its own.
    static let quietTime: TimeInterval = 3

    private(set) var inProgress: Set<UUID> = []
    private(set) var lastActivity: Date

    init(now: Date = Date()) { lastActivity = now }

    /// A sync started (`ended` false) or finished.
    mutating func sync(_ id: UUID, ended: Bool, now: Date = Date()) {
        if ended { inProgress.remove(id) } else { inProgress.insert(id) }
        lastActivity = now
    }

    /// Something else touched the database, or the app just left the screen.
    mutating func touched(now: Date = Date()) { lastActivity = now }

    func isSettled(now: Date = Date()) -> Bool {
        inProgress.isEmpty && now.timeIntervalSince(lastActivity) >= Self.quietTime
    }
}

/// Asks iOS for time to finish database work when the app is off screen.
///
/// The household database is in the App Group folder (the Share extension uses it too), and iOS
/// kills an app that's suspended while holding a lock on a file there (0xDEAD10CC). iCloud sync
/// writes whenever it likes, so the app stays awake until sync settles, both when it leaves the
/// screen and when an iCloud push wakes it in the background.
@MainActor
final class BackgroundTime {
    private var activity = SyncActivity()
    private var task: UIBackgroundTaskIdentifier = .invalid
    private var waiting: Task<Void, Never>?
    private var observers: [NSObjectProtocol] = []

    /// Starts watching. Lives as long as the app.
    func start(persistence: Persistence) {
        guard observers.isEmpty, persistence.usesCloudKit else { return }
        let center = NotificationCenter.default
        observers = [
            center.addObserver(
                forName: NSPersistentCloudKitContainer.eventChangedNotification, object: persistence.container, queue: .main
            ) { [weak self] note in
                guard let event = note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                        as? NSPersistentCloudKitContainer.Event else { return }
                let id = event.identifier
                let ended = event.endDate != nil
                MainActor.assumeIsolated {
                    self?.activity.sync(id, ended: ended)
                    self?.holdIfInBackground()
                }
            },
            center.addObserver(
                forName: .NSPersistentStoreRemoteChange, object: persistence.container.persistentStoreCoordinator, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.activity.touched()
                    self?.holdIfInBackground()
                }
            },
            center.addObserver(
                forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.activity.touched()
                    self?.hold()
                }
            },
            center.addObserver(
                forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.release() }
            },
        ]
    }

    private func holdIfInBackground() {
        if UIApplication.shared.applicationState == .background { hold() }
    }

    private func hold() {
        guard task == .invalid else { return }
        task = UIApplication.shared.beginBackgroundTask(withName: "Finish iCloud sync") { [weak self] in
            self?.release() // out of time: iOS kills the app if this isn't ended
        }
        guard task != .invalid else { return }
        waiting = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                guard let self, !Task.isCancelled else { return }
                if self.activity.isSettled() { self.release() }
            }
        }
    }

    private func release() {
        waiting?.cancel()
        waiting = nil
        guard task != .invalid else { return }
        UIApplication.shared.endBackgroundTask(task)
        task = .invalid
    }
}
