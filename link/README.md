# Planner link

A small private server for one person. It keeps the web, iPad and iPhone planners in step and reads WHOOP for them.

[![Deploy to Cloudflare](https://deploy.workers.cloudflare.com/button)](https://deploy.workers.cloudflare.com/?url=https://github.com/vigneshpullannagari-wq/myday/tree/planner/link)

After it deploys, open its address and press **Make it mine**. The page then shows what to do next.

`worker.js` is built from `src.js` with the QR code library [uqr](https://github.com/unjs/uqr) (MIT):
`npx esbuild src.js --bundle --format=esm --target=es2022 --outfile=worker.js`
