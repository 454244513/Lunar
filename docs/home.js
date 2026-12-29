// Keep links to the original Overview sections working from the Pages root.
function followOverviewLink() {
  if (["#start", "#loader", "#explore"].includes(location.hash)) {
    location.replace("overview.html" + location.search + location.hash);
  }
}
followOverviewLink();
window.addEventListener("hashchange", followOverviewLink);
