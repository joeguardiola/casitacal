import SwiftUI

struct CasitaCalApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var persistence: Persistence
    @State private var members: MemberStore
    @State private var chores: ChoreStore
    @State private var auth: GoogleAuth
    @State private var events: EventStore
    @State private var weather = WeatherStore()
    @State private var photos = PhotoLibrary()
    @State private var kiosk = KioskController()
    @State private var reminders = RemindersStore()
    @State private var daily = DailyInfoStore()
    @State private var backgroundTime: BackgroundTime
    @State private var returning = ReturnFromBackground()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let persistence = Persistence.shared
        _persistence = State(initialValue: persistence)
        _members = State(initialValue: MemberStore(persistence: persistence))
        _chores = State(initialValue: ChoreStore(persistence: persistence))
        let auth = GoogleAuth()
        _auth = State(initialValue: auth)
        _events = State(initialValue: EventStore(auth: auth))
        // From launch, not from a view: iCloud can start the app in the background with no window.
        let backgroundTime = BackgroundTime()
        backgroundTime.start(persistence: persistence)
        _backgroundTime = State(initialValue: backgroundTime)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(\.managedObjectContext, persistence.context)
                .environment(persistence)
                .environment(chores)
                .environment(members)
                .environment(auth)
                .environment(events)
                .environment(weather)
                .environment(photos)
                .environment(kiosk)
                .environment(reminders)
                .environment(daily)
                .onOpenURL { auth.handle(url: $0) }
                .task { MealPlan.tagExistingSides(persistence: persistence) }
                .task { await HouseholdMerge.repairOnce(persistence: persistence) }
                .task {
                    await auth.restore()
                    await events.loadCalendars()
                }
                .task { await weather.keepFresh() }
                .task {
                    // Kitchen-display behaviour (idle slideshow, night dimming, no auto-lock) is iPad-only.
                    guard UIDevice.current.userInterfaceIdiom == .pad else { return }
                    UIApplication.shared.isIdleTimerDisabled = true
                    await kiosk.start()
                }
                // Coming back to the app is activity: without this, the slideshow or night clock
                // covered the screen right away because the last touch was before it went away.
                // Only a real return from the background counts: a notification banner or Control Center
                // can make the app briefly inactive with nobody touching it.
                .onChange(of: scenePhase) { old, phase in
                    guard UIDevice.current.userInterfaceIdiom == .pad else { return }
                    if returning.changed(from: old, to: phase) { kiosk.registerInteraction() }
                }
        }
    }
}
