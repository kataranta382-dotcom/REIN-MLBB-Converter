#!/usr/bin/env bash
set -euo pipefail

ROOT="${GITHUB_WORKSPACE:-$(cd "$(dirname "$0")/.." && pwd)}"
RUNTIME="${ROOT}/ios/Runtime"
FRAMEWORKS="${RUNTIME}/Frameworks"
SDKROOT="$(xcrun --sdk iphoneos --show-sdk-path)"
CC="$(xcrun --sdk iphoneos --find clang)"
CXX="$(xcrun --sdk iphoneos --find clang++)"
ASTCENC_VERSION="5.4.0"
ASTCENC_COMMIT="3ee54d103ca66a5b1f751ad49a4b8064235e2cf9"
BUILD_ROOT="${RUNNER_TEMP:-/tmp}/rein-texture-codecs"
CARGO_TARGET_DIR="${BUILD_ROOT}/cargo-target"
ASTC_SOURCE="${BUILD_ROOT}/astc-encoder"
ASTC_BUILD="${BUILD_ROOT}/astc-build"

mkdir -p "$FRAMEWORKS" "$BUILD_ROOT"
export SDKROOT
export CC_aarch64_apple_ios="$CC"
export CXX_aarch64_apple_ios="$CXX"
export CARGO_TARGET_AARCH64_APPLE_IOS_LINKER="$CC"
export CFLAGS_aarch64_apple_ios="-isysroot $SDKROOT -miphoneos-version-min=15.0"
export CXXFLAGS_aarch64_apple_ios="-isysroot $SDKROOT -miphoneos-version-min=15.0"
export CARGO_TARGET_DIR

echo "Testing the pinned decoder crate on the build host..."
cargo test --manifest-path "$ROOT/native/high_texture_decoder/Cargo.toml" --release

echo "Building HighTextureDecoder for aarch64-apple-ios..."
rustup target add aarch64-apple-ios
cargo build \
  --manifest-path "$ROOT/native/high_texture_decoder/Cargo.toml" \
  --release \
  --target aarch64-apple-ios

DECODER_DYLIB="$CARGO_TARGET_DIR/aarch64-apple-ios/release/libhigh_texture_decoder.dylib"
test -s "$DECODER_DYLIB"
DECODER_FRAMEWORK="$FRAMEWORKS/HighTextureDecoder.framework"
mkdir -p "$DECODER_FRAMEWORK/Resources"
cp "$DECODER_DYLIB" "$DECODER_FRAMEWORK/HighTextureDecoder"
install_name_tool -id "@rpath/HighTextureDecoder.framework/HighTextureDecoder" \
  "$DECODER_FRAMEWORK/HighTextureDecoder"
cat > "$DECODER_FRAMEWORK/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>HighTextureDecoder</string>
  <key>CFBundleIdentifier</key><string>com.rein.HighTextureDecoder</string>
  <key>CFBundleName</key><string>HighTextureDecoder</string>
  <key>CFBundlePackageType</key><string>FMWK</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleSupportedPlatforms</key><array><string>iPhoneOS</string></array>
  <key>CFBundleVersion</key><string>1</string>
  <key>CFBundleShortVersionString</key><string>1.0.1</string>
  <key>MinimumOSVersion</key><string>15.0</string>
</dict>
</plist>
PLIST
DECODER_CRATE="$(find "$HOME/.cargo/git/checkouts" -type f -path '*/LICENSE-MIT' | head -n 1 || true)"
DECODER_APACHE="$(find "$HOME/.cargo/git/checkouts" -type f -path '*/LICENSE-APACHE' | head -n 1 || true)"
if [ -n "$DECODER_CRATE" ]; then cp "$DECODER_CRATE" "$DECODER_FRAMEWORK/Resources/LICENSE-MIT"; fi
if [ -n "$DECODER_APACHE" ]; then cp "$DECODER_APACHE" "$DECODER_FRAMEWORK/Resources/LICENSE-APACHE"; fi

