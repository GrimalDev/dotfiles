#!/bin/bash
set -euo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
script_dir="$(cd "$(dirname "$0")" && pwd)"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/aerospace"
mkdir -p "$cache"
if [ "${1:-}" = "install" ]; then
  agent="$HOME/Library/LaunchAgents/com.grimaldev.aerospace-workspace-monitors.plist"
  mkdir -p "$(dirname "$agent")"
  /usr/bin/ruby -rcgi -e '
    path, script, log = ARGV
    escape = ->(s) { CGI.escapeHTML(s) }
    File.write(path, %(<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>com.grimaldev.aerospace-workspace-monitors</string>
<key>ProgramArguments</key><array><string>/bin/bash</string><string>#{escape.call(script)}</string></array>
<key>RunAtLoad</key><true/><key>KeepAlive</key><true/>
<key>ThrottleInterval</key><integer>10</integer>
<key>StandardOutPath</key><string>#{escape.call(log)}</string>
<key>StandardErrorPath</key><string>#{escape.call(log)}</string>
</dict></plist>))
  ' "$agent" "$script_dir/workspace-monitor-service.sh" "$cache/workspace-monitors.log"
  if ! launchctl print "gui/$(id -u)/com.grimaldev.aerospace-workspace-monitors" >/dev/null 2>&1; then
    launchctl bootstrap "gui/$(id -u)" "$agent"
  fi
  exit 0
fi
binary="$cache/monitor-topology"
if [ ! -x "$binary" ] || [ "$script_dir/monitor-topology.m" -nt "$binary" ]; then
  temporary="$(mktemp "$cache/monitor-topology.XXXXXX")"
  trap 'rm -f "$temporary"' EXIT
  /usr/bin/xcrun clang -O2 -fobjc-arc -isysroot /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk \
    "$script_dir/monitor-topology.m" -framework AppKit -framework CoreGraphics -o "$temporary"
  chmod 755 "$temporary"
  mv "$temporary" "$binary"
fi
# Wait for three identical, nonempty display probes before contacting AeroSpace.
# Recovery requires a new macOS crash report; an ordinary Quit stays respected.
latest_aerospace_crash() {
  /usr/bin/find "$HOME/Library/Logs/DiagnosticReports" -type f -name 'AeroSpace-*.ips' \
    -exec /usr/bin/stat -f '%m' {} + 2>/dev/null | /usr/bin/sort -nr | /usr/bin/head -1
}
seen_crash="$(latest_aerospace_crash)"
seen_crash="${seen_crash:-0}"
previous_topology=""
stable_samples=0
last_recovery=0
pending_crash=0
while true; do
  topology="$("$binary" 2>/dev/null)" || topology=""
  if [ -n "$topology" ] && [ "$topology" = "$previous_topology" ]; then
    stable_samples=$((stable_samples + 1))
  else
    previous_topology="$topology"
    stable_samples=0
  fi
  if ! /usr/bin/pgrep -x AeroSpace >/dev/null; then
    crash="$(latest_aerospace_crash)"
    crash="${crash:-0}"
    if [ "$crash" -gt "$seen_crash" ]; then
      seen_crash="$crash"
      pending_crash=1
    fi
    now="$(date +%s)"
    if [ "$pending_crash" -eq 1 ] && [ "$stable_samples" -ge 2 ] && [ $((now - last_recovery)) -ge 60 ]; then
      echo "$(date '+%Y-%m-%d %H:%M:%S') Restarting AeroSpace after crash; display topology is stable"
      if /usr/bin/open -g -a AeroSpace; then
        last_recovery="$now"
        pending_crash=0
      fi
    fi
  else
    # Consume reports while running so a later deliberate Quit stays respected.
    crash="$(latest_aerospace_crash)"
    seen_crash="${crash:-$seen_crash}"
    pending_crash=0
    if [ "$stable_samples" -ge 2 ]; then
      lua "$script_dir/sync-workspace-monitors.lua" "$binary" || true
    fi
  fi
  sleep 2
done
