/* GTA Gas — light/dark theme toggle. No dependencies. */
(function () {
  "use strict";

  var root = document.documentElement;
  var toggle = document.querySelector(".theme-toggle");
  var meta = document.querySelector('meta[name="theme-color"]');
  var media = window.matchMedia("(prefers-color-scheme: dark)");
  var STORAGE_KEY = "gtagas-theme";

  function readStoredTheme() {
    try {
      return localStorage.getItem(STORAGE_KEY);
    } catch (e) {
      return null; /* storage blocked */
    }
  }

  function saveTheme(theme) {
    try {
      localStorage.setItem(STORAGE_KEY, theme);
    } catch (e) {
      /* ignore */
    }
  }

  function applyTheme(theme) {
    var isDark = theme === "dark";
    root.classList.toggle("dark", isDark);
    if (toggle) toggle.setAttribute("aria-pressed", String(isDark));
    if (meta) meta.setAttribute("content", isDark ? "#111418" : "#f7f9fc");
  }

  // Initial theme: saved choice -> system preference -> light
  var stored = readStoredTheme();
  applyTheme(stored || (media.matches ? "dark" : "light"));

  if (toggle) {
    toggle.addEventListener("click", function () {
      var next = root.classList.contains("dark") ? "light" : "dark";
      applyTheme(next);
      saveTheme(next);
    });
  }

  // Follow system changes only when the user hasn't picked a theme.
  media.addEventListener("change", function (event) {
    if (!readStoredTheme()) applyTheme(event.matches ? "dark" : "light");
  });
})();

/* GTA Gas — slide-out menu drawer. No dependencies. */
(function () {
  "use strict";

  var drawer = document.getElementById("site-menu");
  var toggle = document.querySelector(".menu-toggle");
  if (!drawer || !toggle) return;

  var panel = drawer.querySelector(".drawer-panel");
  var closeBtn = drawer.querySelector(".drawer-close");
  var FOCUSABLE = 'a[href], button:not([disabled]), [tabindex]:not([tabindex="-1"])';
  var reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)");
  var lastFocused = null;

  function isOpen() {
    return document.body.classList.contains("menu-open");
  }

  function visibleFocusables() {
    return Array.prototype.filter.call(panel.querySelectorAll(FOCUSABLE), function (el) {
      return el.offsetWidth > 0 || el.offsetHeight > 0;
    });
  }

  // Lock page scroll without the layout shift caused by a hidden scrollbar.
  function lockScroll() {
    var gap = window.innerWidth - document.documentElement.clientWidth;
    if (gap > 0) document.body.style.paddingRight = gap + "px";
    document.body.classList.add("menu-open");
  }

  function unlockScroll() {
    document.body.classList.remove("menu-open");
    document.body.style.paddingRight = "";
  }

  function openMenu() {
    if (isOpen()) return;
    lastFocused = document.activeElement;
    drawer.removeAttribute("aria-hidden");
    toggle.setAttribute("aria-expanded", "true");
    toggle.setAttribute("aria-label", "Close menu");
    lockScroll();
    (closeBtn || panel).focus({ preventScroll: true });
  }

  function closeMenu(restoreFocus) {
    if (!isOpen()) return;
    unlockScroll();
    drawer.setAttribute("aria-hidden", "true");
    toggle.setAttribute("aria-expanded", "false");
    toggle.setAttribute("aria-label", "Open menu");
    if (restoreFocus !== false) {
      var back = lastFocused && document.contains(lastFocused) ? lastFocused : toggle;
      back.focus({ preventScroll: true });
    }
    lastFocused = null;
  }

  function goTo(target) {
    if (!target) {
      window.scrollTo({ top: 0, behavior: reduceMotion.matches ? "auto" : "smooth" });
      return;
    }
    if (!target.hasAttribute("tabindex")) target.setAttribute("tabindex", "-1");
    target.scrollIntoView({ behavior: reduceMotion.matches ? "auto" : "smooth", block: "start" });
    target.focus({ preventScroll: true });
  }

  toggle.addEventListener("click", function () {
    if (isOpen()) {
      closeMenu();
    } else {
      openMenu();
    }
  });

  drawer.addEventListener("click", function (event) {
    if (event.target.closest("[data-drawer-close]")) {
      closeMenu();
      return;
    }

    var link = event.target.closest("a");
    if (!link) return;

    var href = link.getAttribute("href") || "";
    if (href.charAt(0) !== "#") {
      closeMenu(false); // tel: links – let the browser handle it
      return;
    }

    event.preventDefault();
    var id = href.slice(1);
    var target = id ? document.getElementById(id) : null;
    closeMenu(false);

    // Release the scroll lock before scrolling, then move to the section.
    window.setTimeout(function () {
      goTo(target);
      if (!id) return;
      try {
        history.replaceState(null, "", "#" + id);
      } catch (e) {
        /* file:// or sandboxed context */
      }
    }, 0);
  });

  // Sub-menu rows ("Install", …) reveal their nested group in place. Generic on
  // purpose: any .drawer-sub-toggle + aria-controls pair gets the behaviour.
  panel.querySelectorAll(".drawer-sub-toggle").forEach(function (btn) {
    var list = document.getElementById(btn.getAttribute("aria-controls") || "");
    if (!list) return;

    btn.addEventListener("click", function () {
      var expanded = btn.getAttribute("aria-expanded") === "true";
      btn.setAttribute("aria-expanded", String(!expanded));
      list.hidden = expanded;
    });
  });

  document.addEventListener("keydown", function (event) {
    if (!isOpen()) return;

    if (event.key === "Escape") {
      event.preventDefault();
      closeMenu();
      return;
    }

    if (event.key !== "Tab") return;

    var items = visibleFocusables();
    if (!items.length) return;

    var first = items[0];
    var last = items[items.length - 1];
    var active = document.activeElement;

    if (event.shiftKey && (active === first || active === panel)) {
      event.preventDefault();
      last.focus();
    } else if (!event.shiftKey && active === last) {
      event.preventDefault();
      first.focus();
    }
  });
})();

