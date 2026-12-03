#!/usr/bin/env bash
# Puts a "hanabi" command in ~/.local/bin that runs this folder's game.
set -e
dir=$(cd "$(dirname "$0")" && pwd)
bin=${PREFIX:-$HOME/.local/bin}
mkdir -p "$bin"
ln -sf "$dir/hanabi.sh" "$bin/hanabi"
echo "Installed: $bin/hanabi"
case ":$PATH:" in
*":$bin:"*) ;;
*) echo "Add this to your shell config so the command is found:  export PATH=\"$bin:\$PATH\"" ;;
esac
