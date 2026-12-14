#!/usr/bin/env bash
# Runs the Flutter test suite with the bundled Linux native plugins on the
# dynamic loader path.
#
# `flutter_qjs` loads `libflutter_qjs_plugin.so` through FFI at test time, and
# that library is only produced by `fvm flutter build linux`. Without it on the
# loader path every `js_*` test dies with:
#
#   Failed to load dynamic library 'libflutter_qjs_plugin.so'
#
# which looks like 34 unrelated failures. Build once, then run tests through
# this script (extra arguments are forwarded to `flutter test`).
#
#   fvm flutter build linux --debug
#   tool/test.sh                       # whole suite
#   tool/test.sh test/app_shell        # one directory
set -euo pipefail

cd "$(dirname "$0")/.."

lib_dir="build/linux/x64/debug/bundle/lib"
if [[ -d "$lib_dir" ]]; then
  export LD_LIBRARY_PATH="$PWD/$lib_dir${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
else
  echo "warning: $lib_dir is missing; js tests will fail to load their plugin." >&2
  echo "         run: fvm flutter build linux --debug" >&2
fi

exec fvm flutter test --no-pub "$@"
