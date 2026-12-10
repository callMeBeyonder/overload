# Performance profiling

The app has named timeline spans for the database initialization and history
aggregation paths. Use a profile build on a physical Android device; debug-mode
timings are not representative.

## Cold startup

```powershell
flutter run --profile --trace-startup -d <device-id>
```

Flutter writes startup timing data under `build/`. Compare repeat launches on
the same device, and separate Flutter/framework startup from the
`startup.repository.initialize` span. Notification initialization runs after
the first app frame and is marked as `startup.notifications.initialize`.

## Runtime and screen work

```powershell
flutter run --profile -d <device-id>
```

Connect Flutter DevTools to the running app and record the Performance timeline
while opening Today, History, and Progress, then while leaving the app open
across a calendar boundary. Inspect:

- `database.getRecentWorkouts` duration and frequency.
- Rebuilds and frame raster time when switching tabs.
- That the app clock emits at midnight, block-week boundaries, re-entry
  thresholds, and app resume—not once per minute.

Record device model, OS, build mode, cold-start time, first useful frame, and
screen-transition frame times for before/after comparisons.
