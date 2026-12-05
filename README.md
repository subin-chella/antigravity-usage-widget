# Antigravity Usage Widget for macOS

A lightweight native macOS **Menu Bar + Desktop Widget** app that displays your live Google Antigravity (`agy`) model quota limits (5-hour & weekly remaining percentages and reset countdowns).

Built purely with Swift + SwiftUI + AppKit — **no Xcode required** (compiles with macOS Command Line Tools `swiftc`).

## Features

- **Menu Bar Live Summary**: Shows Gemini's remaining weekly and 5-hour quotas (e.g. `✦ W 47% · 5h 97%`) right in your top menu bar.
- **Interactive Popover**: Click the menu bar item to view color-coded progress bars and live reset countdowns for each model group.
- **Toggleable Glassmorphic Desktop Widget**:
  - Translucent macOS widget card you can drag anywhere on your desktop (position is saved automatically).
  - Switch between **On Desktop** (wallpaper level, behind normal windows) and **Always on Top** (floating).
- **Auto-Refresh**: Configurable refresh interval (`1m`, `5m`, `15m`, `30m`) plus manual refresh.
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
