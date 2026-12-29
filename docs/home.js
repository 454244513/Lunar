// Keep links to the original Overview sections working from the Pages root.
function followOverviewLink() {
  if (["#start", "#loader", "#explore"].includes(location.hash)) {
    location.replace("overview.html" + location.search + location.hash);
  }
}
followOverviewLink();
window.addEventListener("hashchange", followOverviewLink);

const preview = document.querySelector("#preview");
const tabs = preview.querySelectorAll(".tabs button");
const title = preview.querySelector("h2");
const toast = preview.querySelector("#toast");
const dialog = preview.querySelector("dialog");
const { effects, power, mode, theme, palette, accent, background, message } = preview.elements;
let toastTimer;

function notify(text) {
  clearTimeout(toastTimer);
  toast.textContent = text;
  toast.hidden = false;
  toastTimer = setTimeout(() => { toast.hidden = true; }, 3000);
}

function selectPanel(selected) {
  toast.hidden = true;
  for (const tab of tabs) {
    const panel = document.getElementById(tab.getAttribute("aria-controls"));
    panel.hidden = selected !== tab;
    tab.setAttribute("aria-pressed", String(!panel.hidden));
    if (!panel.hidden) title.textContent = panel.dataset.title;
  }
}

function updateIntensity() {
  power.disabled = mode.disabled = !effects.checked;
  document.querySelector("#percent").value = power.value + "%";
  document.querySelector("#level").textContent = effects.checked ? power.value + "%" : "Off";
}

function applyTheme(name) {
  preview.dataset.theme = theme.value = palette.value = name;
  const styles = getComputedStyle(preview);
  for (const [input, variable] of [[accent, "--accent"], [background, "--bg"]]) {
    preview.style.removeProperty(variable);
    input.value = styles.getPropertyValue(variable).trim();
  }
}

for (const tab of tabs) tab.addEventListener("click", () => selectPanel(tab));
effects.addEventListener("change", updateIntensity);
power.addEventListener("input", updateIntensity);
theme.addEventListener("change", () => applyTheme(theme.value));
for (const radio of palette) radio.addEventListener("change", () => applyTheme(radio.value));
accent.addEventListener("input", () => preview.style.setProperty("--accent", accent.value));
background.addEventListener("input", () => preview.style.setProperty("--bg", background.value));

document.querySelector("#show").addEventListener("click", () => {
  notify(effects.checked ? mode.value + " at " + power.value + "%" : "Effects disabled.");
});
document.querySelector("#notify").addEventListener("click", () => notify(message.value.trim() || "Profile saved."));
document.querySelector("#open-dialog").addEventListener("click", () => dialog.showModal());
document.querySelector("#cancel").addEventListener("click", () => dialog.close());
preview.addEventListener("submit", event => event.preventDefault());
preview.addEventListener("reset", () => {
  dialog.close();
  // The browser restores form values after the reset event.
  setTimeout(() => {
    applyTheme("Dark");
    updateIntensity();
    selectPanel(tabs[0]);
    notify("Defaults restored.");
  }, 0);
});
preview.hidden = false;
applyTheme(theme.value);
updateIntensity();
