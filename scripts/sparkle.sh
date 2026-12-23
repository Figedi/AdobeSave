#!/bin/bash
set -euo pipefail
version=2.11.1
digest=d1ab0b72bb04127d1bc3c530a65521a69399149c772d18937e4b5a18a73ade98
mkdir -p build/vendor
cd build/vendor
curl -fsSL "https://github.com/sparkle-project/Sparkle/releases/download/$version/Sparkle-$version.tar.xz" -o Sparkle.tar.xz
echo "$digest  Sparkle.tar.xz" | shasum -a 256 -c -
mkdir -p Sparkle
tar -xf Sparkle.tar.xz -C Sparkle
touch Sparkle/.ready
