#!/bin/bash
# Builds the browser copy of the engine into web/engine.wasm. Needs a Swift toolchain with the matching wasm SDK.
set -e; cd "$(dirname "$0")/.."
sdk=$(swift sdk list | grep wasm | grep -v embedded | head -1)
exports=(); for f in ss_alloc ss_free ss_reset ss_audio ss_file ss_sample ss_sort ss_copy_output; do exports+=(-Xlinker "--export=$f"); done
swift build -c release --swift-sdk "$sdk" --product ShowKitWasm --scratch-path .build/web -Xswiftc -Osize "${exports[@]}" -Xlinker --strip-all
cp .build/web/release/ShowKitWasm.wasm web/engine.wasm; ls -la web/engine.wasm
