#!/usr/bin/env bash
# Builds the Flutter web app for https://gta-gas.ca/booking/app/ and stages it
# under the Firebase Hosting public directory.
#
# `public/booking/index.html` is the marketing shell (site header, footer and
# the app-download prompt) that embeds this build in an iframe on desktop, so
# the build lives one level deeper and only `public/booking/app/` is replaced.
# The site's own files are left untouched.
set -euo pipefail
cd "$(dirname "$0")/.."

flutter build web \
  --release \
  --base-href /booking/app/ \
  --dart-define=USE_FIREBASE_EMULATOR=false

rm -rf public/booking/app
mkdir -p public/booking/app
cp -R build/web/. public/booking/app/

cat <<'DONE'

Staged build/web into public/booking/app/. Deploy with:

  firebase deploy --only hosting --project bserv-512916

DONE
