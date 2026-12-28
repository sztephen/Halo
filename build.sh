#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build
cc=(xcrun clang -mmacosx-version-min=13.0)
cc+=(-Os -fobjc-arc -fblocks -Wall -Wextra -Wno-deprecated-declarations -Wno-nullability-completeness -Wno-unused-parameter -ISources -framework Cocoa -framework Foundation -framework CoreServices -framework CoreFoundation -framework QuartzCore -framework Carbon -framework ServiceManagement)
if [[ "${1:-}" == icon ]]; then
  mkdir -p .build/Halo.iconset
  "${cc[@]}" Tools/Icon.m -o .build/icon
  .build/icon
  exec iconutil -c icns .build/Halo.iconset -o Resources/Halo.icns
fi
if [[ "${1:-}" == test ]]; then
  "${cc[@]}" Sources/Calculator.m Tests/CalculatorTests.m -o .build/calculator-tests
  .build/calculator-tests
  "${cc[@]}" Sources/Placement.m Tests/PlacementTests.m -o .build/placement-tests
  .build/placement-tests
  "${cc[@]}" Sources/Search.m Tests/SearchTests.m -o .build/tests
  shift
  exec .build/tests "$@"
fi
if [[ "${1:-}" == universal ]]; then
  cc+=(-arch arm64 -arch x86_64)
fi
bundle=Halo.app/Contents
mkdir -p "$bundle"/{MacOS,Resources}
cp Resources/Info.plist "$bundle/"
cp Resources/Halo.icns "$bundle/Resources/"
cp LICENSE "$bundle/Resources/LICENSE"
"${cc[@]}" Sources/*.m -o .build/Halo
mv .build/Halo "$bundle/MacOS/Halo"
codesign --force --sign - --identifier local.halo.launcher Halo.app
codesign --verify --strict Halo.app
du -sh Halo.app