/* GTA Gas — site contact details (single source of truth for the phone number).
   Markup hooks:
     [data-phone-link]   -> gets href="tel:…"
     [data-phone-number] -> shows the bare number
     [data-phone-call]   -> shows "Call <number>" */
(function () {
  "use strict";

  var PHONE = {
    display: "416-000-0000", // shown on the page
    tel: "+14160000000"      // value used for the tel: href
  };

  document.querySelectorAll("[data-phone-link]").forEach(function (el) {
    el.setAttribute("href", "tel:" + PHONE.tel);
  });

  document.querySelectorAll("[data-phone-number]").forEach(function (el) {
    el.textContent = PHONE.display;
  });

  document.querySelectorAll("[data-phone-call]").forEach(function (el) {
    el.textContent = "Call " + PHONE.display;
  });
})();

/* GTA Gas — booking shell (booking/index.html).
   The shell keeps the site's header and footer around the Flutter web app on
   desktop screens and shows the app-download prompt on touch / narrow screens.
   Single place to wire the Flutter build location and the app-store links.
   Markup hooks:
     [data-booking-title]      -> H1, swapped to match ?service=
     [data-booking-lede]       -> supporting sentence, same swap
     [data-booking-frame]      -> <iframe> that hosts the web app
     [data-booking-placeholder-frame] -> iframe mock shown if BOOKING_APP_SRC is empty
     [data-booking-open]       -> "open it in a new tab" fallback link
     [data-booking-ios]        -> App Store badge
     [data-booking-android]    -> Google Play badge
     .booking-body.is-unwired  -> shows the placeholder frame instead of the app */
