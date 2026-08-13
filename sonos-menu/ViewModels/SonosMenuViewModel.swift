//
//  SonosMenuViewModel.swift
//  sonos-menu
//
//  UI-specific state and action forwarding. Domain refresh and command targeting now live
//  in SonosRepository.
//

import SwiftUI

@MainActor
@Observable
final class SonosMenuViewModel: SonosRepositoryDelegate {
    private let repository: SonosRepository
    private var volumeChangeTask: Task<Void, Never>?

    var households: [Household] { repository.snapshot.households }
    var isScanning: Bool { repository.snapshot.isScanning }
    var lastError: String? { repository.snapshot.lastError }

    var selectedHouseholdID: String?
    var selectedGroupID: String?

    var selectedHousehold: Household? {
        guard let selectedHouseholdID else {
            return households.first
        }
        return households.first { $0.id == selectedHouseholdID }
    }

    var selectedGroup: SonosGroup? {
        guard let household = selectedHousehold else { return nil }
        guard let selectedGroupID else {
            return household.groups.first
        }
        return household.groups.first { $0.id == selectedGroupID }
    }

    var selectedGroupRooms: [Room] {
        selectedGroup?.rooms.sorted { $0.name < $1.name } ?? []
    }

    var allHouseholdRooms: [Room] {
        selectedHousehold?.rooms.sorted { $0.name < $1.name } ?? []
    }
    
    var allFavorites: [DIDLItem] = [];
    var queue: [DIDLItem] = []
    private var pendingQueuePosition: Int?

    var selectedGroupPlayback: Playback {
        selectedGroup?.playback ?? Playback()
    }

    var displayedQueuePosition: Int? {
        pendingQueuePosition ?? selectedGroupPlayback.queuePosition
    }

    func isRoomInSelectedGroup(_ room: Room) -> Bool {
        selectedGroup?.rooms.contains(where: { $0.id == room.id }) ?? false
    }

    init(repository: SonosRepository) {
        self.repository = repository
        let selection = SonosLaunchState.loadSelection()
        self.selectedHouseholdID = selection.householdID
        self.selectedGroupID = selection.groupID
        self.repository.delegate = self
    }

    // MARK: - Lifecycle

    func onMenuAppear() {
        repository.startRefreshing()
        if self.allHouseholdRooms.isEmpty {
            repository.scanForDevices()
        }
    }

    func onMenuDisappear() {
        repository.stopRefreshing()
    }

    func refresh() {
        repository.refreshNow()
    }

    func scanForDevices() {
        repository.scanForDevices()
    }

    func quitApp() {
        NSApplication.shared.terminate(nil)
    }

    func selectHousehold(_ household: Household?) {
        selectedHouseholdID = household?.id
        selectedGroupID = household?.groups.first?.id
        pendingQueuePosition = nil
        persistSelection()
    }

    func selectGroup(_ group: SonosGroup?) {
        selectedGroupID = group?.id
        selectedHouseholdID = group?.householdID
        pendingQueuePosition = nil
        persistSelection()
    }

    // MARK: - SonosRepositoryDelegate

    func sonosRepository(_ repository: SonosRepository, didUpdateGroups groups: [SonosGroup]) {
        let selectedGroup = groups.first { $0.id == selectedGroupID }
        let playingGroups = groups.filter { $0.playback.transportState.isPlaying }
        let fallbackGroup = groups.first { $0.householdID == selectedHouseholdID } ?? groups.first
        let resolvedGroup = selectedGroup
            ?? (playingGroups.count == 1 ? playingGroups.first : nil)
            ?? fallbackGroup

        selectedHouseholdID = resolvedGroup?.householdID
        selectedGroupID = resolvedGroup?.id
        if resolvedGroup?.playback.isQueueSource == false {
            queue = []
            pendingQueuePosition = nil
        }
        if let pendingQueuePosition,
           resolvedGroup?.playback.queuePosition == pendingQueuePosition {
            self.pendingQueuePosition = nil
        }
        persistSelection()
    }

    private func persistSelection() {
        SonosLaunchState.saveSelection(
            householdID: selectedHouseholdID,
            groupID: selectedGroupID
        )
    }

    // MARK: - Actions
    
    func getFavorites() async {
        guard let group = selectedGroup else { return }
        allFavorites = await repository.fetchFavorites(for: group)
    }

    func getQueue() async {
        guard let group = selectedGroup else {
            queue = []
            return
        }
        guard group.playback.isQueueSource != false else {
            queue = []
            return
        }
        queue = await repository.fetchQueue(for: group)
    }

    func togglePlayPause() {
        guard let group = selectedGroup else { return }
        repository.togglePlayPause(for: group)
    }

    func playFavorite(_ favorite: DIDLItem) {
        guard let group = selectedGroup else { return }
        repository.playFavorite(favorite, on: group)
    }

    func playQueueTrack(at position: Int) {
        guard let group = selectedGroup else { return }
        pendingQueuePosition = position
        repository.playQueueTrack(at: position, for: group)
    }

    func clearQueue() {
        guard let group = selectedGroup else { return }
        queue = []
        pendingQueuePosition = nil
        repository.clearQueue(for: group)
    }

    func toggleShuffle() {
        guard let group = selectedGroup else { return }
        let shuffle: ShuffleMode = group.playback.shuffle == .on ? .off : .on
        repository.setPlayMode(shuffle: shuffle, repeat: group.playback.repeat, for: group)
    }

    func cycleRepeat() {
        guard let group = selectedGroup else { return }
        let nextRepeat: RepeatMode
        switch group.playback.repeat {
        case .off: nextRepeat = .all
        case .all: nextRepeat = .one
        case .one: nextRepeat = .off
        }
        repository.setPlayMode(shuffle: group.playback.shuffle, repeat: nextRepeat, for: group)
    }

    func nextTrack() {
        guard let group = selectedGroup else { return }
        repository.nextTrack(for: group)
    }

    func previousTrack() {
        guard let group = selectedGroup else { return }
        repository.previousTrack(for: group)
    }

    func setGroupVolume(_ volume: Double, for group: SonosGroup) {
        repository.setGroupVolume(Int(volume), for: group)
    }

    func adjustSelectedGroupVolume(by amount: Int) {
        guard let group = selectedGroup else { return }

        let adjustedVolume = min(max(group.volume + amount, 0), 100)
        guard adjustedVolume != group.volume else { return }
        repository.setGroupVolume(adjustedVolume, for: group)
    }

    func setVolume(_ volume: Double, for room: Room) {
        var updatedRoom = room
        updatedRoom.volume = Int(volume)
        repository.setVolume(updatedRoom.volume, for: updatedRoom)
    }

    /// Called continuously while a room volume slider is dragged.
    /// Debounces the network command so dragging doesn't fire many requests.
    func setRoomVolumeDebounced(_ volume: Double, for room: Room) {
        volumeChangeTask?.cancel()
        volumeChangeTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(150))
            guard let self else { return }
            self.setVolume(volume, for: room)
        }
    }

    func toggleMute(for room: Room) {
        repository.toggleMute(!room.isMuted, for: room)
    }

    func toggleRoomMembership(_ room: Room) {
        guard let selectedGroup else { return }
        // Pin the current selection so that removing a room — which creates a new
        // single-room group on the device — doesn't cause the UI to jump to that
        // new group on the next refresh.
        selectedGroupID = selectedGroup.id
        let isMember = selectedGroup.rooms.contains(where: { $0.id == room.id })
        if isMember {
            repository.removeRoom(room, from: selectedGroup)
        } else {
            repository.addRoom(room, to: selectedGroup)
        }
    }
}
