#!/bin/zsh
set -eu
cd "${0:A:h}"
make test build "$@"
echo "$PWD/build/AdobeSave.app"
