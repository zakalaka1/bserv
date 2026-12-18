/* GTA Gas — inline glossary popovers for guide pages. No dependencies.
   Highlighted terms in the copy are <button class="term" data-term="slug">.
   A single popover element is created once and reused for every term. */
(function () {
  "use strict";

  var terms = Array.prototype.slice.call(document.querySelectorAll(".term[data-term]"));
  if (!terms.length) return;

  /* 24x24 stroke icons, drawn in the article accent. */
  var ICONS = {
    flame:
      '<path d="M8.5 14.5A2.5 2.5 0 0 0 11 12c0-1.38-.5-2-1-3-1.072-2.143-.224-4.054 2-6 .5 2.5 2 4.9 4 6.5 2 1.6 3 3.5 3 5.5a7 7 0 1 1-14 0c0-1.153.433-2.294 1-3a2.5 2.5 0 0 0 2.5 2.5z"/>',
    snowflake:
      '<path d="M12 2v20"/><path d="M2 12h20"/><path d="m4.9 4.9 14.2 14.2"/><path d="m19.1 4.9-14.2 14.2"/>',
    wind:
      '<path d="M17.7 7.7a2.5 2.5 0 1 1 1.8 4.3H2"/><path d="M9.6 4.6A2 2 0 1 1 11 8H2"/><path d="M12.6 19.4A2 2 0 1 0 14 16H2"/>',
    gauge: '<path d="m12 14 4-4"/><path d="M3.34 19a10 10 0 1 1 17.32 0"/>',
    droplet:
      '<path d="M12 22a7 7 0 0 0 7-7c0-2-1-3.9-3-5.5s-3.5-4-4-6.5c-.5 2.5-2 4.9-4 6.5C6 11.1 5 13 5 15a7 7 0 0 0 7 7z"/>',
    tank:
      '<rect x="5" y="4" width="14" height="15" rx="4"/><path d="M5 9.5h14"/><path d="M9 19v2"/><path d="M15 19v2"/>',
    box: '<rect x="4" y="6" width="16" height="12" rx="2"/><path d="M8 10h8"/><path d="M8 14h5"/>',
    radiator:
      '<path d="M4 21v-7"/><path d="M4 10V3"/><path d="M12 21v-9"/><path d="M12 8V3"/><path d="M20 21v-5"/><path d="M20 12V3"/><path d="M2 14h4"/><path d="M10 8h4"/><path d="M18 16h4"/>',
    zap:
      '<path d="M4 14a1 1 0 0 1-.78-1.63l9.9-10.2a.5.5 0 0 1 .86.46l-1.92 6.02A1 1 0 0 0 13 10h7a1 1 0 0 1 .78 1.63l-9.9 10.2a.5.5 0 0 1-.86-.46l1.92-6.02A1 1 0 0 0 11 14z"/>',
    arrows:
      '<path d="M7 3v14"/><path d="m3 13 4 4 4-4"/><path d="M17 21V7"/><path d="m13 11 4-4 4 4"/>',
    layers:
      '<path d="m12 2 9 5-9 5-9-5 9-5z"/><path d="m3 12 9 5 9-5"/><path d="m3 17 9 5 9-5"/>',
    thermometer: '<path d="M14 4v10.54a4 4 0 1 1-4 0V4a2 2 0 0 1 4 0z"/>'
  };

  var SAVEON = {
    label: "Save on Energy — home renovation savings",
    href: "https://saveonenergy.ca/homerenovationsavings"
  };

  /* slug -> { title, icon, def, links[] } */
  var TERMS = {
    "gas-furnace": {
      title: "Gas furnace",
      icon: "flame",
      def: "A forced-air heater that burns natural gas and pushes warm air through the home's ducts. It is the most common heating system in GTA homes that already have ductwork.",
      media: {
        src: "img/glossary/gas_furnace.png",
        alt: "An installed gas furnace (example)",
        caption: "An installed gas furnace (example)"
      },
      links: []
    },
    "condensing-furnace": {
      title: "Condensing furnace",
      icon: "flame",
      def: "A high-efficiency gas furnace that pulls heat from its exhaust instead of venting all of it outside, lifting efficiency above roughly 90%. It vents through plastic pipe rather than a metal chimney.",
      media: {
        src: "img/glossary/condensing_furnace.png",
        alt: "A condensing gas furnace",
        caption: "A condensing gas furnace"
      },
      links: []
    },
    "heat-pump": {
      title: "Cold-climate heat pump",
      icon: "snowflake",
      def: "An electric system that moves heat between the home and the outdoors instead of burning fuel, so one unit both heats and cools. A cold-climate model keeps useful capacity well below −20 °C.",
      media: {
        src: "img/glossary/cold_cl_heat_pump.png",
        alt: "An installed cold-climate heat pump (example)",
        caption: "An installed cold-climate heat pump (example)"
      },
      links: [SAVEON]
    },
    "natural-gas": {
      title: "Natural gas",
      icon: "flame",
      def: "A fuel delivered by underground pipe. It is the dominant home-heating fuel in Ontario and the baseline most GTA homes are compared against.",
      links: []
    },
    ductwork: {
      title: "Ductwork",
      icon: "wind",
      def: "The network of sheet-metal ducts that carries heated or cooled air from a central system to each room. Having ducts already in place is what makes a like-for-like furnace or A/C swap cheap.",
      media: {
        src: "img/glossary/duct_work.png",
        alt: "Ductwork (example)",
        caption: "Ductwork (example)"
      },
      links: []
    },
    "hybrid-system": {
      title: "Hybrid system",
      icon: "layers",
      def: "A heat pump paired with a gas furnace. The heat pump carries most of the year and the furnace covers the deepest cold snaps — often a low-risk way to add efficiency without giving up gas backup.",
      links: [SAVEON]
    },
    "electrical-service": {
      title: "Electrical service",
      icon: "zap",
      def: "The home's main electrical capacity, measured in amps — older GTA homes often have only 60 or 100. Heat pumps and heat-pump water heaters may need a service upgrade, quoted separately from the install.",
      links: []
    },
    "heat-transfer": {
      title: "Moving heat",
      icon: "arrows",
      def: "Heat pumps do not create heat; they move it. That is why they can deliver several units of heat for each unit of electricity — far more efficient than burning fuel.",
      links: []
    },
    inverter: {
      title: "Inverter-driven",
      icon: "gauge",
      def: "A compressor that ramps smoothly up and down instead of switching fully on and off. Inverter-driven models hold their capacity in deep cold and use less energy.",
      links: []
    },
    boiler: {
      title: "Boiler",
      icon: "radiator",
      def: "A central heater that warms water and circulates it through radiators or in-floor pipe (hydronic heating). It heats the home but does not cool it.",
      media: {
        src: "img/glossary/boiler.png",
        alt: "An installed boiler (example)",
        caption: "An installed boiler (example)"
      },
      links: []
    },
    "condensing-boiler": {
      title: "Condensing boiler",
      icon: "radiator",
      def: "A high-efficiency boiler that recovers heat from its exhaust, much like a condensing furnace. It is the usual upgrade path for a home that keeps its radiators.",
      links: []
    },
    "mini-split": {
      title: "Ductless mini-split",
      icon: "box",
      def: "A ductless heat pump or A/C with a slim indoor wall unit joined to an outdoor unit by refrigerant lines. It needs no ducts, so it suits older homes and room-by-room cooling.",
      media: {
        src: "img/glossary/ductless_mini_split.png",
        alt: "An installed ductless mini-split (example)",
        caption: "An installed ductless mini-split (example)"
      },
      links: [SAVEON]
    },
    "air-to-water": {
      title: "Air-to-water heat pump",
      icon: "droplet", 
      def: "A heat pump that heats water for radiators or in-floor heating rather than heating air, letting a hydronic home move off gas. The scope is closer to a renovation than an equipment swap.",
      media: {
        src: "img/glossary/air_to_water_heat_pump.png",
        alt: "An installed air-to-water heat pump (example)",
        caption: "An installed air-to-water heat pump (example)"
      },
      links: []
    },
    seer2: {
      title: "SEER2 rating",
      icon: "gauge",
      def: "The efficiency rating for air conditioners and heat pumps. A higher SEER2 means lower summer electricity use for the same amount of cooling.",
      links: []
    },
    "water-heater": {
      title: "Water heater",
      icon: "droplet",
      def: "The appliance that stores or heats the home's domestic hot water for taps, showers, and appliances.",
      media: {
        src: "img/glossary/water_heater.png",
        alt: "An installed water heater (example)",
        caption: "An installed water heater (example)"
      },
      links: []
    },
    tankless: {
      title: "Tankless water heater",
      icon: "box",
      def: "An on-demand heater that warms water as it flows, with no storage tank. It never runs out but is limited by flow rate, and needs a gas-line and venting check first.",
      media: {
        src: "img/glossary/tankless_water_heater.png",
        alt: "An installed tankless water heater (example)",
        caption: "An installed tankless water heater (example)"
      },
      links: []
    },
    "heat-pump-water-heater": {
      title: "Heat pump water heater",
      icon: "droplet",
      def: "A water heater that pulls heat from the surrounding air into the tank. It has the lowest operating cost of any type and is the only water heater with a provincial rebate in 2026.",
      media: {
        src: "img/glossary/heat_pump_water_heater.png",
        alt: "An installed heat pump water heater (example)",
        caption: "An installed heat pump water heater (example)"
      },
      links: [SAVEON]
    },
    "storage-tank": {
      title: "Gas storage tank",
      icon: "tank",
      def: "The classic gas water heater: a burner heats a standing tank of water, ready on demand. Inexpensive to install and quick to recover.",
      media: {
        src: "img/glossary/water_heater.png",
        alt: "An installed water heater (example)",
        caption: "An installed water heater (example)"
      },
      links: []
    },
    "electric-storage-tank": {
      title: "Electric storage tank",
      icon: "tank",
      def: "A storage water heater that runs on electric elements. Lowest-cost installation where there is no gas, but the highest operating cost.",
      media: {
        src: "img/glossary/electric_water_heater.png",
        alt: "An installed electric water heater (example)",
        caption: "An installed electric water heater (example)"
      },
      links: []
    },
    "condensing-water-heater": {
      title: "Condensing water heater",
      icon: "tank",
      def: "A high-efficiency gas water heater that captures heat from its exhaust.",
      media: {
        src: "img/glossary/condensing_tank_water_heater.png",
        alt: "An installed condensing water heater (example)",
        caption: "An installed condensing water heater (example)"
      },
      links: []
    },
    "condensing-tankless-water-heater": {
      title: "Condensing tankless water heater",
      icon: "tank",
      def: "Condensing tankless models also need a condensate drain.",
      media: {
        src: "img/glossary/condensing_tankless_water_heater.png",
        alt: "An installed condensing tankless water heater (example)",
        caption: "An installed condensing tankless water heater (example)"
      },
      links: []
    },
    "condensate-drain": {
      title: "Condensate drain",
      icon: "droplet",
      def: "A drain line for the water a high-efficiency gas appliance produces as its exhaust cools. Required for condensing furnaces, boilers, and tankless water heaters.",
      links: []
    },
    descaling: {
      title: "Descaling",
      icon: "droplet",
      def: "Removing mineral (scale) buildup. Tankless water heaters need annual descaling to keep their performance, especially in hard-water areas.",
      links: []
    },
    flushing: {
      title: "Flushing",
      icon: "droplet",
      def: "Draining and rinsing a storage tank to clear sediment. Periodic flushing protects efficiency and service life.",
      links: []
    },
    "combi-boiler": {
      title: "Combi boiler",
      icon: "radiator",
      def: "A single boiler that provides both home heating and on-demand domestic hot water, so there is no separate water heater to replace.",
      media: {
        src: "img/glossary/combi_boiler.png",
        alt: "An installed combi boiler (example)",
        caption: "An installed combi boiler (example)"
      },
      links: []
    }
  };

  var SVG_OPEN =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" ' +
    'stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">';

  var pop = document.createElement("div");
  pop.className = "term-pop";
  pop.id = "term-pop";
  pop.hidden = true;
  pop.setAttribute("role", "dialog");
  pop.setAttribute("tabindex", "-1");
  pop.setAttribute("aria-labelledby", "term-pop-title");
  pop.innerHTML =
    '<div class="term-pop-head">' +
    '<span class="term-pop-icon" aria-hidden="true"></span>' +
    '<h2 class="term-pop-title" id="term-pop-title"></h2>' +
    '<button class="term-pop-close" type="button" aria-label="Close definition">' +
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" ' +
    'stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' +
    '<path d="M18 6 6 18"/><path d="m6 6 12 12"/></svg>' +
    "</button>" +
    "</div>" +
    '<p class="term-pop-def"></p>' +
    '<figure class="term-pop-media" hidden>' +
    '<img alt="" width="600" height="338" loading="lazy" decoding="async" />' +
    '<figcaption></figcaption>' +
    "</figure>" +
    '<ul class="term-pop-links"></ul>';

  var iconEl = pop.querySelector(".term-pop-icon");
  var titleEl = pop.querySelector(".term-pop-title");
  var defEl = pop.querySelector(".term-pop-def");
  var mediaEl = pop.querySelector(".term-pop-media");
  var mediaImg = mediaEl.querySelector("img");
  var mediaCap = mediaEl.querySelector("figcaption");
  var linksEl = pop.querySelector(".term-pop-links");
  var closeBtn = pop.querySelector(".term-pop-close");

  var currentTerm = null;

  document.body.appendChild(pop);

  function position(target) {
    var r = target.getBoundingClientRect();
    var vw = document.documentElement.clientWidth;
    var margin = 12;
    var pw = pop.offsetWidth;
    var ph = pop.offsetHeight;
    var left = r.left + window.pageXOffset + r.width / 2 - pw / 2;
    var maxLeft = window.pageXOffset + vw - pw - margin;
    left = Math.max(window.pageXOffset + margin, Math.min(left, maxLeft));

    var fitsBelow = window.innerHeight - r.bottom > ph + 16;
    var fitsAbove = r.top > ph + 16;

    if (!fitsBelow && fitsAbove) {
      pop.style.top = r.top + window.pageYOffset - ph - 8 + "px";
      pop.dataset.place = "top";
    } else {
      pop.style.top = r.bottom + window.pageYOffset + 8 + "px";
      pop.dataset.place = "bottom";
    }
    pop.style.left = left + "px";
  }

  function open(target) {
    var data = TERMS[target.getAttribute("data-term")];
    if (!data) return;

    // The popover is appended to <body>, so it cannot inherit the accent of the
    // guide column the term sits in. Copy the term's resolved accent onto the
    // popover so its icon matches the page (e.g. the green Fix palette vs. the
    // blue Install palette), in both light and dark themes.
    var accent = getComputedStyle(target).getPropertyValue("--column-accent").trim();
    if (accent) pop.style.setProperty("--column-accent", accent);

    if (currentTerm && currentTerm !== target) {
      currentTerm.setAttribute("aria-expanded", "false");
    }

    titleEl.textContent = data.title;
    defEl.textContent = data.def;

    if (data.icon && ICONS[data.icon]) {
      iconEl.innerHTML = SVG_OPEN + ICONS[data.icon] + "</svg>";
      iconEl.hidden = false;
    } else {
      iconEl.innerHTML = "";
      iconEl.hidden = true;
    }

    if (data.media && data.media.src) {
      mediaImg.src = data.media.src;
      mediaImg.alt = data.media.alt || data.title;
      mediaCap.textContent = data.media.caption || "";
      mediaEl.hidden = false;
    } else {
      mediaImg.removeAttribute("src");
      mediaImg.alt = "";
      mediaCap.textContent = "";
      mediaEl.hidden = true;
    }

    linksEl.innerHTML = "";
    if (data.links && data.links.length) {
      data.links.forEach(function (link) {
        var li = document.createElement("li");
        var a = document.createElement("a");
        a.className = "link";
        a.href = link.href;
        a.target = "_blank";
        a.rel = "noopener";
        a.textContent = link.label;
        li.appendChild(a);
        linksEl.appendChild(li);
      });
      linksEl.hidden = false;
    } else {
      linksEl.hidden = true;
    }

    pop.hidden = false;
    position(target);
    pop.classList.add("is-open");
    target.setAttribute("aria-expanded", "true");
    currentTerm = target;
    pop.focus({ preventScroll: true });
  }

  function close(restoreFocus) {
    if (!currentTerm) return;
    var back = currentTerm;
    pop.classList.remove("is-open");
    pop.hidden = true;
    back.setAttribute("aria-expanded", "false");
    currentTerm = null;
    if (restoreFocus !== false) back.focus({ preventScroll: true });
  }

  terms.forEach(function (term) {
    term.addEventListener("click", function (event) {
      event.preventDefault();
      if (currentTerm === term) {
        close();
      } else {
        open(term);
      }
    });
  });

  closeBtn.addEventListener("click", function () {
    close();
  });

  // Clicking anywhere outside the popover (or its term) dismisses it.
  document.addEventListener("click", function (event) {
    if (!currentTerm) return;
    if (pop.contains(event.target) || currentTerm.contains(event.target)) return;
    close(false);
  });

  document.addEventListener("keydown", function (event) {
    if (!currentTerm || event.key !== "Escape") return;
    event.preventDefault();
    close();
  });

  window.addEventListener("resize", function () {
    if (currentTerm) position(currentTerm);
  });
})();
