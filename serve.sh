#!/bin/sh
# usage: ./serve.sh [port]
cd "$(dirname "$0")" && exec python3 -m http.server "${1:-8850}" --bind 127.0.0.1
