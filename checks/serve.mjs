// A small static file server for previews and checks. It has no
// dependencies and is never deployed.
//
//   node checks/serve.mjs [dist|docs] [port]
//
// The site is served twice: at / as on a custom domain, and at
// /longevity-list-gleam/ as on a default GitHub Pages project address.

import fs from "node:fs";
import http from "node:http";
import path from "node:path";
import { fileURLToPath } from "node:url";

export const subpath = "/longevity-list-gleam/";

const types = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".png": "image/png",
  ".jpg": "image/jpeg",
  ".webp": "image/webp",
  ".woff2": "font/woff2",
  ".txt": "text/plain; charset=utf-8",
};

export function serve(directory, port = 0) {
  const base = path.resolve(directory);
  const server = http.createServer((request, response) => {
    let pathname = decodeURIComponent(new URL(request.url, "http://localhost").pathname);
    if (pathname.startsWith(subpath)) pathname = pathname.slice(subpath.length - 1);
    if (pathname.endsWith("/")) pathname += "index.html";
    const file = path.join(base, pathname);
    if (!file.startsWith(base + path.sep) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) {
      response.writeHead(404).end("Not found");
      return;
    }
    response.writeHead(200, { "content-type": types[path.extname(file)] ?? "application/octet-stream" });
    fs.createReadStream(file).pipe(response);
  });
  return new Promise((resolve) => {
    server.listen(port, "127.0.0.1", () => {
      resolve({ server, origin: `http://127.0.0.1:${server.address().port}` });
    });
  });
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
  const { origin } = await serve(path.join(root, process.argv[2] ?? "dist"), Number(process.argv[3] ?? 8000));
  console.log(`Serving at ${origin}/ and ${origin}${subpath}`);
}
