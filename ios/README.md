# Let's Walk for iPhone

Native SwiftUI version of the web app. Needs iOS 17 or later, and Xcode 16 or later to build.

1. Open `LetsWalk.xcodeproj` in Xcode.
2. For both targets, **LetsWalk** and **WalkWidget**: Signing & Capabilities > Team > your Apple ID.
   If Xcode says the bundle identifier is taken, change it on both; the widget's must stay the app's plus `.widget`.
3. Plug in an iPhone, choose it at the top of the window and press Run.

How it works:
- `WalkClock` (wall-clock time) is the only source of truth for the walk.
- `CuePlayer` loops one 6 minute round of generated audio. That plays the cues, mixes with other music, and keeps
  the app awake while the phone is locked (background mode: audio). It is re-synced to the clock if it drifts or stops.
- `WalkActivity` shows the countdown on the lock screen and in the Dynamic Island.
- Walk history stays on the phone, in UserDefaults.

GitHub Actions builds and tests every change (`.github/workflows/ios.yml`).
