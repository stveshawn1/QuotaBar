import AppKit
import Combine
import Foundation

@MainActor
final class HUDStore: ObservableObject {
    @Published private(set) var providers: [ProviderQuota] = []
    @Published private(set) var tasks: [AgentTask] = []
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var isManualRefreshing: Bool = false
    @Published private(set) var justRefreshed: Bool = false
    @Published var tick: Date = Date()

    // Separate floating layer state for active tasks popover (never resizes main HUD)
    @Published var activePopoverProviderID: String? = nil {
        didSet {
            if oldValue != activePopoverProviderID {
                onPopoverStateChanged?(activePopoverProviderID)
            }
        }
    }
    var lastHoverMouseLocation: NSPoint = .zero
    private var hoverCloseWork: DispatchWorkItem?

    // Companion Pet state (optional & toggleable)
    @Published private(set) var availablePets: [PetDescriptor] = []
    @Published private(set) var activePetAtlas: PetSpriteAtlas?
    @Published var isPetHovered: Bool = false
    @Published private(set) var isPetCelebrating: Bool = false

    @Published var petEnabled: Bool {
        didSet {
            UserDefaults.standard.set(petEnabled, forKey: Keys.petEnabled)
            onLayoutChanged?()
        }
    }

    @Published var selectedPetID: String {
        didSet {
            UserDefaults.standard.set(selectedPetID, forKey: Keys.selectedPetID)
            loadSelectedPetAtlas()
        }
    }

    /// Optional CodexBar shortcut toggle. When OFF, QuotaBar runs 100% standalone.
    @Published var useCodexBarShortcut: Bool {
        didSet {
            UserDefaults.standard.set(useCodexBarShortcut, forKey: Keys.useCodexBarShortcut)
            refreshQuotasAsync(forceDirectCLI: !useCodexBarShortcut)
        }
    }

    @Published var layoutMode: HUDLayoutMode {
        didSet {
            UserDefaults.standard.set(layoutMode.rawValue, forKey: Keys.layoutMode)
            closeTaskPopover()
            onLayoutChanged?()
        }
    }

    @Published var opacityPreset: HUDOpacityPreset {
        didSet {
            UserDefaults.standard.set(opacityPreset.rawValue, forKey: Keys.opacityPreset)
            onAppearanceChanged?()
        }
    }

    @Published var floatAboveFullScreen: Bool {
        didSet {
            UserDefaults.standard.set(floatAboveFullScreen, forKey: Keys.floatAboveFullScreen)
            onAppearanceChanged?()
        }
    }

    @Published var launchAtLogin: Bool = false

    var onLayoutChanged: (() -> Void)?
    var onAppearanceChanged: (() -> Void)?
    var onPopoverStateChanged: ((String?) -> Void)?

    // Standalone Direct Quota Providers
    private let directCodexQuota = DirectCodexQuotaProvider()
    private let directAgyQuota = DirectAntigravityQuotaProvider()
    // Optional CodexBar Shortcut Provider
    private let codexBarShortcut = CodexBarSnapshotProvider()
    // Standalone Direct Task Monitors (reads native read/unread states every 1.5s)
    private let taskSources: [TaskDataSource] = [
        DirectAntigravityTaskProvider(),
        DirectCodexTaskProvider()
    ]

    /// Tracks manual "Mark as Read" overrides keyed by task ID -> timestamp dismissed.
    /// Automatically re-arms if the conversation receives a newer update later.
    private var manuallyDismissedUnreadAt: [String: Date] = [:]
    private var previouslyRunningTaskIDs: Set<String> = []
    private var hasCompletedInitialTaskScan = false

    private var taskPollTimer: Timer?
    private var quotaPollTimer: Timer?
    private var countdownTimer: Timer?
    private var celebrateResetWork: DispatchWorkItem?
    private var isFetchingQuotas = false
    private var isFetchingTasks = false

    private enum Keys {
        static let layoutMode = "QuotaBar.layoutMode"
        static let opacityPreset = "QuotaBar.opacityPreset"
        static let floatAboveFullScreen = "QuotaBar.floatAboveFullScreen"
        static let petEnabled = "QuotaBar.petEnabled"
        static let selectedPetID = "QuotaBar.selectedPetID"
        static let useCodexBarShortcut = "QuotaBar.useCodexBarShortcut"
    }

