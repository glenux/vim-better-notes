#!/bin/sh
# Run from the repository root, passing the editor and its headless arguments.
set -eu
: "${VIM_MISC_PATH:?Set VIM_MISC_PATH to the vim-misc checkout}"
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT

for scenario in legacy inert base lower slash both restart retitled-on-disk \
    link-retitled-on-disk link-path-collision legacy-link-path-collision \
    delete-retitled-on-disk read-replacement delete-replacement disabled-after \
    environment explicit disabled-template missing; do
    log="$root/$scenario.log"
    if NOTES_TEST_ROOT="$root" NOTES_TEST_CASE="$scenario" \
        "$@" -S test/slug-integration.vim >"$log" 2>&1; then
        printf 'PASS %s\n' "$scenario"
    else
        cat "$log"
        exit 1
    fi
done
