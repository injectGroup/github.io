/**
 * Address autocomplete + place details — Google Places API (New) first,
 * Nominatim fallback.
 *
 * Why: Flutter web cannot call Google Places JSON APIs (CORS). A callable
 * keeps the Maps key server-side and still works when Places is not yet
 * enabled on the browser key (OSM fallback keeps the finder usable).
 */

const GOOGLE_AUTOCOMPLETE =
  "https://places.googleapis.com/v1/places:autocomplete";
const NOMINATIM_SEARCH = "https://nominatim.openstreetmap.org/search";

/**
 * @typedef {{
 *   houseNumber?: string,
 *   street?: string,
 *   city?: string,
 *   region?: string,
 *   postalCode?: string,
 *   countryCode?: string,
 * }} AddressComponents
 */

/**
 * @param {object} opts
 * @param {string} opts.input
 * @param {'gb'|'ng'} opts.regionCode
 * @param {string} [opts.mapsApiKey]
 * @returns {Promise<{predictions: Array<object>, source: string}>}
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

/**
 * Resolve structured address parts for a place id (Google or osm:…).
 * @param {object} opts
 * @param {string} opts.placeId
 * @param {string} [opts.mapsApiKey]
 */
async function placeDetails({ placeId, mapsApiKey }) {
  const id = String(placeId || "").trim();
  if (!id) {
    return { ok: false, reason: "missing_place_id" };
  }

  // Why: Nominatim autocomplete already embeds addressdetails on each
  // prediction; osm: ids are place_id tokens that lookup cannot resolve.
  if (id.startsWith("osm:")) {
    return { ok: false, reason: "use_prediction_components" };
  }

  if (mapsApiKey) {
    try {
      const details = await googlePlaceDetails(id, mapsApiKey);
      return { ok: true, source: "google", ...details };
    } catch (err) {
      console.warn("places_details_google_failed", err?.message || String(err));
    }
  }

  return { ok: false, reason: "details_unavailable" };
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
      const hint = splitHouseAndStreet(primary);
      return {
        placeId: String(p.placeId || ""),
        primaryText: primary,
        secondaryText: secondary,
        fullText: fullText || [primary, secondary].filter(Boolean).join(", "),
        houseNumber: hint.houseNumber,
        street: hint.street,
      };
    })
    .filter((p) => p.fullText);
}

async function googlePlaceDetails(placeId, apiKey) {
  // Places API (New) resource names are `places/ChIJ…`.
  const resource = placeId.startsWith("places/")
    ? placeId
    : `places/${placeId}`;
  const res = await fetch(`https://places.googleapis.com/v1/${resource}`, {
    method: "GET",
    headers: {
      "X-Goog-Api-Key": apiKey,
      "X-Goog-FieldMask": "id,formattedAddress,addressComponents",
    },
  });
  const data = await res.json();
  if (!res.ok) {
    throw new Error(data?.error?.message || `google_details_${res.status}`);
  }
  const components = mapGoogleComponents(data.addressComponents || []);
  return {
    placeId: String(data.id || placeId),
    fullText: String(data.formattedAddress || ""),
    ...components,
  };
}

function mapGoogleComponents(rows) {
  const byType = {};
  for (const row of rows) {
    const types = Array.isArray(row.types) ? row.types : [];
    for (const t of types) {
      byType[t] = row.longText || row.shortText || "";
    }
  }
  const street = [byType.route, byType.street_address]
    .filter(Boolean)
    .join(" ")
    .trim();
  return {
    houseNumber: byType.street_number || "",
    street: street || byType.premise || "",
    city:
      byType.postal_town ||
      byType.locality ||
      byType.sublocality ||
      byType.administrative_area_level_2 ||
      "",
    region: byType.administrative_area_level_1 || "",
    postalCode: byType.postal_code || "",
    countryCode: (byType.country || "").toLowerCase(),
  };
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
    const mapped = mapNominatimAddress(row.address || {});
    return {
      placeId: `osm:${row.place_id || index}`,
      primaryText: parts[0] || fullText,
      secondaryText: parts.slice(1).join(", "),
      fullText,
      ...mapped,
    };
  });
}

function mapNominatimAddress(address) {
  return {
    houseNumber: String(address.house_number || ""),
    street: String(
      address.road || address.pedestrian || address.footway || address.path || "",
    ),
    city: String(
      address.city ||
        address.town ||
        address.village ||
        address.municipality ||
        address.suburb ||
        "",
    ),
    region: String(address.state || address.county || ""),
    postalCode: String(address.postcode || ""),
    countryCode: String(address.country_code || "").toLowerCase(),
  };
}

/** Split "10 Downing Street" → house + street when the primary line starts with digits. */
function splitHouseAndStreet(primary) {
  const text = String(primary || "").trim();
  const match = text.match(/^(\d+[A-Za-z]?)\s+(.+)$/);
  if (!match) {
    return { houseNumber: "", street: text };
  }
  return { houseNumber: match[1], street: match[2] };
}

module.exports = {
  autocompleteAddress,
  placeDetails,
  mapNominatimAddress,
  splitHouseAndStreet,
  mapGoogleComponents,
};
