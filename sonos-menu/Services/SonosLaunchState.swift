//
//  SonosLaunchState.swift
//  sonos-menu
//
//  Small persistent cache used to make a subsequent launch independent of an
//  SSDP round trip. Cached devices are only bootstrap targets; live topology
//  always remains the source of truth.
//

import Foundation

enum SonosLaunchState {
    private static let selectedHouseholdKey = "selectedSonosHouseholdID"
    private static let selectedGroupKey = "selectedSonosGroupID"
    private static let devicesKey = "lastKnownSonosDevices"

    static func loadSelection(from defaults: UserDefaults = .standard) -> (householdID: String?, groupID: String?) {
        (
            defaults.string(forKey: selectedHouseholdKey),
            defaults.string(forKey: selectedGroupKey)
        )
    }

    static func saveSelection(
        householdID: String?,
        groupID: String?,
        to defaults: UserDefaults = .standard
    ) {
        defaults.set(householdID, forKey: selectedHouseholdKey)
        defaults.set(groupID, forKey: selectedGroupKey)
    }

    static func loadDevices(from defaults: UserDefaults = .standard) -> [Device] {
        guard let data = defaults.data(forKey: devicesKey) else { return [] }
        return (try? JSONDecoder().decode([Device].self, from: data)) ?? []
    }

    static func saveDevices(_ devices: [Device], to defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(devices) else { return }
        defaults.set(data, forKey: devicesKey)
    }
}
