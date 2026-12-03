#!/usr/bin/env bash
set -euo pipefail
app=org.notoryx.notoryx_darklink
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell am force-stop "$app"
adb shell am start -W -n "$app/.MainActivity"
for attempt in {1..30}; do
  if adb shell uiautomator dump /sdcard/darklink-window.xml >/dev/null &&
     adb exec-out cat /sdcard/darklink-window.xml |
       python3 -c 'import sys, xml.etree.ElementTree as ET
root = ET.parse(sys.stdin)
labels = [n.get("content-desc", "") + " " + n.get("text", "") for n in root.iter("node") if n.get("package") == "org.notoryx.notoryx_darklink"]
sys.exit(0 if any("No messages yet" in label for label in labels) else 1)'; then
    exit 0
  fi
  sleep 1
done
adb logcat -d -s AndroidRuntime:E flutter:E
exit 1
