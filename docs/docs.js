document.documentElement.classList.add("js");

const menuButton = document.querySelector(".menu-toggle");
const sidebar = document.querySelector(".sidebar");
const active = sidebar.querySelector('[aria-current="page"]');
const main = document.querySelector("main");
const mobile = matchMedia("(max-width: 760px)");
const navIcons = [
  "M5 4h14v16H5zM8 8h8m-8 4h8m-8 4h5",
  "M3 5h18v14H3zM9 5v14",
  "M4 6h16M4 12h16M4 18h16M8 4v4m8 2v4m-6 2v4",
  "M3 4h18v13H3zM8 21h8m-4-4v4",
  "M4 5h16v11H9l-5 4zM8 9h8m-8 3h5",
  "M4 7h16M4 17h16M9 4v6m6 4v6",
];
for (const [position, heading] of [...sidebar.querySelectorAll(".nav-group > p")].entries()) {
  const icon = document.createElementNS("http://www.w3.org/2000/svg", "svg");
  icon.setAttribute("viewBox", "0 0 24 24");
  icon.setAttribute("width", "15");
  icon.setAttribute("height", "15");
  icon.setAttribute("fill", "none");
  icon.setAttribute("stroke", "currentColor");
  icon.setAttribute("stroke-width", "1.6");
  icon.setAttribute("aria-hidden", "true");
  const path = document.createElementNS(icon.namespaceURI, "path");
  path.setAttribute("d", navIcons[position]);
  icon.append(path);
  heading.prepend(icon);
}

const scrollKey = "lunar.sidebar-navigation";
sidebar.addEventListener("click", (event) => {
  const link = event.target.closest("a");
  if (!link || event.defaultPrevented || event.button !== 0 || event.altKey ||
      event.ctrlKey || event.metaKey || event.shiftKey || link.target || link.hash ||
      link.href === location.href) return;
  try {
    sessionStorage.setItem(scrollKey, JSON.stringify({
      target: link.href,
      page: scrollY,
      sidebar: sidebar.scrollTop,
    }));
  } catch {
    // Navigation still works when storage is unavailable.
  }
});

let navigationScroll;
try {
  const saved = JSON.parse(sessionStorage.getItem(scrollKey));
  sessionStorage.removeItem(scrollKey);
  if (saved?.target === location.href &&
      performance.getEntriesByType("navigation")[0]?.type === "navigate") {
    navigationScroll = saved;
    addEventListener("load", () => {
      scrollTo(0, saved.page);
      sidebar.scrollTop = saved.sidebar;
    }, { once: true });
  }
} catch {
  // Use the browser's default scroll position.
}
const menuBackdrop = document.createElement("button");
menuBackdrop.type = "button";
menuBackdrop.className = "menu-backdrop";
menuBackdrop.setAttribute("aria-label", "Close navigation");
menuBackdrop.hidden = true;
sidebar.before(menuBackdrop);

function closeMenu() {
  sidebar.classList.remove("is-open");
  menuButton.setAttribute("aria-expanded", "false");
  menuBackdrop.hidden = true;
}

function revealActivePage() {
  if (!active) return;
  const menuBounds = sidebar.getBoundingClientRect();
  const linkBounds = active.getBoundingClientRect();
  if (linkBounds.bottom > menuBounds.bottom) {
    sidebar.scrollTop += linkBounds.bottom - menuBounds.bottom + 12;
  }
}

menuButton.addEventListener("click", () => {
  const open = sidebar.classList.toggle("is-open");
  menuButton.setAttribute("aria-expanded", String(open));
  menuBackdrop.hidden = !open;
  if (mobile.matches && open) (active || sidebar.querySelector("a"))?.focus({ preventScroll: true });
  if (open && navigationScroll) {
    sidebar.scrollTop = navigationScroll.sidebar;
    navigationScroll = undefined;
  } else if (open) revealActivePage();
});
menuBackdrop.addEventListener("click", () => {
  closeMenu();
  menuButton.focus();
});
mobile.addEventListener("change", closeMenu);
if (!navigationScroll) revealActivePage();

const luaTokens = /(?<comment>--\[(?<commentEquals>=*)\[[\s\S]*?\]\k<commentEquals>\]|--[^\n]*)|(?<string>"(?:[^"\\]|\\[\s\S])*"|'(?:[^'\\]|\\[\s\S])*'|\[(?<stringEquals>=*)\[[\s\S]*?\]\k<stringEquals>\])|(?<number>\b(?:0[xX][\da-fA-F_]+|0[bB][01_]+|\d[\d_]*(?:\.\d[\d_]*)?(?:[eE][+-]?\d[\d_]*)?)\b)|(?<keyword>\b(?:and|break|continue|do|else|elseif|end|export|false|for|function|if|in|local|nil|not|or|repeat|return|then|true|type|until|while)\b)|(?<call>\b[A-Za-z_]\w*(?=\s*\())|\b[A-Za-z_]\w*/g;

