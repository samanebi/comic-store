#!/bin/sh
# Gets Google's decision model (165 MB, Apache 2.0). It is too big for the repository.
# Xcode runs this in every build and puts the model into the app. You can also run it yourself.
# Without the model the game still runs, with the old random days and the full shop. So a build without internet only gives a warning.
F=embeddinggemma-2-text-270m.litertlm
SUM=2d079ee2f6f066b1f368e8d7c819f55214eaef1d0513b312321901f30ab286fb
URL="https://huggingface.co/litert-community/embeddinggemma-2-text-270m-litert-lm/resolve/main/$F"
DIR="${SRCROOT:-$(cd "$(dirname "$0")" && pwd)}/Model"
ok() { [ -f "$1" ] && [ "$(shasum -a 256 "$1" | cut -d' ' -f1)" = "$SUM" ]; }
fail() { if [ -n "$TARGET_BUILD_DIR" ]; then echo "warning: $1 The game is built without its director. The next build tries again."; exit 0; fi; echo "$1" >&2; exit 1; }

mkdir -p "$DIR" || fail "There is no folder for the model."
if ! ok "$DIR/$F"; then
    echo "Downloading the model (165 MB). This happens only once."
    for try in 1 2; do
        # A download that was interrupted goes on where it stopped. (No --retry: with it, curl on macOS says 0 even when it failed.)
        curl -L --fail --silent --show-error --connect-timeout 15 -C - -o "$DIR/$F" "$URL"
        case $? in 0|22|33|36) ;; *) fail "The model could not be downloaded." ;; esac
        ok "$DIR/$F" && break
        rm -f "$DIR/$F"          # what was there is broken, so the second try begins again
    done
    ok "$DIR/$F" || fail "The server did not send the right model."
fi
if [ -n "$TARGET_BUILD_DIR" ]; then
    TO="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH/$F"
    cmp -s "$DIR/$F" "$TO" || { rm -f "$TO"; cp -c "$DIR/$F" "$TO" 2>/dev/null || cp "$DIR/$F" "$TO" || fail "The model could not be copied into the app."; }
fi
echo "The model is here."
