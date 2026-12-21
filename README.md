# Places (iOS)

Place lists from the tower as pins on a MapLibre map: numbered stops, the route
line, live GPS with distances, a detail screen per place, and a hand-off to
Google Maps for walking directions. Read-only: the phone never writes to the tower.

- Bundle id `dev.miniapps.places`, iOS 17+, SwiftUI + MapLibre Native (SPM), XcodeGen (`project.yml`).
- Sideload source: https://raw.githubusercontent.com/casotto/places/main/altstore-source.json
- Server and lists: the tower's `projects/places` (README there). LAN `http://192.168.1.10:7522`, tailnet `https://tower.taild152e4.ts.net:7523`.

## Where things are

| Path | What |
|---|---|
| `Places/Models` | list format (`PlaceList`, schema 1), distances, Google Maps links |
| `Places/Sync` | `ListsAPI` (HTTP), `SyncPlan` (what to fetch), `SyncEngine` (one pass), `ListCache` (files on the phone), `ServerURL` (address rules) |
| `Places/Map` | `PlacesMapView` (MapLibre in SwiftUI), pin views |
| `Places/Views` | root (map + sheet), list panel, place detail, settings |
| `Places/App` | `AppModel` (state, sync triggers), `LocationProvider` (GPS), `LaunchConfig`, `A11y` ids |
| `Places/Resources/Seed` | the lists built into the app (first launch, or no tower) |
| `PlacesTests` | Swift Testing unit tests |
| `PlacesUITests` | XCUITest flows, and one live test against the tower |

## How sync works

1. `GET /lists` gives each list's `version` (a hash of its `list.json`).
2. A list is downloaded only when its version differs from the saved one; a photo
   only when the hash in `places[].photo.sha` differs. Lists gone from the tower are removed.
3. Passes run on launch, on return to the foreground, from Settings, and when the
   network comes back; failures retry after 2 s, 4 s … 60 s.
4. The panel shows the state (`sync.status`): `Synced <time>`, `Syncing…`, `Offline`, `Error: …`.
   Settings keeps the last problem.

## Launch arguments

`-uiTestReset YES` (throwaway cache, no GPS prompt), `-noSeed YES`, `-syncBaseURL <url>`,
`-syncForceOffline YES`, `-userLocation <lat,lon>`, `-disableAnimations YES`.

## On the Mac

```
Tools/dev.sh -- -uiTestReset YES -userLocation 40.7527,-73.9772   # build, run on miniapp-agent, screenshot
xcodebuild test -project Places.xcodeproj -scheme Places -destination 'id=<simulator>'   # unit tests
Tools/ui-test.sh            # UI flows, offline
Tools/ui-test.sh live       # pull from the real tower
Tools/build-ipa.sh          # unsigned Release IPA
```

Release: see `~/ios_app/CLAUDE.md` (one `!` line: push, `Tools/release.sh <version>`, push).

## On the tower (paseo)

This repo is cloned at `/workspace/projects/places-ios`. There is no Xcode there:
read the code, change it on a branch, and build and test on the Mac. To change
what the app shows without a release, change the list in `projects/places` instead.
