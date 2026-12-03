# Fixed location in Firefox on tw

On 2026-11-30, Firefox on `tw` was configured to return a fixed location
for web geolocation requests. The settings were added directly to the active
Firefox profile's `user.js` under `~/.config/mozilla/firefox/`. This is a
local profile change outside NixOS and Home Manager. GeoClue and Firefox's
per-site location permissions were left as configured.

The file is readable and writable only by its owner (mode `0600`) and sets
three Firefox preferences.

| Preference                               | Local value                                                         |
| ---------------------------------------- | ------------------------------------------------------------------- |
| `geo.provider.use_geoclue`               | `false`                                                             |
| `widget.use-xdg-desktop-portal.location` | `0`                                                                 |
| `geo.provider.network.url`               | A `data:application/json;base64,` URL containing the fixed location |

The URL encodes latitude and longitude as `location.lat` and `location.lng`,
with a top-level `accuracy` of 25 meters. The accuracy is a configured radius.
Firefox reads the payload locally without contacting an external geolocation
service. Keep both the coordinates and the encoded URL out of this repository.
Sites with location permission can receive the configured position.

Firefox loads `user.js` at startup. Quit Firefox completely and reopen it
for this change to take effect. A temporary Firefox 160.0.1 profile returned
the expected test coordinates through the Web Geolocation API.

To undo the change, remove the three entries from the local `user.js`, reset
the same preferences in `about:config`, and restart Firefox. Firefox can
retain the loaded values in `prefs.js` after the startup entries are removed.
