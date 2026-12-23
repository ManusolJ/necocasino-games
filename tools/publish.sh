#!/usr/bin/env bash
# Uploads the build in build/ to the games host (docs/release.md, "Where builds live"). Run by the
# release workflow, which sets BUCKET, VERSION, GODOT_VERSION and the AWS_* variables.
set -euo pipefail
cd "$(dirname "$0")/.."

FOREVER="public, max-age=31536000, immutable"
A_DAY="public, max-age=86400"
A_MINUTE="public, max-age=60"

# upload <file> <path in the bucket> <content type> <cache-control>
upload() {
	aws s3 cp "$1" "$BUCKET/$2" --content-type "$3" --cache-control "$4" --no-progress
}

if [ -n "$(aws s3 ls "$BUCKET/player/$VERSION/")" ]; then
	echo "$VERSION is already published, and browsers keep it forever: tag a new version." >&2
	exit 1
fi

# Every build of one Godot version has the same engine. The .wasm goes last, so finding it means
# that the whole engine is there.
engine="engine/$GODOT_VERSION"
if [ -z "$(aws s3 ls "$BUCKET/$engine/index.wasm")" ]; then
	for script in index.js index.audio.worklet.js index.audio.position.worklet.js; do
		upload "build/$script" "$engine/$script" text/javascript "$FOREVER"
	done
	upload build/index.wasm "$engine/index.wasm" application/wasm "$FOREVER"
fi

upload build/index.pck "player/$VERSION/index.pck" application/octet-stream "$FOREVER"
upload build/index.html "player/$VERSION/index.html" "text/html; charset=utf-8" "$FOREVER"

for art in games/*/art.svg; do
	kind="$(basename "$(dirname "$art")")"
	upload "$art" "$kind/art.svg" image/svg+xml "$A_DAY"
done

# Last, so the site never opens a half-uploaded build.
protocol="$(sed -n 's/^const VERSION: int = \([0-9]*\)$/\1/p' core/protocol.gd)"
printf '{ "version": "%s", "protocol": %d }\n' "$VERSION" "$protocol" >build/current.json
upload build/current.json player/current.json application/json "$A_MINUTE"
