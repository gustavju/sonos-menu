//
//  ContentView.swift
//  sonos-menu
//

import SwiftUI

struct ContentView: View {
    private enum NavigationSection: String, CaseIterable, Identifiable {
        case speakers = "Speakers"
        case queue = "Queue"
        case browse = "Browse"

        var id: Self { self }
    }

    @State private var viewModel: SonosMenuViewModel
    @State private var artworkTheme: ArtworkTheme = .default
    @State private var selectedSection: NavigationSection = .speakers
    @Namespace private var navigationIndicator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    private let artworkService = ArtworkService()
    
    init(repository: SonosRepository) {
        _viewModel = State(
            initialValue: SonosMenuViewModel(repository: repository)
        )
    }
    
    var body: some View {
        content
            .task(id: viewModel.selectedGroupPlayback.artURL) {
                await loadArtworkTheme()
            }
            .task(id: viewModel.selectedGroupID) {
                await viewModel.getFavorites()
            }
            .task(id: "\(selectedSection.rawValue)-\(viewModel.selectedGroupID ?? "")") {
                guard selectedSection == .queue else { return }
                await viewModel.getQueue()
            }
            .onAppear(perform: viewModel.onMenuAppear)
            .onDisappear(perform: viewModel.onMenuDisappear)
    }
    
