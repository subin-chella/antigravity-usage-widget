# Antigravity Usage Widget for macOS

A lightweight native macOS **Menu Bar + Desktop Widget** app that displays your live Google Antigravity (`agy`) model quota limits (5-hour & weekly remaining percentages and reset countdowns).

Built purely with **AppKit + IOKit** (zero SwiftUI/Combine overhead) — **no Xcode required** (compiles with macOS Command Line Tools `swiftc`).

## Features

- **Menu Bar Live Summary**: Shows Gemini's remaining weekly and 5-hour quotas (e.g. `✦ W 47% · 5h 97%`) right in your top menu bar.
- **Interactive Popover**: Click the menu bar item to view color-coded progress bars and live reset countdowns for each model group. Views are lazily created on open and released on close.
- **Toggleable Desktop Widget**:
  - Lightweight translucent `CALayer` card (no live GPU backdrop blur) you can drag anywhere on your desktop (position is saved automatically).
  - Switch between **On Desktop** (wallpaper level, behind normal windows) and **Always on Top** (floating).
  - Completely deallocated when hidden.
- **Ultra-Low Energy & Memory (~17 MB RAM, 0.0% idle CPU)**:
  - **Sleep/Lock-Aware**: Automatically pauses polling when displays sleep, screen locks, or system sleeps, and resumes on wake.
  - **Battery-Aware**: Automatically doubles the refresh interval on battery power (e.g., `15m` on AC → `30m` on battery) with 25% timer coalescing for macOS **App Nap**.
  - **Zero Idle Wakeups**: No background clock timers; countdowns compute on demand.
  - Configurable refresh interval (`5m`, `15m`, `30m`, or `Manual`) plus manual refresh.
- **Start at Login**: Toggleable directly from the popover or right-click menu (uses a `LaunchAgent`).

## Build & Run

```bash
chmod +x build.sh
./build.sh
open build/AntigravityUsage.app
```

To install into `/Applications`:

```bash
./build.sh --install
open /Applications/AntigravityUsage.app
```

## How It Works

The app runs `agy usage --json` in the background (checking `~/.local/bin/agy`, `/opt/homebrew/bin/agy`, and `/usr/local/bin/agy`) and parses the structured quota response for all model groups and time windows.