function highlightLua(code, source) {
  const tokens = document.createDocumentFragment();
  let cursor = 0;
  for (const match of source.matchAll(luaTokens)) {
    tokens.append(source.slice(cursor, match.index));
    const style = ["comment", "string", "number", "keyword", "call"].find((name) => match.groups[name]);
    if (style) {
      const token = document.createElement("span");
      token.className = "lua-" + style;
      token.textContent = match[0];
      tokens.append(token);
    } else {
      tokens.append(match[0]);
    }
    cursor = match.index + match[0].length;
  }
  tokens.append(source.slice(cursor));
  code.replaceChildren(tokens);
}

async function copyCode(source) {
  try {
    await navigator.clipboard.writeText(source);
    return true;
  } catch {
    const previousFocus = document.activeElement;
    const field = document.createElement("textarea");
    field.className = "clipboard-field";
    field.value = source;
    document.body.append(field);
    field.select();
    try {
      return document.execCommand("copy");
    } finally {
      field.remove();
      previousFocus?.focus({ preventScroll: true });
    }
  }
}

function markCode(code, source) {
  code.textContent = source;
  highlightLua(code, source);
}

for (const code of document.querySelectorAll("pre > code.language-lua")) {
  markCode(code, code.textContent);
  const pre = code.parentElement;
  const block = document.createElement("div");
  block.className = "code-block";
  pre.before(block);
  block.append(pre);

  const button = document.createElement("button");
  button.type = "button";
  button.className = "copy-button";
  button.textContent = "Copy";
  button.setAttribute("aria-label", "Copy Lua code");
  const status = document.createElement("span");
  status.className = "clipboard-status";
  status.setAttribute("role", "status");
  button.addEventListener("click", async () => {
    const copied = await copyCode(code.textContent);
    button.textContent = copied ? "Copied" : "Retry";
    status.textContent = copied ? "Lua code copied." : "Copy failed. Try again or select the code manually.";
  });
  const tabs = block.closest(".loader-example")?.querySelector(".loader-tabs");
  if (tabs) tabs.append(button);
  else block.append(button);
  block.append(status);
}

for (const example of document.querySelectorAll(".loader-example")) {
  const code = example.querySelector("code.language-lua");
  const shared = example.querySelector("template.snippet").content.textContent;
  const note = example.querySelector(".loader-note");
  const remoteNote = note.textContent;
  function showLoader(value) {
    const loader = example.querySelector("template." + value).content.textContent;
    markCode(code, loader.trimEnd() + "\n\n" + shared);
    if (value === "local") {
      note.innerHTML = 'Requires <code>readfile</code>. Keep <code>src/init.luau</code> at that relative path in your host workspace.';
    } else {
      note.textContent = remoteNote;
    }
  }
  for (const choice of example.querySelectorAll('input[type="radio"]')) {
    choice.addEventListener("change", () => {
      showLoader(choice.value);
      example.querySelector(".copy-button").textContent = "Copy";
      example.querySelector(".clipboard-status").textContent = "";
    });
  }
  showLoader(example.querySelector("input:checked").value);
}

const pager = main.querySelector(".pager");
const orderedPages = [...sidebar.querySelectorAll("a")];
const pageIndex = orderedPages.indexOf(active);
if (pager || pageIndex > 0) {
  const navigation = pager || main.appendChild(document.createElement("footer"));
  navigation.className = "pager";
  navigation.replaceChildren();
  for (const [offset, direction, arrow] of [[-1, "Previous", "←"], [1, "Next", "→"]]) {
    const page = orderedPages[pageIndex + offset];
    if (!page) continue;
    const link = document.createElement("a");
    const label = document.createElement("span");
    const title = document.createElement("strong");
    link.href = page.getAttribute("href");
    link.className = offset < 0 ? "previous" : "next";
    label.textContent = direction;
    title.textContent = offset < 0 ? arrow + " " + page.textContent : page.textContent + " " + arrow;
    link.append(label, title);
    navigation.append(link);
  }
}

const outline = [...document.querySelectorAll(".outline a")];
if (outline.length) {
  const sections = outline.map((link) => document.getElementById(link.hash.slice(1)));
  let pending = false;
  function highlightSection() {
    pending = false;
    let current = 0;
    for (const [index, section] of sections.entries()) {
      if (section.getBoundingClientRect().top <= 130) current = index;
    }
    if (scrollY > 0 && innerHeight + scrollY >= document.documentElement.scrollHeight - 4) {
      current = sections.length - 1;
    }
    for (const [index, link] of outline.entries()) {
      if (index === current) link.setAttribute("aria-current", "location");
      else link.removeAttribute("aria-current");
    }
  }
  addEventListener("scroll", () => {
    if (pending) return;
    pending = true;
    requestAnimationFrame(highlightSection);
  }, { passive: true });
  highlightSection();
}

const pageAction = document.createElement("button");
pageAction.className = "page-copy";
pageAction.type = "button";
pageAction.textContent = "Copy page";
main.querySelector("h1").before(pageAction);
function markdownText(element) {
  const markdown = element.cloneNode(true);
  for (const link of markdown.querySelectorAll("a")) {
    link.replaceWith("[" + link.textContent.trim() + "](" + link.getAttribute("href") + ")");
  }
  for (const code of markdown.querySelectorAll("code")) {
    code.replaceWith("\x60" + code.textContent + "\x60");
  }
  return markdown.textContent.trim();
}

