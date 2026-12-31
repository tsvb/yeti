# Read by the jobs in .github/workflows/showshelf.yml that walk through the app. Needs SCHEME, and showshelf/App as the folder.
limit() { # seconds, command: stops the command after that long and fails (macOS has no timeout command)
  perl -e 'alarm shift; exec @ARGV or die "$ARGV[0]: $!\n"' "$@"
}
vitals() { # one look at the machine: load, memory, running simulators, busiest programs
  echo "MACHINE $(date -u +%T): $(sysctl -n vm.loadavg) load on $(sysctl -n hw.ncpu) cores; $(memory_pressure -Q 2>/dev/null | tail -1); $(sysctl -n vm.swapusage)"
  limit 20 xcrun simctl list devices booted 2>/dev/null | grep -E 'Booted|Booting' || echo "  no simulator running, or no answer"
  ps -Aceo pcpu,rss,state,comm -r | head -7 | sed 's/^/  /'
}
walk() { # name, destination, extra arguments
  local name=$1 dest=$2; shift 2
  xcodebuild test -project ShowShelf.xcodeproj -scheme "$SCHEME" -destination "$dest" "$@" \
    -derivedDataPath build -resultBundlePath "$name.xcresult" CODE_SIGN_IDENTITY=- \
    | tee "$name.log" | grep -E 'error|warning:|passed|failed|TOUCH|SIZE:|STATE:|CALM:|\*\*' || { tail -60 "$name.log"; return 1; }
}
boot() { # name pattern, runtime (any iOS unless given): the newest matching simulator, alone and booted
  local id
  xcrun simctl shutdown all
  id=$(xcrun simctl list devices available -j | jq -r --arg want "$1" --arg runtime "${2:-iOS}" '[.devices | to_entries | sort_by(.key) | reverse[] | select(.key | contains($runtime)) | .value[] | select(.name | test($want))][0].udid // empty')
  [ -n "$id" ] || { xcrun simctl list devices available >&2; return 1; }
  if ! { limit 300 xcrun simctl boot "$id" >&2 && limit 600 xcrun simctl bootstatus "$id" -b >/dev/null; }; then
    echo "::error::The simulator never finished starting, so nothing below ran. Load: $(uptime)"
    limit 120 xcrun simctl shutdown all; return 1  # or it goes on starving the machine, and even the log is lost
  fi
  echo "$id" > "$RUNNER_TEMP/device"
}
# The first sound on a new simulator sometimes finds its audio service not answering, and the system then stops the app
# (AURemoteIO::Initialize, RPC timeout). Plays once and says what happened. The tests that follow get no second try.
wake() {
  local id pid
  id=$(cat "$RUNNER_TEMP/device")
  [ -d build/Build/Products/Debug-iphonesimulator/ShowShelf.app ] || xcodebuild build-for-testing -project ShowShelf.xcodeproj -scheme "$SCHEME" \
    -destination "id=$id" -derivedDataPath build CODE_SIGN_IDENTITY=- > wake-build.log || { grep error: wake-build.log; return 0; }
  limit 180 xcrun simctl install "$id" build/Build/Products/Debug-iphonesimulator/ShowShelf.app
  pid=$(limit 180 xcrun simctl launch "$id" com.timvbs.showshelf -demo YES -screen nowplaying | sed 's/.*: //')
  sleep 45
  if kill -0 "$pid" 2>/dev/null; then echo "WAKE: the first sound played, the app is still running"; else echo "WAKE: THE APP STOPPED at its first sound"; sleep 5; fi
  find ~/Library/Logs/DiagnosticReports -name 'ShowShelf*.ips' | while read -r f; do
    tail -n +2 "$f" | jq -r '"WAKE CRASH: \(.exception.type) \(.termination.indicator)", (.threads[.faultingThread].frames[:24][] | "WAKE CRASH:   \(.symbol // "?") \(.sourceFile // ""):\(.sourceLine // "")")'
    mkdir -p wake-crashes; mv "$f" wake-crashes/
  done
  xcrun simctl terminate "$id" com.timvbs.showshelf 2>/dev/null; return 0
}
# The first launches on a new simulator are slow enough to turn a tap into a long press (see CalmTests). A tap that
# does nothing after this is the app's fault, and fails.
calm() {
  limit 900 xcodebuild test -project ShowShelf.xcodeproj -scheme "$SCHEME" -destination "id=$(cat "$RUNNER_TEMP/device")" \
    -only-testing:ShowShelfUITests-iOS/CalmTests -derivedDataPath build CODE_SIGN_IDENTITY=- > calm.log 2>&1 || echo "CALM: could not be measured"
  grep 'CALM:' calm.log || tail -5 calm.log
}
