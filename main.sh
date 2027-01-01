#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
root="$PWD"
project=NESDemo.xcodeproj
derived="$root/.build/DerivedData"
demos=(ChaosCartridge BitCrusher BreakbeatBandit NoiseDepartment Orbit16 PulseBay Radio1985 RasterDreams TrashDash TrashDash3)

usage() {
    cat <<'EOF'
Usage: ./main.sh <command> [options]

  check                  Check repository files and Git whitespace without Xcode
  open                   Open the project in Xcode
  build [Debug|Release]  Build the iOS Simulator app (default Debug)
  run [demo]             Build Debug, install and launch on a booted simulator
  mac                    Build and launch the native macOS app
  test                   Check mapper banks, audio, video and controller ports
  clean                  Remove only .build/DerivedData
  help                   Show this help

Demo names: ChaosCartridge, BitCrusher, BreakbeatBandit,
            NoiseDepartment, Orbit16, PulseBay, Radio1985, RasterDreams,
            TrashDash, TrashDash3
Without a demo, restore the last cartridge or start Trash Dash.
Set SIMULATOR_UDID to select a specific booted simulator.
Set IPHONEOS_DEPLOYMENT_TARGET to override the simulator default of 17.0.
EOF
}

usage_error() {
    printf 'Error: %s\nRun ./main.sh help for usage.\n' "$1" >&2
    exit 2
}

build_simulator() {
    xcodebuild -project "$project" -scheme "NES Demo iOS" \
        -configuration "$1" -destination "generic/platform=iOS Simulator" \
        -derivedDataPath "$derived" \
        "IPHONEOS_DEPLOYMENT_TARGET=${IPHONEOS_DEPLOYMENT_TARGET:-17.0}" build
}

run_demo() {
    local demo="$1" device="${SIMULATOR_UDID:-booted}" identifier
    local app="$derived/Build/Products/Debug-iphonesimulator/NES Demo.app"
    local candidate
    set --
    if [[ -n "$demo" ]]; then
        for candidate in "${demos[@]}"; do
            if [[ "$candidate" == "$demo" ]]; then
                set -- -Demo "$demo"
                break
            fi
        done
        (( $# )) || usage_error "Unknown demo: $demo"
    fi

    build_simulator Debug
    identifier=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")
    xcrun simctl install "$device" "$app"
    xcrun simctl launch --terminate-running-process "$device" "$identifier" "$@"
}

test_demos() {
    local demo
    mkdir -p "$derived"
    xcrun swiftc NESDemo/ControllerInput.swift tests/ControllerInputTests.swift -o "$derived/input-test"
    "$derived/input-test"
    xcrun swiftc NESDemo/ROMLibrary.swift tests/ROMLibraryTests.swift -o "$derived/library-test"
    "$derived/library-test"
    xcrun clang++ -std=gnu++14 -O2 -Ines/include -Ines/include/apu \
        tests/engine.cpp nes/src/apu/*.cpp -o "$derived/engine-test"
    "$derived/engine-test" "$derived/engine-test.bin"
    xcodebuild -project "$project" -scheme NESDemoCLI -configuration Debug \
        -destination 'platform=macOS' -derivedDataPath "$derived" \
        CODE_SIGNING_ALLOWED=NO build
    for demo in "${demos[@]}"; do
        printf 'Stepping %s\n' "$demo"
        "$derived/Build/Products/Debug/NESDemoCLI" "$root/ROMs/$demo.nes" --smoke-test
    done
}

case "${1:-help}" in
    build|run) (( $# <= 2 )) || usage_error "Too many arguments for $1" ;;
    *) (( $# <= 1 )) || usage_error "Unexpected argument: $2" ;;
esac

case "${1:-help}" in
    help|-h|--help) usage ;;
    check)
        bash -n main.sh
        python3 scripts/check_repository.py
        git diff --check
        git diff --cached --check
        ;;
    open) open "$project" ;;
    build)
        case "${2-Debug}" in
            Debug|Release) build_simulator "${2-Debug}" ;;
            *) usage_error "Expected Debug or Release" ;;
        esac
        ;;
    run) run_demo "${2-}" ;;
    mac)
        xcodebuild -project "$project" -scheme "NES Demo macOS" \
            -configuration Debug -destination 'platform=macOS' \
            -derivedDataPath "$derived" build
        open "$derived/Build/Products/Debug/NES Demo.app"
        ;;
    test) test_demos ;;
    clean)
        [[ ! -L .build ]] || usage_error "Refusing to clean through a .build symlink"
        rm -rf -- "$derived"
        ;;
    *) usage_error "Unknown command: $1" ;;
esac
