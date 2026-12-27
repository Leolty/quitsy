#!/bin/bash
set -eu
mkdir -p work/icons
for app in /Applications/Safari.app /Applications/Slack.app '/Applications/Visual Studio Code.app' /Applications/Keynote.app /System/Applications/{Preview,Notes,Calculator,Music,Mail,Messages,Utilities/Terminal,Photos}.app; do
  test -d "$app" || continue
  icon=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconFile' "$app/Contents/Info.plist")
  name=$(basename "$app" .app)
  sips -s format png -Z 256 "$app/Contents/Resources/${icon%.icns}.icns" --out "work/icons/$name.png" >/dev/null
done
