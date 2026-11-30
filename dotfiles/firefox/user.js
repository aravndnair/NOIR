user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);
user_pref("ui.systemUsesDarkTheme", 1);
user_pref("browser.startup.homepage", "about:newtab");
user_pref("browser.startup.page", 1);

// NOIR default font
user_pref("font.name.sans-serif.x-western", "Noto Sans Mono");
user_pref("font.name.monospace.x-western", "Noto Sans Mono");
user_pref("font.name.serif.x-western", "Noto Sans Mono");

// === NOIR Privacy Hardening ===
// Disable Mozilla telemetry, health reports & studies
user_pref("toolkit.telemetry.enabled", false);
user_pref("toolkit.telemetry.unified", false);
user_pref("datareporting.healthreport.uploadEnabled", false);
user_pref("datareporting.policy.dataSubmissionEnabled", false);
user_pref("app.shield.optoutstudies.enabled", false);
user_pref("browser.discovery.enabled", false);

// Strict tracking protection, HTTPS-only & Global Privacy Control
user_pref("browser.contentblocking.category", "strict");
user_pref("dom.security.https_only_mode", true);
user_pref("privacy.globalprivacycontrol.enabled", true);
user_pref("privacy.trackingprotection.enabled", true);
user_pref("privacy.query_stripping.enabled", true);

// Disable sponsored links, Pocket & live search-bar keystroke leaks
user_pref("browser.newtabpage.activity-stream.showSponsored", false);
user_pref("browser.newtabpage.activity-stream.showSponsoredTopSites", false);
user_pref("extensions.pocket.enabled", false);
user_pref("browser.search.suggest.enabled", false);
user_pref("browser.urlbar.suggest.searches", false);

// Prevent WebRTC from leaking your local network IP
user_pref("media.peerconnection.ice.default_address_only", true);
