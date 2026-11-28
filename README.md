# Longevity List

A static wellness product catalogue built in Gleam and Lustre. Browse 48 products and apps, compare prices, and check the evidence. Your shortlist is stored locally in your browser.

## Build and run

Requires Gleam 1.19 and Node.js with npm.

```sh
npm ci
npm run build
npm run preview
```

Run `npm test` for the Gleam tests. Run `npx playwright install chromium-headless-shell` once before running `npm run check` for browser checks.

`npm run build:docs` prepares the GitHub Pages publishing directory. Set `LONGEVITY_LIST_URL` for a different canonical URL and `LONGEVITY_LIST_CNAME` for a custom Pages domain.

## License

The original site code is available under the [MIT License](LICENSE). Product photographs, portraits, logos, and fonts retain their respective rights and licenses. The catalogue links to product sources and lists portrait credits.
