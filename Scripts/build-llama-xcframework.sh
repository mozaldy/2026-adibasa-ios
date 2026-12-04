#!/usr/bin/env bash
# Reproducible build script for Vendor/llama.xcframework (ios-arm64 + ios-arm64-simulator)
# Supports Gemma 4 + PLE + IQ4_XS with embedded Metal library & Accelerate BLAS.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LLAMA_REF="${1:-72a780e}"
WORK_DIR="$(mktemp -d /tmp/llama-xcframework-XXXXXX)"

cleanup() {
    rm -rf "${WORK_DIR}"
}
trap cleanup EXIT

echo "Cloning ggml-org/llama.cpp (${LLAMA_REF})..."
git clone --depth 1 https://github.com/ggml-org/llama.cpp.git "${WORK_DIR}/llama.cpp"
cd "${WORK_DIR}/llama.cpp"

# Build arm64 slices for both iOS device and Apple Silicon iOS simulator
sed -i '' 's/archs="arm64 x86_64"/archs="arm64"/g; s/CMAKE_OSX_ARCHITECTURES="arm64;x86_64"/CMAKE_OSX_ARCHITECTURES="arm64"/g; s/IOS_MIN_OS_VERSION=16.4/IOS_MIN_OS_VERSION=18.0/g' build-xcframework.sh

./build-xcframework.sh ios-sim ios-device

mkdir -p "${REPO_ROOT}/Vendor"
rm -rf "${REPO_ROOT}/Vendor/llama.xcframework"
xcodebuild -create-xcframework \
    -framework "${WORK_DIR}/llama.cpp/build-ios-device/framework/llama.framework" \
    -framework "${WORK_DIR}/llama.cpp/build-ios-sim/framework/llama.framework" \
    -output "${REPO_ROOT}/Vendor/llama.xcframework"

echo "Built ${REPO_ROOT}/Vendor/llama.xcframework successfully."
du -sh "${REPO_ROOT}/Vendor/llama.xcframework"
