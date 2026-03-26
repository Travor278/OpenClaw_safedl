#!/usr/bin/env bash
set -euo pipefail

line='export PATH="$HOME/.npm-global/bin:$PATH"'

grep -qxF "$line" "$HOME/.bashrc" || echo "$line" >> "$HOME/.bashrc"
grep -qxF "$line" "$HOME/.profile" || echo "$line" >> "$HOME/.profile"

PATH="$HOME/.npm-global/bin:$PATH" openclaw --version
