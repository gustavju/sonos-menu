//
//  RoomList.swift
//  sonos-menu
//

import SwiftUI

struct RoomList: View {
    let rooms: [Room]
    let accentColor: Color
    let isMember: (Room) -> Bool
    let onVolumeChange: (Double, Room) -> Void
    let onToggleMute: (Room) -> Void
    let onToggleMembership: (Room) -> Void
    
    private let rowHeight: CGFloat = 44
    private let spacing: CGFloat = 4

    private var maxHeight: CGFloat {
        rowHeight * 3 + spacing // Show at most 3 rows
    }

    private var contentHeight: CGFloat {
        CGFloat(rooms.count) * rowHeight +
        CGFloat(max(rooms.count - 1, 0)) * spacing
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Rooms")
                .font(.caption)
                .foregroundStyle(.secondary)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(rooms.sorted { $0.name < $1.name }) { room in
                        RoomVolumeRow(
                            room: room,
                            isMember: isMember(room),
                            accentColor: accentColor,
                            volume: Binding(
                                get: { Double(room.volume) },
                                set: { onVolumeChange($0, room) }
                            ),
                            onToggleMute: { onToggleMute(room) },
                            onToggleMembership: { onToggleMembership(room) }
                        )
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: min(contentHeight, maxHeight))
        }
    }
}

struct RoomVolumeRow: View {
    let room: Room
    let isMember: Bool
    let accentColor: Color
    @Binding var volume: Double
    let onToggleMute: () -> Void
    let onToggleMembership: () -> Void

    private var canToggleMembership: Bool {
        // Prevent removing the coordinator from the group; Sonos requires a group
        // to keep a coordinator.
        !(isMember && room.isCoordinator)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Button(action: onToggleMembership) {
                    HStack(spacing: 4) {
                        Image(systemName: isMember ? "checkmark.circle.fill" : "circle")
                            .font(.subheadline)
                            .foregroundStyle(isMember ? accentColor.opacity(0.85) : .secondary.opacity(0.55))
                        Text(room.name)
                            .font(.system(size: 13, weight: isMember ? .medium : .regular))
                            .foregroundStyle(isMember ? .primary : .secondary)
                    }
                }
                .buttonStyle(.plain)
                .disabled(!canToggleMembership)

                if isMember && room.isCoordinator {
                    Text("coordinator")
                        .font(.caption2)
                        .foregroundStyle(accentColor)
                }

                Spacer()

                Button(action: onToggleMute) {
                    Image(systemName: room.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.caption2)
                        .foregroundStyle(.secondary.opacity(0.7))
                        .frame(width: 20)
                }
                .buttonStyle(.plain)
            }

            HStack {
                Slider(value: $volume, in: 0...100)
                    .disabled(!isMember)
                    .tint(accentColor)

                Text("\(Int(volume))")
                    .font(.caption)
                    .monospacedDigit()
                    .frame(minWidth: 22, alignment: .trailing)
            }
        }
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    RoomList(
        rooms: [
            Room(id: "r1", name: "Living Room", deviceID: "d1", groupID: "g1", householdID: "hh1", volume: 35, isCoordinator: true),
            Room(id: "r2", name: "Kitchen", deviceID: "d2", groupID: "g2", householdID: "hh1", volume: 20),
            Room(id: "r3", name: "Bedroom", deviceID: "d3", groupID: "g3", householdID: "hh1", volume: 15)
        ],
        accentColor: ArtworkTheme.default.vibrant,
        isMember: { $0.id == "r1" || $0.id == "r2" },
        onVolumeChange: { _, _ in },
        onToggleMute: { _ in },
        onToggleMembership: { _ in }
    )
    .padding()
}
