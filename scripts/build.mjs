// Builds the static site: node scripts/build.mjs [dist|docs]
//
// 1. Compiles the Gleam sources to JavaScript.
// 2. Prerenders the page with the same Gleam view the browser runs.
// 3. Bundles the browser entry point into one script.
// 4. Writes index.html and copies everything in static/ beside it.
//
// LONGEVITY_LIST_URL sets the public address used in the canonical link and
// the social preview tags. LONGEVITY_LIST_CNAME, when set, writes a CNAME
// file so GitHub Pages serves the site on that custom domain.

import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { build } from "esbuild";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const outputs = ["dist", "docs"];
const target = process.argv[2] ?? "dist";
if (!outputs.includes(target)) {
  console.error(`Unknown output "${target}". Use one of: ${outputs.join(", ")}.`);
  process.exit(1);
}
const out = path.join(root, target);
const siteUrl =
  (process.env.LONGEVITY_LIST_URL ?? "https://longevity.vic.ceo/").replace(/\/+$/, "") + "/";
const compiled = path.join(root, "build/dev/javascript/longevity_list");

execFileSync("gleam", ["build", "--target", "javascript"], { cwd: root, stdio: "inherit" });

const { html } = await import(pathToFileURL(path.join(compiled, "longevity_list/prerender.mjs")));
const app = html();

fs.rmSync(out, { recursive: true, force: true });
fs.mkdirSync(out, { recursive: true });
fs.cpSync(path.join(root, "static"), out, { recursive: true });

await build({
  stdin: {
    contents: 'import { main } from "./longevity_list.mjs";\nmain();\n',
    resolveDir: compiled,
  },
  bundle: true,
  minify: true,
  format: "esm",
  target: "es2020",
  legalComments: "none",
  outfile: path.join(out, "app.js"),
});

// The version in the script address changes whenever the script does, so
// browsers never run a stale script against a new page.
const script = fs.readFileSync(path.join(out, "app.js"));
const version = createHash("sha256").update(script).digest("hex").slice(0, 10);

// Function replacements, so "$" in the content is never read as a pattern.
const page = fs
  .readFileSync(path.join(root, "web/index.html"), "utf8")
  .replaceAll("__SITE_URL__", () => siteUrl)
  .replace("__SCRIPT__", () => `app.js?v=${version}`)
  .replace("__APP__", () => app);
fs.writeFileSync(path.join(out, "index.html"), page);

if (process.env.LONGEVITY_LIST_CNAME) {
  fs.writeFileSync(path.join(out, "CNAME"), process.env.LONGEVITY_LIST_CNAME.trim() + "\n");
}

// Every file the page points at must exist in the output.
const missing = [...page.matchAll(/(?:src|href)="((?:images|portraits|fonts)\/[^"]+)"/g)]
  .map((match) => match[1])
  .filter((file) => !fs.existsSync(path.join(out, file)));
if (missing.length) {
  console.error(`Missing files:\n  ${[...new Set(missing)].join("\n  ")}`);
  process.exit(1);
}

const products = (app.match(/<article /g) ?? []).length;
const size = (file) => `${(fs.statSync(path.join(out, file)).size / 1024).toFixed(0)} KB`;
console.log(
  `Built ${target}/ for ${siteUrl}: ${products} products, index.html ${size("index.html")}, app.js ${size("app.js")}`,
);
