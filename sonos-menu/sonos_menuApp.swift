//
//  sonos_menuApp.swift
//  sonos-menu
//

import SwiftUI

@main
struct sonos_menuApp: App {
    @State private var repository: SonosRepository

    init() {
        let discovery = SSDPDiscoveryService(
            initialDevices: SonosLaunchState.loadDevices()
        )
        _repository = State(initialValue: SonosRepository(
            discovery: discovery,
            controller: SonosController()
        ))
    }

    var body: some Scene {
        MenuBarExtra("Sonos", systemImage: "speaker.wave.2.fill") {
            ContentView(repository: repository)
        }
        .menuBarExtraStyle(.window)
    }
}