    private static let launchAgentLabel = "com.quotabar.app"
    private static var launchAgentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(launchAgentLabel).plist")
    }

    init() {
        let savedLayout = UserDefaults.standard.string(forKey: Keys.layoutMode)
            .flatMap(HUDLayoutMode.init(rawValue:)) ?? .pill
        self.layoutMode = savedLayout

        let savedOpacity = UserDefaults.standard.object(forKey: Keys.opacityPreset) as? Double
        self.opacityPreset = savedOpacity.flatMap(HUDOpacityPreset.init(rawValue:)) ?? .balanced

        self.floatAboveFullScreen = UserDefaults.standard.object(forKey: Keys.floatAboveFullScreen) as? Bool ?? true
        self.petEnabled = UserDefaults.standard.object(forKey: Keys.petEnabled) as? Bool ?? true
        self.useCodexBarShortcut = UserDefaults.standard.object(forKey: Keys.useCodexBarShortcut) as? Bool ?? true
        self.selectedPetID = UserDefaults.standard.string(forKey: Keys.selectedPetID) ?? ""
        self.launchAtLogin = FileManager.default.fileExists(atPath: Self.launchAgentURL.path)

        discoverAndLoadPets()
        refreshTasksAsync()
        refreshQuotasAsync(forceDirectCLI: true)
        startTimers()
    }

    /// Demo-only initializer for deterministic SwiftUI previews and sanitized documentation screenshots.
    init(
        demoProviders: [ProviderQuota],
        demoTasks: [AgentTask],
        layoutMode: HUDLayoutMode,
        activePopoverProviderID: String? = nil,
        petEnabled: Bool = false
    ) {
        self.layoutMode = layoutMode
        self.opacityPreset = .solid
        self.floatAboveFullScreen = true
        self.petEnabled = petEnabled
        self.useCodexBarShortcut = true
        self.selectedPetID = ""
        self.launchAtLogin = false
        self.providers = demoProviders
        self.tasks = demoTasks
        self.lastUpdated = Date().addingTimeInterval(-35)
        self.activePopoverProviderID = activePopoverProviderID
    }

    // MARK: - Computed Summaries

    var isCodexBarDetected: Bool {
        codexBarShortcut.isAvailable()
    }

    var activeTasks: [AgentTask] {
        tasks.filter { $0.status == .running || $0.status == .completedUnread }
    }

    func activeTasks(for providerID: String?) -> [AgentTask] {
        guard let providerID, providerID != "all" else {
            return activeTasks
        }
        return activeTasks.filter { $0.providerID == providerID }
    }

    var totalRunningTasks: Int {
        tasks.filter { $0.status == .running }.count
    }

    var totalUnreadTasks: Int {
        tasks.filter { $0.status == .completedUnread }.count
    }

    var lowestQuotaPercent: Double {
        providers.map(\.criticalPercentLeft).min() ?? 100
    }

    var activeDataSourceLabel: String {
        if useCodexBarShortcut && isCodexBarDetected {
            return "Direct + CodexBar"
        }
        return "Direct"
    }

    // MARK: - Hover Popover Layer Control

    func hoverTaskTrigger(providerID: String, hovering: Bool) {
        if hovering {
            hoverCloseWork?.cancel()
            lastHoverMouseLocation = NSEvent.mouseLocation
            if !activeTasks(for: providerID).isEmpty {
                if activePopoverProviderID == providerID {
                    onPopoverStateChanged?(providerID)
                } else {
                    activePopoverProviderID = providerID
                }
            }
        } else {
            scheduleHoverClose()
        }
    }

    func hoverTaskPopover(hovering: Bool) {
        if hovering {
            hoverCloseWork?.cancel()
        } else {
            scheduleHoverClose()
        }
    }

    func closeTaskPopover() {
        hoverCloseWork?.cancel()
        activePopoverProviderID = nil
    }

    private func scheduleHoverClose() {
        hoverCloseWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                self?.activePopoverProviderID = nil
            }
        }
        hoverCloseWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30, execute: work)
    }

    func markTaskRead(_ task: AgentTask) {
        manuallyDismissedUnreadAt[task.id] = task.updatedAt
        if let idx = tasks.firstIndex(where: { $0.id == task.id }), tasks[idx].status == .completedUnread {
            tasks[idx].status = .idle
        }
        rebuildProviderBadgesAndResize()
        if let current = activePopoverProviderID, activeTasks(for: current).isEmpty {
            closeTaskPopover()
        } else if let current = activePopoverProviderID {
            onPopoverStateChanged?(current)
        }
    }

    func markAllTasksRead(for providerID: String? = nil) {
        for i in tasks.indices where tasks[i].status == .completedUnread {
            if providerID == nil || providerID == "all" || tasks[i].providerID == providerID {
                manuallyDismissedUnreadAt[tasks[i].id] = tasks[i].updatedAt
                tasks[i].status = .idle
            }
        }
        rebuildProviderBadgesAndResize()
        if let current = activePopoverProviderID, activeTasks(for: current).isEmpty {
            closeTaskPopover()
        } else if let current = activePopoverProviderID {
            onPopoverStateChanged?(current)
        }
    }

    // MARK: - Pet State & Interaction

    var petAnimationState: PetAnimationState {
        if isPetCelebrating { return .jumping }
        if isPetHovered { return .waving }
        if isManualRefreshing || totalRunningTasks > 0 { return .running }
        if !providers.isEmpty && lowestQuotaPercent < 15 { return .failed }
        if totalUnreadTasks > 0 { return .review }
        return .idle
    }

    var petStatusDescription: String {
        let petName = activePetAtlas?.descriptor.displayName ?? "Companion"
        if isPetCelebrating { return "\(petName) is celebrating!" }
        if isManualRefreshing { return "\(petName) is refreshing quotas…" }
        if totalRunningTasks > 0 { return "\(petName) is watching \(totalRunningTasks) running task(s)" }
        if totalUnreadTasks > 0 { return "\(petName): \(totalUnreadTasks) completed unread task(s)" }
        if !providers.isEmpty && lowestQuotaPercent < 15 {
            return "\(petName) alert: quota below 15%"
        }
        return "\(petName) idle · Click to pet"
    }

    func petClicked() {
        celebrateBriefly()
    }

    private func celebrateBriefly() {
        celebrateResetWork?.cancel()
        isPetCelebrating = true
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                self?.isPetCelebrating = false
            }
        }
        celebrateResetWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.15, execute: work)
    }

    func discoverAndLoadPets() {
        availablePets = PetDiscovery.discoverInstalledPets()
        if selectedPetID.isEmpty, let first = availablePets.first {
            selectedPetID = first.id
        } else {
            loadSelectedPetAtlas()
        }
    }

    private func loadSelectedPetAtlas() {
        let target = availablePets.first(where: { $0.id == selectedPetID }) ?? availablePets.first
        activePetAtlas = target.flatMap { PetSpriteAtlas(descriptor: $0) }
    }

    // MARK: - Layout & Refresh

    func toggleLayoutMode() {
        layoutMode = (layoutMode == .pill) ? .card : .pill
    }

    func triggerManualRefresh() {
        guard !isManualRefreshing else { return }
        isManualRefreshing = true
        justRefreshed = false
        directAgyQuota.invalidateCache()

        refreshTasksAsync()
        refreshQuotasAsync(forceDirectCLI: true) { [weak self] in
            self?.isManualRefreshing = false
            self?.justRefreshed = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                self?.justRefreshed = false
            }
        }
    }

    /// Fast 1.5-second local SQLite + native read-state sync so read/unread dots match host apps immediately.
    private func refreshTasksAsync() {
        guard !isFetchingTasks else { return }
        isFetchingTasks = true
        let sources = taskSources

        DispatchQueue.global(qos: .utility).async { [weak self] in
            var rawTasks: [AgentTask] = []
            for s in sources {
                rawTasks.append(contentsOf: s.fetchTasks(limit: 12))
            }
            DispatchQueue.main.async {
                guard let self else { return }
                self.applyTasks(rawTasks)
                self.isFetchingTasks = false
            }
        }
    }

    private func applyTasks(_ rawTasks: [AgentTask]) {
        // Trigger a brief pet celebration when a previously running task finishes while still unread.
        let currentRunningIDs = Set(rawTasks.filter { $0.status == .running }.map(\.id))
        let currentUnreadIDs = Set(rawTasks.filter { $0.status == .completedUnread }.map(\.id))
        if hasCompletedInitialTaskScan {
            let newlyFinishedAndUnread = previouslyRunningTaskIDs.subtracting(currentRunningIDs).intersection(currentUnreadIDs)
            if !newlyFinishedAndUnread.isEmpty && petEnabled {
                celebrateBriefly()
            }
        }
        hasCompletedInitialTaskScan = true
        previouslyRunningTaskIDs = currentRunningIDs

        // Apply manual dismiss overrides; clear override if the task started running again or updated later.
        let processed: [AgentTask] = rawTasks.map { task in
            var copy = task
            if copy.status == .running {
                manuallyDismissedUnreadAt.removeValue(forKey: copy.id)
            } else if copy.status == .completedUnread,
                      let dismissedAt = manuallyDismissedUnreadAt[copy.id],
                      copy.updatedAt <= dismissedAt {
                copy.status = .idle
            } else if copy.status == .idle {
                manuallyDismissedUnreadAt.removeValue(forKey: copy.id)
            }
            return copy
        }.sorted { lhs, rhs in
            if lhs.status != rhs.status { return lhs.status < rhs.status }
            return lhs.updatedAt > rhs.updatedAt
        }

        if processed != tasks {
            tasks = processed
            rebuildProviderBadgesAndResize()
            if let current = activePopoverProviderID {
                if activeTasks(for: current).isEmpty {
                    closeTaskPopover()
                } else {
                    onPopoverStateChanged?(current)
                }
            }
        }
    }

    private func refreshQuotasAsync(forceDirectCLI: Bool, completion: (() -> Void)? = nil) {
        if isFetchingQuotas && !forceDirectCLI {
            completion?()
            return
        }
        isFetchingQuotas = true

        let useShortcut = useCodexBarShortcut
        let directCodex = directCodexQuota
        let directAgy = directAgyQuota
        let shortcut = codexBarShortcut

        DispatchQueue.global(qos: .utility).async { [weak self] in
            var merged: [String: ProviderQuota] = [:]
            for item in directCodex.fetchQuotas() {
                merged[item.id] = item
            }
            for item in directAgy.fetchQuotas() {
                merged[item.id] = item
            }

            if useShortcut {
                for cbItem in shortcut.fetchQuotas() {
                    if let existing = merged[cbItem.id] {
                        let existingTime = existing.updatedAt ?? .distantPast
                        let cbTime = cbItem.updatedAt ?? .distantPast
                        if cbTime > existingTime {
                            merged[cbItem.id] = cbItem
                        } else if existing.costSummary == nil, cbItem.costSummary != nil {
                            merged[cbItem.id] = ProviderQuota(
                                id: existing.id,
                                displayName: existing.displayName,
                                shortName: existing.shortName,
                                accentHex: existing.accentHex,
                                shortWindow: existing.shortWindow,
                                longWindow: existing.longWindow,
                                costSummary: cbItem.costSummary,
                                updatedAt: existing.updatedAt,
                                sourceKind: existing.sourceKind,
                                taskBadge: existing.taskBadge
                            )
                        }
                    } else {
                        merged[cbItem.id] = cbItem
                    }
                }
            }

            DispatchQueue.main.async {
                guard let self else { return }
                self.applyQuotas(merged)
                self.isFetchingQuotas = false
                completion?()
            }
        }
    }

    private func applyQuotas(_ quotasByID: [String: ProviderQuota]) {
        var updated = quotasByID
        for id in updated.keys {
            let pTasks = tasks.filter { $0.providerID == id }
            updated[id]?.taskBadge = AgentTaskBadge(
                runningCount: pTasks.filter { $0.status == .running }.count,
                unreadCompletedCount: pTasks.filter { $0.status == .completedUnread }.count
            )
        }

        let ordered = updated.values.sorted { lhs, rhs in
            let lOrder = ProviderRegistry.metadata(for: lhs.id).sortOrder
            let rOrder = ProviderRegistry.metadata(for: rhs.id).sortOrder
            if lOrder != rOrder { return lOrder < rOrder }
            return lhs.displayName < rhs.displayName
        }

        if ordered != providers {
            providers = ordered
            onLayoutChanged?()
        }
        lastUpdated = ordered.compactMap(\.updatedAt).max() ?? Date()
    }

    private func rebuildProviderBadgesAndResize() {
        let updated = providers.map { item -> ProviderQuota in
            var copy = item
            let pTasks = tasks.filter { $0.providerID == item.id }
            copy.taskBadge = AgentTaskBadge(
                runningCount: pTasks.filter { $0.status == .running }.count,
                unreadCompletedCount: pTasks.filter { $0.status == .completedUnread }.count
            )
            return copy
        }
        if updated != providers {
            providers = updated
            onLayoutChanged?()
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        let fm = FileManager.default
        let url = Self.launchAgentURL
        if enabled {
            let appExecutable = "/Applications/QuotaBar.app/Contents/MacOS/QuotaBar"
            let plist: [String: Any] = [
                "Label": Self.launchAgentLabel,
                "ProgramArguments": [appExecutable],
                "RunAtLoad": true,
                "KeepAlive": false
            ]
            try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            if let data = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0) {
                try? data.write(to: url)
            }
        } else {
            try? fm.removeItem(at: url)
        }
        launchAtLogin = fm.fileExists(atPath: url.path)
    }

    var relativeUpdatedText: String {
        guard let lastUpdated else { return "Waiting for data" }
        let sec = Int(tick.timeIntervalSince(lastUpdated))
        if sec < 60 { return "Just now" }
        let mins = sec / 60
        if mins < 60 { return "\(mins)m ago" }
        return "\(mins / 60)h ago"
    }

    private func startTimers() {
        // 1.5s native read/unread & running status sync
        taskPollTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshTasksAsync()
            }
        }
        // 5s local quota snapshot / rollout log refresh
        quotaPollTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshQuotasAsync(forceDirectCLI: false)
            }
        }
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick = Date()
            }
        }
    }
}
