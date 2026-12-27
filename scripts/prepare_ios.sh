#!/usr/bin/env bash
set -euo pipefail
cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
python3 scripts/configure_ios.py --check-source
if [[ ! -f ios/Runner.xcodeproj/project.pbxproj || ! -f ios/Runner/Info.plist ]]; then
  if [[ -e ios ]]; then
    echo "Incomplete ios directory; restore its original files before continuing." >&2
    exit 1
  fi
  scaffold="$(mktemp -d "${TMPDIR:-/tmp}/roadpro-ios.XXXXXX")"
  trap 'rm -rf "$scaffold"' EXIT
  # Never run flutter create against ROAD PRO itself.
  flutter create --no-pub --platforms=ios --project-name road_pro --org com.roadpro "$scaffold"
  cp -a "$scaffold/ios" ./ios
  if [[ ! -f .metadata && -f "$scaffold/.metadata" ]]; then
    cp "$scaffold/.metadata" .metadata
  fi
fi
python3 scripts/configure_ios.py
