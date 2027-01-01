#!/bin/sh
# Copies the web planner into the app with its fonts, so it opens offline.
# Usage: make-www.sh <folder with the web planner> <folder with the font files, named like figtree-latin-wght-normal.woff2>
set -e; cd "$(dirname "$0")"; rm -rf App/www; mkdir -p App/www/photos App/www/fonts
cp "$1"/*.js "$1"/*.css "$1"/index.html App/www/; cp "$1"/photos/*.jpg App/www/photos/; : > App/www/fonts.css
for f in "figtree:Figtree" "manrope:Manrope" "dm-sans:DM Sans" "newsreader:Newsreader"; do k=${f%%:*}; n=${f#*:}
  cp "$2"/$k-latin-wght-normal.woff2 "$2"/$k-latin-ext-wght-normal.woff2 App/www/fonts/
  cat >> App/www/fonts.css <<C
@font-face{font-family:"$n";font-weight:100 900;src:url(fonts/$k-latin-ext-wght-normal.woff2) format("woff2");unicode-range:U+0100-02BA,U+20A0-20C0,U+1E00-1E9F}
@font-face{font-family:"$n";font-weight:100 900;src:url(fonts/$k-latin-wght-normal.woff2) format("woff2");unicode-range:U+0000-00FF,U+0131,U+2000-206F,U+2190-2193,U+2212,U+2215}
C
done
sed -i.bak -e 's#<link rel="stylesheet" href="https://fonts.googleapis[^>]*>#<link rel="stylesheet" href="fonts.css">#' -e 's#width=device-width,initial-scale=1#width=device-width,initial-scale=1,maximum-scale=1,viewport-fit=cover#' App/www/index.html; rm App/www/index.html.bak