    @ViewBuilder
    private var content: some View {
        
        ZStack {

            if viewModel.allHouseholdRooms.isEmpty {
                DiscoveryLoadingView(
                    status: "Checking between the cushions...",
                    accentColor: artworkTheme.vibrant
                )
                    .frame(width: 320, height: 320)
            }

            if !viewModel.allHouseholdRooms.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                                    
                    HouseholdSelector(
                        households: viewModel.households,
                        selectedHouseholdID: $viewModel.selectedHouseholdID,
                        onSelect: viewModel.selectHousehold
                    )
                    
                    headerSection
                    navigation
                    navigationContent
                    footerStatus
                }
                .padding()
                .frame(width: 320)
                .background(background)
                .transition(.opacity.combined(with: .scale(scale: 0.98)))
            }
            
        }
        .animation(.easeInOut(duration: 0.35), value: viewModel.allHouseholdRooms.isEmpty)
    }
    
    @ViewBuilder
    private var background: some View {
        ZStack {
            LinearGradient(
                colors: [
                    artworkTheme.secondaryBackground,
                    artworkTheme.background
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            RadialGradient(
                colors: [
                    artworkTheme.vibrant.opacity(0.28),
                    .clear
                ],
                center: .topLeading,
                startRadius: 0,
                endRadius: 220
            )

            Color.black.opacity(0.12)
        }
    }
    
    @MainActor
    private func loadArtworkTheme() async {
        
        guard let url = viewModel.selectedGroupPlayback.artURL else {
            artworkTheme = .default
            return
        }
        
        let newTheme = await artworkService.theme(artworkURL: url)
        guard !Task.isCancelled else { return }
        guard !reduceMotion else {
            artworkTheme = newTheme
            return
        }
        withAnimation(.easeInOut(duration: 0.5)) {
            artworkTheme = newTheme
        }
    }
    
    
    @ViewBuilder
    private var headerSection: some View {
        VStack(spacing: 10) {
            NowPlayingView(
                playback: viewModel.selectedGroupPlayback,
                accentColor: artworkTheme.vibrant
            ) {
                PlaybackControls(
                    isPlaying: viewModel.selectedGroupPlayback.transportState.isPlaying,
                    shuffle: viewModel.selectedGroupPlayback.shuffle,
                    repeat: viewModel.selectedGroupPlayback.repeat,
                    accentColor: artworkTheme.vibrant,
                    onPrevious: viewModel.previousTrack,
                    onToggle: viewModel.togglePlayPause,
                    onNext: viewModel.nextTrack,
                    onToggleShuffle: viewModel.toggleShuffle,
                    onCycleRepeat: viewModel.cycleRepeat
                )
                .frame(maxWidth: .infinity, alignment: .center)
            }

            if let group = viewModel.selectedGroup {
                GroupVolumeSlider(
                    volume: group.volume,
                    isEnabled: true,
                    accentColor: artworkTheme.vibrant,
                    onEditingFinished: { viewModel.setGroupVolume($0, for: group) }
                )
            }
        }
    }

    private var navigation: some View {
        HStack(spacing: 0) {
            ForEach(NavigationSection.allCases) { section in
                let isSelected = selectedSection == section

                Button {
                    selectNavigationSection(section)
                } label: {
                    VStack(spacing: 6) {
                        Text(section.rawValue)
                            .font(.subheadline.weight(isSelected ? .semibold : .regular))
                            .foregroundStyle(isSelected ? artworkTheme.foreground : .secondary)
                            .frame(maxWidth: .infinity)

                        ZStack {
                            if isSelected {
                                Capsule()
                                    .fill(artworkTheme.vibrant)
                                    .frame(width: 42, height: 3)
                                    .matchedGeometryEffect(
                                        id: "navigationIndicator",
                                        in: navigationIndicator
                                    )
                            } else {
                                Color.clear
                                    .frame(height: 3)
                            }
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .accessibilityLabel(section.rawValue)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityLabel("Navigation")
    }

    @ViewBuilder
    private var navigationContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch selectedSection {
            case .speakers:
                groupListSection
                roomListSection
            case .queue:
                QueueList(
                    items: viewModel.queue,
                    currentPosition: viewModel.displayedQueuePosition,
                    onSelect: viewModel.playQueueTrack,
                    onClear: viewModel.clearQueue
                )
            case .browse:
                FavoritesList(
                    favorites: viewModel.allFavorites,
                    onSelect: viewModel.playFavorite
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .id(selectedSection)
        .transition(.opacity)
    }

    private func selectNavigationSection(_ section: NavigationSection) {
        guard selectedSection != section else { return }

        if reduceMotion {
            selectedSection = section
        } else {
            withAnimation(.easeInOut(duration: 0.22)) {
                selectedSection = section
            }
        }
    }
    
    @ViewBuilder
    private var groupListSection: some View {
        GroupList(
            groups: viewModel.selectedHousehold?.groups ?? [],
            selectedGroupID: viewModel.selectedGroupID,
            accentColor: artworkTheme.vibrant,
            onSelect: viewModel.selectGroup
        )
    }
    
    @ViewBuilder
    private var roomListSection: some View {
        RoomList(
            rooms: viewModel.allHouseholdRooms,
            accentColor: artworkTheme.vibrant,
            isMember: viewModel.isRoomInSelectedGroup,
            onVolumeChange: viewModel.setRoomVolumeDebounced,
            onToggleMute: viewModel.toggleMute,
            onToggleMembership: viewModel.toggleRoomMembership
        )
    }

    @ViewBuilder
    private var footerStatus: some View {
        ZStack {
            HStack {
                footerStatusLabel
                Spacer()

                Button(action: viewModel.quitApp) {
                    Image(systemName: "power")
                        .font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.plain)
            }

            if !viewModel.isScanning {
                Button("Scan") {
                    viewModel.scanForDevices()
                }
                .font(.caption2)
                .buttonStyle(.borderless)
                .controlSize(.small)
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var footerStatusLabel: some View {
        Group {
            if viewModel.isScanning {
                HStack(spacing: 5) {
                    ProgressView()
                        .controlSize(.small)
                        .tint(artworkTheme.vibrant)
                    Text("Scanning…")
                }
            } else if let error = viewModel.lastError, !error.isEmpty {
                Text(error)
                    .lineLimit(1)
            } else {
                Text("Connected")
            }
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
    }
}

#Preview {
    ContentView(repository: SonosRepository(
        discovery: SSDPDiscoveryService(),
        controller: SonosController()
    ))
}
