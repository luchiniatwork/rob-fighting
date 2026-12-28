#!/bin/sh
# Linux: never run persistence tests against the player's saves.
set -eu
cd "$(dirname "$0")/.."
godot=${GODOT:-godot}
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
export XDG_DATA_HOME="$scratch/data"
export XDG_CONFIG_HOME="$scratch/config"
export XDG_CACHE_HOME="$scratch/cache"

run() {
    label=$1
    shift
    status=0
    "$godot" --headless --path . "$@" > "$scratch/log" 2>&1 || status=$?
    if [ -n "${ROB_TEST_LOGS:-}" ]; then
        cp "$scratch/log" "$ROB_TEST_LOGS/$label.log"
    fi
    # Godot can report a script error while still exiting with status zero.
    if [ "$status" -ne 0 ] || grep -Eq 'SCRIPT ERROR:|ERROR:|^FAIL ' "$scratch/log"; then
        tail -n 150 "$scratch/log"
        exit 1
    fi
    tail -n 1 "$scratch/log"
}

run import --editor --quit
run startup --quit-after 10
for suite in chassis live_geometry power combat combat_qa contacts workshop_rules stroke_clearance workshop_flow practice customization articulation road_test damage actuators build_qa free_library free_arena rivals terrain replay free_flow pit_school drills rendering audio desktop spanish \
    career career_slots career_tour career_events career_business career_office season_rules economy benchmark career_flow career_campaign release_qa; do
    printf '%s: ' "$suite"
    export XDG_DATA_HOME="$scratch/data/$suite"
    run "$suite" --fixed-fps 60 --script "res://tests/$suite.gd"
done
