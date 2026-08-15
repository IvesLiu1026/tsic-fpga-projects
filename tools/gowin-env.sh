#!/usr/bin/env bash

if [ -z "${GOWIN_HOME:-}" ]; then
    for tsic_gowin_candidate in \
        "$HOME/Applications/GowinIDE.app/Contents/Resources/Gowin_EDA" \
        "/Applications/GowinIDE.app/Contents/Resources/Gowin_EDA"; do
        if [ -x "$tsic_gowin_candidate/IDE/bin/gw_sh" ]; then
            export GOWIN_HOME="$tsic_gowin_candidate"
            break
        fi
    done
    unset tsic_gowin_candidate
fi

# Append these directories. Gowin Programmer ships private helper executables
# such as python3, so prepending it can shadow working Homebrew/OSS CAD tools.
if [ -n "${GOWIN_HOME:-}" ] && [ -d "$GOWIN_HOME" ]; then
    export PATH="$PATH:$GOWIN_HOME/IDE/bin:$GOWIN_HOME/Programmer/bin"
fi