(function () {
  "use strict";

  // Staged by `tool/build_web.sh` in the bserv repository.
  var BOOKING_APP_SRC = "/booking/app/index.html";
  var APP_STORE_URL = ""; // iOS listing — the badge stays hidden until it is filled in
  var PLAY_STORE_URL = "https://play.google.com/store/apps/details?id=com.gtagas.bserv";

  var title = document.querySelector("[data-booking-title]");
  if (!title) return; // not the booking page

  var SERVICES = {
    install: {
      title: "Book an installation",
      lede: "Tell us what you're replacing and we'll book a site visit — we'll confirm the slot and call before we arrive."
    },
    repair: {
      title: "Book a repair",
      lede: "Describe the problem and pick a window. A licensed technician will diagnose it and quote before any work starts."
    },
    "tune-up": {
      title: "Book a tune-up",
      lede: "Book a seasonal maintenance visit and we'll keep your system running efficiently all year."
    }
  };
  var DEFAULT_SERVICE = "install";

  var requested = "";
  try {
    requested = (new URLSearchParams(window.location.search).get("service") || "").toLowerCase();
  } catch (e) { /* URLSearchParams unavailable */ }

  var service = Object.prototype.hasOwnProperty.call(SERVICES, requested) ? requested : DEFAULT_SERVICE;
  var copy = SERVICES[service];

  title.textContent = copy.title;
  document.title = copy.title + " — GTA Gas";

  var lede = document.querySelector("[data-booking-lede]");
  if (lede) lede.textContent = copy.lede;

  function wireStoreLink(el, url) {
    if (!el) return;
    if (!url) {
      // No listing yet (for example the iOS app is unpublished): hide the badge
      // rather than leave a dead link, matching the in-app download screen.
      el.hidden = true;
      return;
    }
    el.setAttribute("href", url);
    el.setAttribute("target", "_blank");
    el.setAttribute("rel", "noopener");
  }

  wireStoreLink(document.querySelector("[data-booking-ios]"), APP_STORE_URL);
  wireStoreLink(document.querySelector("[data-booking-android]"), PLAY_STORE_URL);

  // The placeholder frame is its own document, so it can't inherit the page's
  // .dark class. Mirror the theme onto it and keep it in sync on toggle.
  var placeholder = document.querySelector("[data-booking-placeholder-frame]");
  if (placeholder) {
    var syncPlaceholderTheme = function () {
      var doc;
      try {
        doc = placeholder.contentDocument;
      } catch (e) {
        return; // cross-origin — nothing to sync
      }
      if (!doc || !doc.documentElement) return;
      doc.documentElement.classList.toggle(
        "dark",
        document.documentElement.classList.contains("dark")
      );
    };

    syncPlaceholderTheme();
    placeholder.addEventListener("load", syncPlaceholderTheme);
    if (window.MutationObserver) {
      new MutationObserver(syncPlaceholderTheme).observe(document.documentElement, {
        attributes: true,
        attributeFilter: ["class"]
      });
    }
  }

  if (!BOOKING_APP_SRC) return; // keep the placeholder from the markup

  var frame = document.querySelector("[data-booking-frame]");
  if (!frame) return;

  // The app lets the visitor pick the service itself, so the shell forwards
  // only the frame URL; ?service= still drives the shell's own heading copy.
  var appUrl = BOOKING_APP_SRC;

  frame.setAttribute("src", appUrl);

  // Pass the site's light/dark choice into the app and keep it in sync. The
  // app runs in its own document, so it can't see the shell's .dark class.
  function postTheme() {
    var win = frame.contentWindow;
    if (!win) return;
    win.postMessage(
      {
        type: "gtagas-theme",
        theme: document.documentElement.classList.contains("dark") ? "dark" : "light"
      },
      window.location.origin
    );
  }

  frame.addEventListener("load", postTheme);
  if (window.MutationObserver) {
    new MutationObserver(postTheme).observe(document.documentElement, {
      attributes: true,
      attributeFilter: ["class"]
    });
  }

  // The app asks for the current theme once it boots; posting only on load
  // would miss it because Flutter starts after the iframe's load event.
  window.addEventListener("message", function (event) {
    if (event.origin !== window.location.origin) return;
    if (event.data && event.data.type === "gtagas-theme-request") postTheme();
  });

  var card = document.querySelector(".booking-body");
  if (card) card.classList.remove("is-unwired");

  var open = document.querySelector("[data-booking-open]");
  if (open) {
    open.setAttribute("href", appUrl);
    open.setAttribute("target", "_blank");
    open.setAttribute("rel", "noopener");
  }
})();

