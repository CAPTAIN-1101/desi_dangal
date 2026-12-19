#!/bin/bash
set -e

FLUTTER_VERSION="3.47.8"

echo "Installing Flutter..."

if [ ! -d "/tmp/flutter" ]; then
  git clone https://github.com/flutter/flutter.git \
    --depth 1 \
    --branch "$FLUTTER_VERSION" \
    /tmp/flutter
fi

export PATH="/tmp/flutter/bin:$PATH"

flutter --version
flutter pub get

echo "Building Flutter Web..."

flutter build web --release

test -f build/web/flutter_bootstrap.js

echo "Build completed successfully!"