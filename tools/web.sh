#!/bin/bash
# Builds the website from the same code as the app and puts it into a folder: tools/web.sh [folder] [more for flutter build].
# Without a folder it goes into site/, and is live after the next push. The files lie in w-<what they hold>/, so a phone never mixes two versions.
set -euo pipefail
cd "$(dirname "$0")/.."
to=${1:-site}; shift || true
flutter build web --release --wasm --no-web-resources-cdn "$@"
b=build/web
rm -rf $b/canvaskit/{chromium,webparagraph} $b/canvaskit/wimp.* $b/flutter_service_worker.js $b/.last_build_id
find $b -name '*.symbols' -delete -o -name '*.map' -delete
name=w-$(cd $b && find . -type f ! -name index.html ! -name start.js | sort | xargs sha256sum | sha256sum | cut -c1-8)
rm -rf "$to"/w-*
mkdir -p "$to/$name"
sed "s#\"flutter_bootstrap.js\"#\"$name/flutter_bootstrap.js\"#" $b/index.html > "$to/index.html"
mv $b/start.js "$to/start.js"
rm $b/index.html
cp -r $b/. "$to/$name/"
echo "$to/$name"
