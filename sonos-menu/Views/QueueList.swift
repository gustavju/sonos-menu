//
//  QueueList.swift
//  sonos-menu
//

import SwiftUI

struct QueueList: View {
    let items: [DIDLItem]
    let currentPosition: Int?
    let onSelect: (Int) -> Void
    let onClear: () -> Void
    @State private var isShowingClearConfirmation = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                if !items.isEmpty {
                    if isShowingClearConfirmation {
                        Text("Clear all tracks?")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Cancel") {
                            isShowingClearConfirmation = false
                        }
                        .buttonStyle(.borderless)
                        .controlSize(.small)
                        Button(role: .destructive) {
                            isShowingClearConfirmation = false
                            onClear()
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                        .controlSize(.small)
                        .accessibilityLabel("Clear queue")
                        .help("Clear queue")
                    } else {
                        Text("\(items.count) tracks")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                        Spacer()
                        Button {
                            isShowingClearConfirmation = true
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                        .controlSize(.small)
                        .accessibilityLabel("Clear queue")
                        .help("Clear queue")
                    }
                }
            }

            if items.isEmpty {
                ContentUnavailableView {
                    Label("Queue is empty", systemImage: "text.line.first.and.arrowtriangle.forward")
                } description: {
                    Text("There are no tracks in this group's queue.")
                }
                .frame(maxWidth: .infinity)
                .frame(height: 190)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                                QueueRow(
                                    index: index + 1,
                                    item: item,
                                    isCurrent: currentPosition == index + 1,
                                    onSelect: onSelect
                                )
                                .id(item.id)
                            }
                        }
                    }
                    .frame(height: 190)
                    .onAppear {
                        scrollToCurrentTrack(using: proxy)
                    }
                }
            }
        }
    }

    private func scrollToCurrentTrack(using proxy: ScrollViewProxy) {
        guard let currentPosition,
              items.indices.contains(currentPosition - 1) else { return }
        proxy.scrollTo(items[currentPosition - 1].id, anchor: .center)
    }
}

private struct QueueRow: View {
    let index: Int
    let item: DIDLItem
    let isCurrent: Bool
    let onSelect: (Int) -> Void

    var body: some View {
        Button {
            onSelect(index)
        } label: {
            HStack(spacing: 9) {
                Text("\(index)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(isCurrent ? .primary : .secondary)
                    .frame(width: 20, alignment: .trailing)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title.isEmpty ? "Untitled track" : item.title)
                        .font(.subheadline.weight(isCurrent ? .semibold : .regular))
                        .lineLimit(1)
                    if let creator = item.creator, !creator.isEmpty {
                        Text(creator)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 0)

                if isCurrent {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.caption)
                        .foregroundStyle(.tint)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(isCurrent ? Color.accentColor.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: 7))
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel("Play \(item.title.isEmpty ? "Untitled track" : item.title)")
        .help("Play \(item.title.isEmpty ? "Untitled track" : item.title)")
    }
}

#Preview {
    QueueList(
        items: [
            DIDLItem(id: "1", parentId: "Q:0", title: "First Track", classType: "object.item.audioItem.musicTrack", uri: "", albumArtURI: nil, creator: "Artist"),
            DIDLItem(id: "2", parentId: "Q:0", title: "Second Track", classType: "object.item.audioItem.musicTrack", uri: "", albumArtURI: nil, creator: "Artist")
        ],
        currentPosition: 1,
        onSelect: { _ in },
        onClear: {}
    )
    .padding()
}
