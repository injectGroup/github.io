/**
 * Address autocomplete — Google Places API (New) first, Nominatim fallback.
 *
 * Why: Flutter web cannot call Google Places JSON APIs (CORS). A callable
 * keeps the Maps key server-side and still works when Places is not yet
 * enabled on the browser key (OSM fallback keeps the finder usable).
 */

const GOOGLE_AUTOCOMPLETE =
  "https://places.googleapis.com/v1/places:autocomplete";
const NOMINATIM_SEARCH = "https://nominatim.openstreetmap.org/search";

/**
 * @param {object} opts
 * @param {string} opts.input
 * @param {'gb'|'ng'} opts.regionCode
 * @param {string} [opts.mapsApiKey]
 * @returns {Promise<{predictions: Array<{placeId: string, primaryText: string, secondaryText: string, fullText: string}>, source: string}>}
 */
async function autocompleteAddress({ input, regionCode, mapsApiKey }) {
  const q = String(input || "").trim();
  if (q.length < 2) {
    return { predictions: [], source: "none" };
  }
  const region = regionCode === "ng" ? "ng" : "gb";

  if (mapsApiKey) {
    try {
      const google = await googleAutocomplete(q, region, mapsApiKey);
      if (google.length > 0) {
        return { predictions: google, source: "google" };
      }
    } catch (err) {
      console.warn("places_google_failed", err?.message || String(err));
    }
  }

  const osm = await nominatimAutocomplete(q, region);
  return { predictions: osm, source: osm.length ? "nominatim" : "none" };
}

async function googleAutocomplete(input, regionCode, apiKey) {
  const res = await fetch(GOOGLE_AUTOCOMPLETE, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "X-Goog-Api-Key": apiKey,
      "X-Goog-FieldMask":
        "suggestions.placePrediction.placeId,suggestions.placePrediction.text,suggestions.placePrediction.structuredFormat",
    },
    body: JSON.stringify({
      input,
      includedRegionCodes: [regionCode],
      languageCode: "en",
    }),
  });
  const data = await res.json();
  if (!res.ok) {
    const msg = data?.error?.message || `google_http_${res.status}`;
    throw new Error(msg);
  }
  const suggestions = Array.isArray(data.suggestions) ? data.suggestions : [];
  return suggestions
    .map((s) => s.placePrediction)
    .filter(Boolean)
    .map((p) => {
      const fullText = p.text?.text || "";
      const primary =
        p.structuredFormat?.mainText?.text || fullText.split(",")[0] || fullText;
      const secondary =
        p.structuredFormat?.secondaryText?.text ||
        fullText.split(",").slice(1).join(",").trim();
      return {
        placeId: String(p.placeId || ""),
        primaryText: primary,
        secondaryText: secondary,
        fullText: fullText || [primary, secondary].filter(Boolean).join(", "),
      };
    })
    .filter((p) => p.fullText);
}

async function nominatimAutocomplete(input, regionCode) {
  const url = new URL(NOMINATIM_SEARCH);
  url.searchParams.set("q", input);
  url.searchParams.set("format", "json");
  url.searchParams.set("addressdetails", "1");
  url.searchParams.set("limit", "6");
  url.searchParams.set("countrycodes", regionCode);
  const res = await fetch(url, {
    headers: {
      // Why: Nominatim requires a valid identifying User-Agent.
      "User-Agent": "gudgide-address-finder/1.0 (team@gudgide.com)",
      Accept: "application/json",
    },
  });
  if (!res.ok) {
    throw new Error(`nominatim_http_${res.status}`);
  }
  const rows = await res.json();
  if (!Array.isArray(rows)) return [];
  return rows.map((row, index) => {
    const fullText = String(row.display_name || "").trim();
    const parts = fullText.split(",").map((p) => p.trim());
    return {
      placeId: `osm:${row.place_id || index}`,
      primaryText: parts[0] || fullText,
      secondaryText: parts.slice(1).join(", "),
      fullText,
    };
  });
}

module.exports = { autocompleteAddress };
