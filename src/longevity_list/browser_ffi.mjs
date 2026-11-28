// The few browser APIs the Gleam code can't reach on its own. Each function
// is typed in browser.gleam. None of them touch the browser until called, so
// the same modules can be loaded in Node to prerender the page.

export function locationSearch() {
  return globalThis.location?.search ?? "";
}

export function replaceQuery(query) {
  try {
    const url = new URL(location.href);
    url.search = query;
    history.replaceState(null, "", url);
  } catch {}
}

export function onHistoryChange(callback) {
  addEventListener("popstate", () => callback(location.search));
}

export function readStore(key) {
  try {
    return localStorage.getItem(key) ?? "";
  } catch {
    return "";
  }
}

export function writeStore(key, value) {
  try {
    localStorage.setItem(key, value);
  } catch {}
}

const enterFrames = {
  rise: [
    { opacity: 0.5, transform: "translateY(7px) scale(.99)" },
    { opacity: 1, transform: "translateY(0) scale(1)" },
  ],
  slide: [
    { opacity: 0.6, transform: "translateX(22px)" },
    { opacity: 1, transform: "translateX(0)" },
  ],
};

export function showModal(id, entrance, animate) {
  const panel = document.getElementById(id);
  if (!panel || panel.open) return;
  panel.showModal();
  if (!animate || matchMedia("(prefers-reduced-motion: reduce)").matches) return;
  panel.animate(enterFrames[entrance], {
    duration: 220,
    easing: "cubic-bezier(.16, 1, .3, 1)",
  });
}

export function closeDialog(id) {
  document.getElementById(id)?.close();
}

export function focus(selector) {
  document.querySelector(selector)?.focus();
}

// Focuses the match at `index`, or the last match before it. With no match
// at all, focuses `fallback`.
export function focusNth(selector, index, fallback) {
  const matches = document.querySelectorAll(selector);
  const target = matches[Math.min(index, matches.length - 1)];
  (target ?? document.querySelector(fallback))?.focus();
}

export function scrollToStart(selector) {
  const element = document.querySelector(selector);
  if (element) element.scrollLeft = 0;
}

export function removeChildren(selector) {
  document.querySelector(selector)?.replaceChildren();
}
