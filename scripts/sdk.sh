# Sourced by build-app.sh and test.sh. From the macOS 27 SDK on, SwiftUI's @State is a macro whose plugin
# ships with Xcode but not with the Command Line Tools, so nothing here compiles against that SDK without
# Xcode. Fall back to the 26 SDK, which the Command Line Tools keep alongside it.
if [[ -z "${SDKROOT:-}" && "$(xcode-select -p 2>/dev/null)" == /Library/Developer/CommandLineTools ]]; then
  OLDER_SDK=/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk
  if [[ ! -e /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/libSwiftUIMacros.dylib && -d "$OLDER_SDK" ]]; then
    export SDKROOT="$OLDER_SDK"
  fi
fi
