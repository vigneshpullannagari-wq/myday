#!/bin/sh
# Copies the web planner into the app and points it at the bundled font, so it opens offline.
# Usage: make-www.sh <folder with the web planner> <folder with the Geist font files>
set -e; cd "$(dirname "$0")"; rm -rf App/www; mkdir -p App/www/photos App/www/fonts
mkdir -p App/www/lib; cp "$1"/*.js "$1"/*.css "$1"/index.html App/www/; cp "$1"/lib/*.js App/www/lib/; cp "$1"/photos/*.jpg App/www/photos/
cp "$2"/geist-latin-wght-normal.woff2 "$2"/geist-latin-ext-wght-normal.woff2 App/www/fonts/
cat > App/www/fonts.css <<'C'
@font-face{font-family:Geist;font-weight:100 900;src:url(fonts/geist-latin-ext-wght-normal.woff2) format("woff2");unicode-range:U+0100-02BA,U+20A0-20C0,U+1E00-1E9F}
@font-face{font-family:Geist;font-weight:100 900;src:url(fonts/geist-latin-wght-normal.woff2) format("woff2");unicode-range:U+0000-00FF,U+0131,U+2000-206F,U+2190-2193,U+2212,U+2215}
C
sed -i.bak -e 's#<link rel="stylesheet" href="https://fonts.googleapis[^>]*>#<link rel="stylesheet" href="fonts.css">#' -e 's#width=device-width,initial-scale=1#width=device-width,initial-scale=1,maximum-scale=1,viewport-fit=cover#' App/www/index.html; rm App/www/index.html.bak
