#!/usr/bin/env bash
set -euo pipefail

TSIC_PUBLIC_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

fail() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

required_projects=(
    tsic-game-coinfall
    tsic-game-pet-runner
    tsic-game-temple-runner
    tsic-game-tetris
    tsic-proj2-pet-protocol
    tsic-game-t1a-coin-rush
    tsic-game-world-ic-cup
    tsic-game-t3-g01-a-bit-nut-rush
    tsic-game-t3-g08-b-sky-unlock
    tsic-game-t4-a-last-signal
    tsic-game-t4-a-concept-02
    tsic-game-t4-a-spider-survival
    tsic-game-t4-b-dino-game
)

for project in "${required_projects[@]}"; do
    [[ -f "$TSIC_PUBLIC_ROOT/$project/README.md" ]] || fail "missing $project/README.md"
done

for path in \
    tsic-game-t1a-coin-rush/INTEGRATION_NOTES.md \
    tsic-game-t3-g01-a-bit-nut-rush/INTEGRATION_NOTES.md \
    tsic-game-t3-g08-b-sky-unlock/INTEGRATION_NOTES.md \
    tsic-game-t4-a-last-signal/INTEGRATION_NOTES.md \
    tsic-game-t4-a-concept-02/INTEGRATION_NOTES.md \
    tsic-game-t4-a-spider-survival/INTEGRATION_NOTES.md \
    tsic-game-t4-b-dino-game/INTEGRATION_NOTES.md; do
    [[ -f "$TSIC_PUBLIC_ROOT/$path" ]] || fail "missing lineage file: $path"
done

nested_git="$(find "$TSIC_PUBLIC_ROOT" -mindepth 2 -name .git -print -quit)"
[[ -z "$nested_git" ]] || fail "nested Git metadata found: $nested_git"

forbidden_file="$(find "$TSIC_PUBLIC_ROOT" -type f \( \
    -name '.DS_Store' -o -name '*.fs' -o -name '*.zip' -o \
    -name '*.gprj.user' -o -name '*.vcd' -o -name '*.fst' -o \
    -name '*.ghw' -o -name '*.pyc' -o -name 'a.out' \
\) -print -quit)"
[[ -z "$forbidden_file" ]] || fail "generated or private file found: $forbidden_file"

forbidden_dir="$(find "$TSIC_PUBLIC_ROOT" -mindepth 2 -type d \( \
    -name build -o -name impl -o -name release -o -name prebuilt -o \
    -name node_modules -o -name __pycache__ -o -name .user \
\) -print -quit)"
[[ -z "$forbidden_dir" ]] || fail "generated or private directory found: $forbidden_dir"

large_file="$(find "$TSIC_PUBLIC_ROOT" -path "$TSIC_PUBLIC_ROOT/.git" -prune -o -type f -size +50M -print -quit)"
[[ -z "$large_file" ]] || fail "file exceeds 50 MiB: $large_file"

if grep -IRnE --exclude-dir=.git \
    '(ghp_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|sk-[A-Za-z0-9]{20,}|BEGIN (RSA|OPENSSH|EC|PGP) PRIVATE KEY)' \
    "$TSIC_PUBLIC_ROOT" >/dev/null; then
    fail "possible credential or private key pattern found"
fi

private_user_path='/Users/'"ivesliu"
private_temp_path='/var/'"folders/"
if grep -IRnF --exclude-dir=.git "$private_user_path" "$TSIC_PUBLIC_ROOT" >/dev/null || \
   grep -IRnF --exclude-dir=.git "$private_temp_path" "$TSIC_PUBLIC_ROOT" >/dev/null; then
    fail "machine-specific private path found"
fi

printf 'PASS: public snapshot audit (%s projects)\n' "${#required_projects[@]}"