echo "Fetching Arm ASTC Encoder $ASTCENC_VERSION ($ASTCENC_COMMIT)..."
git clone --quiet --filter=blob:none --no-checkout https://github.com/ARM-software/astc-encoder.git "$ASTC_SOURCE"
git -C "$ASTC_SOURCE" checkout --quiet --detach "$ASTCENC_COMMIT"
ACTUAL_ASTC_COMMIT="$(git -C "$ASTC_SOURCE" rev-parse HEAD)"
test "$ACTUAL_ASTC_COMMIT" = "$ASTCENC_COMMIT"

echo "Building Arm ASTC Encoder core for iOS arm64..."
cmake -S "$ASTC_SOURCE" -B "$ASTC_BUILD" -G Ninja \
  -DCMAKE_SYSTEM_NAME=iOS \
  -DCMAKE_OSX_SYSROOT=iphoneos \
  -DCMAKE_OSX_ARCHITECTURES=arm64 \
  -DCMAKE_OSX_DEPLOYMENT_TARGET=15.0 \
  -DCMAKE_BUILD_TYPE=Release \
  -DASTCENC_ISA_NEON=ON \
  -DASTCENC_UNIVERSAL_BUILD=OFF \
  -DASTCENC_CLI=OFF \
  -DASTCENC_SHAREDLIB=OFF \
  -DASTCENC_WERROR=OFF
cmake --build "$ASTC_BUILD" --target astcenc-neon-static --parallel 4

ASTC_STATIC="$(find "$ASTC_BUILD" -name 'libastcenc-neon-static.a' -type f | head -n 1)"
test -s "$ASTC_STATIC"
ASTC_FRAMEWORK="$FRAMEWORKS/AstcEncoder.framework"
mkdir -p "$ASTC_FRAMEWORK/Resources"
xcrun --sdk iphoneos clang++ \
  -std=c++14 -O3 -arch arm64 \
  -isysroot "$SDKROOT" -miphoneos-version-min=15.0 \
  -I "$ASTC_SOURCE/Source" \
  "$ROOT/native/astc_encoder/astc_encoder_ffi.cpp" \
  "$ASTC_STATIC" -lc++ -lm -pthread \
  -dynamiclib \
  -Wl,-install_name,@rpath/AstcEncoder.framework/AstcEncoder \
  -o "$ASTC_FRAMEWORK/AstcEncoder"

cat > "$ASTC_FRAMEWORK/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>AstcEncoder</string>
  <key>CFBundleIdentifier</key><string>com.rein.AstcEncoder</string>
  <key>CFBundleName</key><string>AstcEncoder</string>
  <key>CFBundlePackageType</key><string>FMWK</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleSupportedPlatforms</key><array><string>iPhoneOS</string></array>
  <key>CFBundleVersion</key><string>1</string>
  <key>CFBundleShortVersionString</key><string>5.4.0</string>
  <key>MinimumOSVersion</key><string>15.0</string>
</dict>
</plist>
PLIST
cp "$ASTC_SOURCE/LICENSE.txt" "$ASTC_FRAMEWORK/Resources/ARM-ASTC-Encoder-LICENSE.txt"

file "$DECODER_FRAMEWORK/HighTextureDecoder" "$ASTC_FRAMEWORK/AstcEncoder"
lipo -info "$DECODER_FRAMEWORK/HighTextureDecoder"
lipo -info "$ASTC_FRAMEWORK/AstcEncoder"
nm -gU "$DECODER_FRAMEWORK/HighTextureDecoder" | grep -q '_mlbb_texture_decode'
nm -gU "$ASTC_FRAMEWORK/AstcEncoder" | grep -q '_mlbb_astc_encode_rgba_profile'
# The frameworks are copied into the app archive by XcodeGen. The post-archive
# signing step applies an ad-hoc framework signature, matching the installable
# Build #1300 runtime layout while leaving the main app unsigned for sideloading.
echo "REIN IOS TEXTURE CODECS BUILT AND VERIFIED (ready for post-archive ad-hoc signing): arm64 decoder + ASTC encoder."

