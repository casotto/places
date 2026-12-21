/// Accessibility identifiers, shared by the app and the UI tests so they cannot drift.
enum A11y {
    static let map = "map"
    static let syncStatus = "sync.status"
    static let panelTitle = "panel.title"
    static let panelSummary = "panel.summary"
    static let sortPicker = "panel.sort"
    static let settingsButton = "panel.settings"
    static let locateButton = "map.locate"
    static let fitButton = "map.fit"
    static let emptyState = "panel.empty"

    static func listChip(_ listID: String) -> String { "chip.\(listID)" }
    static func row(_ listID: String, _ placeID: String) -> String { "row.\(listID).\(placeID)" }
    static func rowDistance(_ listID: String, _ placeID: String) -> String { "row.distance.\(listID).\(placeID)" }
    static func routeLeg(_ firstStop: Int) -> String { "route.leg.\(firstStop)" }

    static let detailName = "detail.name"
    static let detailNote = "detail.note"
    static let detailPhoto = "detail.photo"
    static let detailDistance = "detail.distance"
    static let detailDirections = "detail.directions"
    static let detailOpenInMaps = "detail.openInMaps"
    static let detailNext = "detail.next"
    static let detailPrevious = "detail.previous"
    static func detailSection(_ index: Int) -> String { "detail.section.\(index)" }

    static let settingsServerField = "settings.server"
    static let settingsServerSave = "settings.server.save"
    static let settingsServerNote = "settings.server.note"
    static let settingsSyncNow = "settings.syncNow"
    static let settingsLastError = "settings.lastError"
    static let settingsListCount = "settings.listCount"
}