pageAction.addEventListener("click", async () => {
  const chunks = [...main.querySelectorAll("h1, h2, p, dt, dd, li, pre > code, table, .guide-list")]
    .filter((part) => !part.closest(".pager, th, td"))
    .map((part) => {
      if (part.matches("table")) {
        const rows = [...part.rows].map((row) => [...row.cells]);
        const lines = rows.map((cells) => "| " + cells.map((cell) =>
          markdownText(cell).replaceAll("|", "\\|").replace(/\s+/g, " ")
        ).join(" | ") + " |");
        lines.splice(1, 0, "| " + rows[0].map(() => "---").join(" | ") + " |");
        return lines.join("\n");
      }
      if (part.matches(".guide-list")) {
        return [...part.querySelectorAll("a")].map((link) =>
          "- [" + link.querySelector("strong").textContent + "](" + link.getAttribute("href") +
          "). " + link.querySelector("span:not(.arrow)").textContent
        ).join("\n");
      }
      const text = markdownText(part);
      if (part.matches("h1, h2")) return "#".repeat(Number(part.tagName[1])) + " " + text;
      if (part.matches("pre > code")) return "\x60\x60\x60lua\n" + text + "\n\x60\x60\x60";
      if (part.matches("li")) return "- " + text;
      return text;
    });
  pageAction.textContent = await copyCode(chunks.join("\n\n")) ? "Copied" : "Retry";
});

const searchButton = document.querySelector(".search-trigger");
const search = document.createElement("dialog");
search.className = "search-dialog";
search.setAttribute("aria-label", "Search Lunar documentation");
search.innerHTML = '<div class="search-field"><input type="search" aria-label="Search documentation" placeholder="Search Lunar docs…" autocomplete="off"><button type="button" class="search-close" aria-label="Close search">Esc</button></div><div class="search-results" aria-live="polite"></div>';
document.body.append(search);
const query = search.querySelector("input");
const results = search.querySelector(".search-results");
const index = window.lunarSearch || orderedPages.map((link) => ({
  url: link.getAttribute("href"), title: link.textContent, section: "", text: "",
}));
let resultIndex = 0;

function renderResults() {
  const terms = query.value.toLowerCase().trim().split(/\s+/).filter(Boolean);
  const matches = index.map((entry) => {
    const title = (entry.title + " " + entry.section).toLowerCase();
    const text = entry.text.toLowerCase();
    if (!terms.every((term) => title.includes(term) || text.includes(term))) return null;
    const component = entry.title.toLowerCase().replace(/[^a-z]/g, "").replace(/s$/, "");
    return { entry, score: terms.reduce((score, term) =>
      score + (term === "create" + component ? 12 : entry.title.toLowerCase().startsWith(term) ? 7 : title.includes(term) ? 4 : 1), 0) };
  }).filter(Boolean).sort((a, b) => b.score - a.score);
  results.replaceChildren();
  for (const { entry } of matches.slice(0, 9)) {
    const link = document.createElement("a");
    const title = document.createElement("strong");
    const detail = document.createElement("span");
    link.href = entry.url;
    title.textContent = entry.section || entry.title;
    detail.textContent = entry.section ? entry.title : entry.text;
    link.append(title, detail);
    link.addEventListener("click", () => search.close());
    results.append(link);
  }
  if (!results.childElementCount) results.textContent = "No matching pages or sections.";
  resultIndex = 0;
  selectResult();
}

function selectResult() {
  const links = [...results.querySelectorAll("a")];
  for (const [position, link] of links.entries()) link.classList.toggle("is-selected", position === resultIndex);
  links[resultIndex]?.scrollIntoView({ block: "nearest" });
}

function openSearch() {
  if (search.open) return;
  closeMenu();
  search.showModal();
  query.value = "";
  renderResults();
  query.focus();
}

searchButton.addEventListener("click", openSearch);
search.querySelector(".search-close").addEventListener("click", () => search.close());
search.addEventListener("click", (event) => {
  if (event.target === search) search.close();
});
query.addEventListener("input", renderResults);
query.addEventListener("keydown", (event) => {
  const links = [...results.querySelectorAll("a")];
  if (!links.length) return;
  if (event.key === "ArrowDown" || event.key === "ArrowUp") {
    event.preventDefault();
    resultIndex = (resultIndex + (event.key === "ArrowDown" ? 1 : links.length - 1)) % links.length;
    selectResult();
  } else if (event.key === "Enter") {
    event.preventDefault();
    links[resultIndex].click();
  }
});
addEventListener("keydown", (event) => {
  if (event.key === "Escape" && !search.open && sidebar.classList.contains("is-open")) {
    closeMenu();
    menuButton.focus();
  }
  const input = event.target.closest?.("input, textarea, select, [contenteditable]");
  if (((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === "k") || (event.key === "/" && !input)) {
    event.preventDefault();
    openSearch();
  }
});
