#!/bin/zsh
# Tests for the code that handles outside input. Needs only the Xcode command line tools.
set -e
cd "${0:A:h}/.."
mkdir -p tests/build
swiftc -swift-version 5 -o tests/build/run tests/main.swift mac/Parsing.swift mac/Picture.swift
tests/build/run "$PWD"
