# Longevity List

A single-page catalogue of practical products for sleep, training, and everyday health. Product cards link to evidence and show where an expert recommended a product, used it, or discussed the general approach.

The site is written in [Gleam](https://gleam.run) with the [Lustre](https://lustre.build) framework and compiles to JavaScript. The catalogue, the filtering, the shortlist and the page itself are Gleam. A small JavaScript file (`src/longevity_list/browser_ffi.mjs`) reaches the browser APIs Gleam can't: the page address, storage, dialogs and focus. The build also runs the Gleam view once to prerender the page, so the catalogue is readable before the script loads and without scripts at all.

## Build

You need [Gleam](https://gleam.run/getting-started/installing/) 1.19 or newer and Node.js 22 or newer.

```sh
npm ci
npm run build
```

This writes the complete static site to `dist/`: `index.html`, `app.js`, `social-card.jpg`, and the `images/`, `portraits/` and `fonts/` folders. There is no server component. Every address in the page is relative, so the same output works at the root of a domain and under a project path such as `https://vicpitic.github.io/longevity-list-gleam/`.

Two environment variables adjust the build:

| Variable | Effect | Default |
| --- | --- | --- |
| `LONGEVITY_LIST_URL` | Public address used in the canonical link and the social preview tags | `https://longevity.vic.ceo/` |
| `LONGEVITY_LIST_CNAME` | Writes a `CNAME` file so GitHub Pages serves the site on that domain | not written |

To look at the result, run `npm run preview` and open <http://127.0.0.1:8000/>. The preview also serves the site under `/longevity-list-gleam/`.

## Publish on GitHub Pages

Pick one of these. Both publish plain files from a branch.

**From `/docs`.** Run `npm run build:docs`, commit the `docs/` folder, and set Pages to deploy from the `main` branch and the `/docs` folder.

**From the root of a branch.** Run `npm run build` and commit the contents of `dist/` at the root of the publishing branch.

For the custom domain, build with `LONGEVITY_LIST_CNAME=longevity.vic.ceo`. For the default project address, build with `LONGEVITY_LIST_URL=https://vicpitic.github.io/longevity-list-gleam/` so the social preview points at the right place.

## Check

```sh
npm test                               # Gleam unit tests for the catalogue logic
npx playwright install chromium-headless-shell   # once
npm run check                          # browser checks against dist/
```

The browser checks run every flow on a desktop and a phone viewport, at the root of a domain and under a project path: the priority sections, category filters, search, sorting, product details, expert portraits, the shortlist, links and shortlists saved by the previous version of the site, and the page without scripts.

## Edit the catalogue

| To change | Edit |
| --- | --- |
| Products, evidence and expert sources | `src/longevity_list/products.gleam` |
| Categories, shelves, portraits and credentials | `src/longevity_list/catalogue.gleam` |
| Filtering, search, sorting and the page address | `src/longevity_list/browse.gleam` |
| The shortlist and its budget | `src/longevity_list/shortlist.gleam` |
| The page | `src/longevity_list/view.gleam` |
| State and what changes it | `src/longevity_list/app.gleam` |
| Styles, icons and metadata | `web/index.html` |

A product's photo is `static/images/<id>.png`, a PNG with a transparent background. Record its pixel size in the product's `photo` field. The compiler checks the rest: a product can't be added without a category, a shelf, a price and its evidence.

Shortlists are stored in the browser under the key `everyday-goods-shortlist-v1`, and the filter lives in the `category`, `q` and `sort` address parameters. Both match the previous version of the site, so saved shortlists and shared links keep working.

## License

The site's code and catalogue text are available under the [MIT License](LICENSE). Product photographs, portraits, logos, trademarks, and fonts retain their respective rights and licenses. Font licenses are in `static/fonts/`. The site lists its portrait credits in the footer and links each product to its manufacturer or distributor.
