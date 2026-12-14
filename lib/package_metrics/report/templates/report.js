/* Embedded enhancements for the PackageMetrics HTML report.
   Plain ES5 in an IIFE: sorting, filtering, package selection, and theme. */
(function () {
  "use strict";

  var THEME_KEY = "package_metrics.theme";
  var root = document.documentElement;
  var table = document.querySelector(".metrics-table");
  var tbody = table ? table.tBodies[0] : null;
  var dataNode = document.getElementById("package-metrics-data");
  var payload = null;

  try {
    payload = JSON.parse(dataNode.textContent);
  } catch (error) {
    payload = null;
  }

  var zoneMeta = {
    pain: { label: "Pain", symbol: "▲" },
    uselessness: { label: "Uselessness", symbol: "■" },
    adequate: { label: "Adequate", symbol: "●" }
  };
  var statusMeta = {
    ok: { label: "OK", symbol: "✓" },
    exceeded: { label: "Exceeded", symbol: "✗" },
    not_configured: { label: "Not configured", symbol: "–" }
  };
  var metricMeta = { distance: "D", afferent: "Ca", efferent: "Ce" };
  var numericKeys = {
    types: true,
    "abstract-types": true,
    ca: true,
    ce: true,
    a: true,
    i: true,
    d: true
  };

  var packageRows = tbody
    ? Array.prototype.slice.call(tbody.rows).filter(function (row) {
        return row.id.indexOf("pkg-") === 0;
      })
    : [];
  var nameToId = {};
  var idToName = {};
  packageRows.forEach(function (row) {
    var name = row.getAttribute("data-name");
    nameToId[name] = row.id;
    idToName[row.id] = name;
  });

  var packagesByName = {};
  var statusByKey = {};
  if (payload) {
    payload.packages.forEach(function (pkg) {
      packagesByName[pkg.name] = pkg;
    });
    payload.threshold_statuses.forEach(function (status) {
      statusByKey[status.package + "|" + status.metric] = status.status;
    });
  }

  function closest(node, selector) {
    while (node && node !== document) {
      if (node.nodeType === 1 && node.matches && node.matches(selector)) {
        return node;
      }
      node = node.parentNode;
    }
    return null;
  }

  function clear(node) {
    while (node.firstChild) {
      node.removeChild(node.firstChild);
    }
  }

  function appendText(parent, tag, text, className) {
    var node = document.createElement(tag);
    if (className) {
      node.className = className;
    }
    node.textContent = text;
    parent.appendChild(node);
    return node;
  }

  function fixed(value, digits) {
    return Number(value).toFixed(digits);
  }

  /* Sorting: rows reorder on data-* values; a new column starts ascending. */
  var sortState = { key: "name", direction: 1 };

  function sortRows() {
    if (!tbody) {
      return;
    }
    packageRows.sort(function (left, right) {
      var a = left.getAttribute("data-" + sortState.key) || "";
      var b = right.getAttribute("data-" + sortState.key) || "";
      var result = numericKeys[sortState.key]
        ? parseFloat(a) - parseFloat(b)
        : a.localeCompare(b);
      return result * sortState.direction;
    });
    packageRows.forEach(function (row) {
      tbody.appendChild(row);
    });
  }

  function updateSortHeaders() {
    var buttons = document.querySelectorAll(".sort-button");
    Array.prototype.forEach.call(buttons, function (button) {
      var header = button.parentNode;
      var active = button.getAttribute("data-sort") === sortState.key;
      if (active) {
        header.setAttribute("aria-sort", sortState.direction === 1 ? "ascending" : "descending");
      } else {
        header.setAttribute("aria-sort", "none");
      }
    });
  }

  Array.prototype.forEach.call(document.querySelectorAll(".sort-button"), function (button) {
    button.addEventListener("click", function () {
      var key = button.getAttribute("data-sort");
      if (key === sortState.key) {
        sortState.direction = -sortState.direction;
      } else {
        sortState.key = key;
        sortState.direction = 1;
      }
      sortRows();
      updateSortHeaders();
    });
  });

  /* Filtering: case-insensitive substring on the name plus an exact zone. */
  var nameFilter = document.getElementById("package-filter");
  var zoneFilter = document.getElementById("zone-filter");
  var visibleCount = document.getElementById("visible-count");

  function applyFilters() {
    var query = nameFilter ? nameFilter.value.toLowerCase() : "";
    var zone = zoneFilter ? zoneFilter.value : "all";
    var visible = 0;

    packageRows.forEach(function (row) {
      var matchesName = (row.getAttribute("data-name") || "").toLowerCase().indexOf(query) !== -1;
      var matchesZone = zone === "all" || row.getAttribute("data-zone") === zone;
      var show = matchesName && matchesZone;
      row.hidden = !show;
      if (show) {
        visible += 1;
      }
    });
    if (visibleCount) {
      visibleCount.textContent = visible + " of " + packageRows.length + " packages visible";
    }
  }

  if (nameFilter) {
    nameFilter.addEventListener("input", applyFilters);
  }
  if (zoneFilter) {
    zoneFilter.addEventListener("change", applyFilters);
  }
  applyFilters();

  /* Details: one region updated on selection, built with DOM text APIs only. */
  var detailsContent = document.getElementById("package-details-content");
  var detailsHeading = document.getElementById("details-heading");
  var guidanceText = "Select a package to view its dependencies and dependents.";

  function renderGuidance() {
    if (!detailsContent) {
      return;
    }
    clear(detailsContent);
    appendText(detailsContent, "p", guidanceText, "guidance");
  }

  function appendDefinition(list, label, value) {
    appendText(list, "dt", label);
    appendText(list, "dd", value);
  }

  function appendLinks(title, names) {
    var section = document.createElement("section");
    section.className = "details-related";
    appendText(section, "h4", title);

    if (!names || names.length === 0) {
      appendText(section, "p", "None");
      detailsContent.appendChild(section);
      return;
    }

    var list = document.createElement("ul");
    names.forEach(function (name) {
      var item = document.createElement("li");
      var target = nameToId[name];
      if (target) {
        var link = document.createElement("a");
        link.href = "#" + target;
        link.textContent = name;
        item.appendChild(link);
      } else {
        item.textContent = name;
      }
      list.appendChild(item);
    });
    section.appendChild(list);
    detailsContent.appendChild(section);
  }

  function renderDetails(id) {
    var name = idToName[id];
    var pkg = name ? packagesByName[name] : null;
    if (!detailsContent) {
      return;
    }
    if (!pkg) {
      renderGuidance();
      return;
    }

    clear(detailsContent);
    appendText(detailsContent, "h3", pkg.name, "package-title");
    appendText(detailsContent, "p", "#" + id, "package-anchor");

    var list = document.createElement("dl");
    list.className = "details-list";
    appendDefinition(list, "Types", String(pkg.type_count));
    appendDefinition(list, "Abstract types", String(pkg.abstract_type_count));
    appendDefinition(list, "Ca (afferent coupling)", String(pkg.afferent_coupling));
    appendDefinition(list, "Ce (efferent coupling)", String(pkg.efferent_coupling));
    appendDefinition(list, "A (abstractness)", fixed(pkg.abstractness, 4));
    appendDefinition(list, "I (instability)", fixed(pkg.instability, 4));
    appendDefinition(list, "D (distance)", fixed(pkg.distance, 4));
    var zone = zoneMeta[pkg.zone] || zoneMeta.adequate;
    appendDefinition(list, "Zone", zone.symbol + " " + zone.label);
    detailsContent.appendChild(list);

    var statuses = document.createElement("ul");
    statuses.className = "details-statuses";
    ["distance", "afferent", "efferent"].forEach(function (metric) {
      var status = statusByKey[pkg.name + "|" + metric] || "not_configured";
      var meta = statusMeta[status];
      appendText(
        statuses,
        "li",
        metricMeta[metric] + ": " + meta.label + " " + meta.symbol,
        "status-" + status
      );
    });
    detailsContent.appendChild(statuses);

    appendLinks("Dependencies", pkg.dependencies);
    appendLinks("Dependents", pkg.dependents);

    var back = document.createElement("p");
    var backLink = document.createElement("a");
    backLink.href = "#" + id;
    backLink.textContent = "Back to the table row";
    back.appendChild(backLink);
    detailsContent.appendChild(back);

    if (detailsHeading) {
      detailsHeading.focus();
    }
  }

  function setFragment(id) {
    try {
      window.history.replaceState(null, "", "#" + id);
    } catch (error) {
      window.location.hash = id;
    }
  }

  function select(id) {
    if (idToName[id]) {
      setFragment(id);
      renderDetails(id);
    } else {
      renderGuidance();
    }
  }

  document.addEventListener("click", function (event) {
    var trigger = closest(event.target, "[data-package]");
    if (trigger) {
      event.preventDefault();
      select(trigger.getAttribute("data-package"));
      return;
    }
    var link = closest(event.target, 'a[href^="#pkg-"]');
    if (link) {
      event.preventDefault();
      select(link.getAttribute("href").slice(1));
    }
  });

  function selectedFromHash() {
    var hash = window.location.hash || "";
    return hash.indexOf("#pkg-") === 0 ? hash.slice(1) : null;
  }

  window.addEventListener("hashchange", function () {
    var id = selectedFromHash();
    if (id && idToName[id]) {
      renderDetails(id);
    } else {
      renderGuidance();
    }
  });

  /* Theme: manual toggle, stored choice validated, storage failures ignored. */
  var toggle = document.getElementById("theme-toggle");

  function currentTheme() {
    return root.getAttribute("data-theme") === "dark" ? "dark" : "light";
  }

  function applyTheme(theme) {
    if (theme === "dark") {
      root.setAttribute("data-theme", "dark");
    } else {
      root.removeAttribute("data-theme");
    }
    if (toggle) {
      toggle.setAttribute("aria-pressed", theme === "dark" ? "true" : "false");
      toggle.textContent = theme === "dark" ? "Light mode" : "Dark mode";
    }
  }

  if (toggle) {
    toggle.addEventListener("click", function () {
      var next = currentTheme() === "dark" ? "light" : "dark";
      applyTheme(next);
      try {
        window.localStorage.setItem(THEME_KEY, next);
      } catch (error) {
        /* storage unavailable, blocked, or full: session-only toggle */
      }
    });
  }
  applyTheme(currentTheme());

  var initial = selectedFromHash();
  if (initial && idToName[initial]) {
    renderDetails(initial);
  } else {
    renderGuidance();
  }
}());
