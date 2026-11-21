/**
 * Address autocomplete + place details — Google Places API (New) first,
 * then Nominatim, then Photon (Komoot). UK postcode-shaped queries also
 * try postcodes.io.
 *
 * Why: Flutter web cannot call Google Places JSON APIs (CORS). A callable
 * keeps the Maps key server-side. Nominatim often rate-limits under burst
 * typing from Cloud Functions, so Photon / postcodes.io keep the finder
 * usable when `GOOGLE_MAPS_API_KEY` is unset.
 */

const GOOGLE_AUTOCOMPLETE =
  "https://places.googleapis.com/v1/places:autocomplete";
const NOMINATIM_SEARCH = "https://nominatim.openstreetmap.org/search";
const PHOTON_SEARCH = "https://photon.komoot.io/api/";
const POSTCODES_IO = "https://api.postcodes.io/postcodes";

const OSM_UA = "gudgide-address-finder/1.0 (team@gudgide.com)";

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
  const q = String(input || "").trim().replace(/\s+/g, " ");
  if (q.length < 2) {
    return { predictions: [], source: "none" };
  }
  const region = regionCode === "ng" ? "ng" : "gb";

  // Why: users often type "Suite 15 Woodfield…" — providers miss the full
  // string but hit after stripping unit/house prefixes. Try original first,
  // then progressively relaxed variants.
  const variants = uniqueQueryVariants(q);
  for (const variant of variants) {
    const hit = await autocompleteOnce({
      input: variant,
      region,
      mapsApiKey,
      // Score against the typed string so relaxed hits still look relevant.
      relevanceQuery: q,
    });
    if (hit.predictions.length > 0) {
      return hit;
    }
  }

  return { predictions: [], source: "none" };
}

/**
 * Single-pass provider chain (Google → postcodes.io → Nominatim → Photon).
 * @param {{ input: string, region: 'gb'|'ng', mapsApiKey?: string, relevanceQuery: string }} opts
 */
async function autocompleteOnce({ input, region, mapsApiKey, relevanceQuery }) {
  if (mapsApiKey) {
    try {
      const google = filterByQueryTokens(
        await googleAutocomplete(input, region, mapsApiKey),
        relevanceQuery,
      );
      if (google.length > 0) {
        return { predictions: google, source: "google" };
      }
    } catch (err) {
      console.warn("places_google_failed", err?.message || String(err));
    }
  }

  // Why: UK users often type a postcode first; postcodes.io is cloud-friendly.
  if (region === "gb" && looksLikeUkPostcode(input)) {
    try {
      const pc = await postcodesIoAutocomplete(input);
      if (pc.length > 0) {
        return { predictions: pc, source: "postcodes.io" };
      }
    } catch (err) {
      console.warn("places_postcodes_io_failed", err?.message || String(err));
    }
  }

  try {
    const osm = filterByQueryTokens(
      await nominatimAutocomplete(input, region),
      relevanceQuery,
    );
    if (osm.length > 0) {
      return { predictions: osm, source: "nominatim" };
    }
  } catch (err) {
    console.warn("places_nominatim_failed", err?.message || String(err));
  }

  try {
    // Why: Photon is fuzzy and can return unrelated streets; require token overlap.
    const photon = filterByQueryTokens(
      await photonAutocomplete(input, region),
      relevanceQuery,
    );
    if (photon.length > 0) {
      return { predictions: photon, source: "photon" };
    }
  } catch (err) {
    console.warn("places_photon_failed", err?.message || String(err));
  }

  return { predictions: [], source: "none" };
}

/**
 * Build original + relaxed query variants (Suite/Unit strip, house number strip,
 * drop trailing tokens). Caps length so we do not hammer providers.
 * @param {string} q
 * @returns {string[]}
 */
function uniqueQueryVariants(q) {
  const out = [];
  const seen = new Set();
  const push = (value) => {
    const v = String(value || "").trim().replace(/\s+/g, " ");
    if (v.length < 2) return;
    const key = v.toLowerCase();
    if (seen.has(key)) return;
    seen.add(key);
    out.push(v);
  };

  push(q);
  let cur = q;
  for (let i = 0; i < 4; i += 1) {
    const next = relaxAddressQuery(cur);
    if (!next) break;
    push(next);
    cur = next;
  }
  return out;
}

/**
 * Broaden a typed address so OSM/Photon can match.
 * e.g. "Suit 15 Woodfield Business" → "15 Woodfield Business" → "Woodfield Business"
 * @param {string} raw
 * @returns {string}
 */
function relaxAddressQuery(raw) {
  const q = String(raw || "").trim().replace(/\s+/g, " ");
  if (q.length < 2) return "";

  const withoutUnit = q
    .replace(
      /^(suite?|unit|flat|apt\.?|apartment|floor)\s*[A-Za-z0-9/-]*\s+/i,
      "",
    )
    .trim();
  if (
    withoutUnit.length >= 2 &&
    withoutUnit.toLowerCase() !== q.toLowerCase()
  ) {
    return withoutUnit;
  }

  const withoutHouse = q.replace(/^\d+[A-Za-z]?\s+/, "").trim();
  if (
    withoutHouse.length >= 2 &&
    withoutHouse.toLowerCase() !== q.toLowerCase()
  ) {
    return withoutHouse;
  }

  const parts = q.split(" ").filter(Boolean);
  // Why: "Woodfield Business" is often missing from OSM; "Woodfield" still hits.
  if (parts.length >= 2) {
    return parts.slice(0, -1).join(" ").trim();
  }

  return "";
}

/**
 * Drop provider hits that share no tokens with what the user typed.
 * Why: Photon especially returns distant fuzzy matches that look like "search broken".
 * Require at least one significant token so relaxed single-word retries still pass.
 * @param {Array<object>} predictions
 * @param {string} input
 */
function filterByQueryTokens(predictions, input) {
  const list = Array.isArray(predictions) ? predictions : [];
  const tokens = significantQueryTokens(input);
  if (tokens.length === 0) return list;
  return list.filter((p) => {
    const hay = String(p?.fullText || p?.primaryText || "").toLowerCase();
    return tokens.some((t) => hay.includes(t));
  });
}

/** Tokens worth matching (≥3 chars), skipping suite/flat noise words. */
function significantQueryTokens(input) {
  const stop = new Set([
    "suite",
    "suit",
    "unit",
    "flat",
    "apt",
    "apartment",
    "floor",
    "the",
    "and",
    "for",
  ]);
  return String(input || "")
    .toLowerCase()
    .split(/[^a-z0-9]+/)
    .filter((t) => t.length >= 3 && !stop.has(t) && !/^\d+[a-z]?$/.test(t));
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

  // Why: Nominatim/Photon/postcodes predictions already embed components;
  // osm: / photon: / pc: ids are not Google place resources.
  if (
    id.startsWith("osm:") ||
    id.startsWith("photon:") ||
    id.startsWith("pc:")
  ) {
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
      "User-Agent": OSM_UA,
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

/**
 * Photon (Komoot) — OpenStreetMap-based fallback when Nominatim fails.
 * Filter client-side to UK / Nigeria.
 */
async function photonAutocomplete(input, regionCode) {
  const url = new URL(PHOTON_SEARCH);
  url.searchParams.set("q", input);
  url.searchParams.set("limit", "8");
  url.searchParams.set("lang", "en");
  const want = regionCode === "ng" ? "ng" : "gb";
  const res = await fetch(url, {
    headers: {
      "User-Agent": OSM_UA,
      Accept: "application/json",
    },
  });
  if (!res.ok) {
    throw new Error(`photon_http_${res.status}`);
  }
  const data = await res.json();
  const features = Array.isArray(data.features) ? data.features : [];
  return features
    .map((f, index) => mapPhotonFeature(f, index))
    .filter((p) => p.fullText)
    .filter((p) => !p.countryCode || p.countryCode === want)
    .slice(0, 6);
}

function mapPhotonFeature(feature, index) {
  const props = feature?.properties || {};
  const houseNumber = String(props.housenumber || "");
  const street = String(props.street || props.name || "");
  const city = String(props.city || props.town || props.village || "");
  const region = String(props.state || props.county || "");
  const postalCode = String(props.postcode || "");
  const countryCode = String(props.countrycode || "").toLowerCase();
  const name = String(props.name || "");
  const primary =
    [houseNumber, street || name].filter(Boolean).join(" ").trim() || name;
  const secondary = [city, region, postalCode, props.country]
    .filter(Boolean)
    .join(", ");
  const fullText = [primary, secondary].filter(Boolean).join(", ");
  const osmType = String(props.osm_type || "n").charAt(0);
  const osmId = props.osm_id != null ? `${osmType}${props.osm_id}` : index;
  return {
    placeId: `photon:${osmId}`,
    primaryText: primary,
    secondaryText: secondary,
    fullText,
    houseNumber,
    street: street || (houseNumber ? "" : name),
    city,
    region,
    postalCode,
    countryCode,
  };
}

/** Loose UK postcode detector (outcode or full). */
function looksLikeUkPostcode(raw) {
  const q = String(raw || "").trim().toUpperCase().replace(/\s+/g, " ");
  return /^(GIR\s?0AA|[A-Z]{1,2}\d[A-Z\d]?\s?\d[A-Z]{2}|[A-Z]{1,2}\d[A-Z\d]?)$/.test(
    q,
  );
}

async function postcodesIoAutocomplete(input) {
  const cleaned = String(input || "").trim().toUpperCase().replace(/\s+/g, "");
  if (/^[A-Z]{1,2}\d[A-Z\d]?\d[A-Z]{2}$/.test(cleaned) || cleaned === "GIR0AA") {
    const res = await fetch(`${POSTCODES_IO}/${encodeURIComponent(cleaned)}`);
    if (res.status === 404) return [];
    if (!res.ok) throw new Error(`postcodes_io_http_${res.status}`);
    const data = await res.json();
    const row = data?.result;
    if (!row) return [];
    return [mapPostcodesIoResult(row)];
  }
  const res = await fetch(
    `${POSTCODES_IO}/${encodeURIComponent(cleaned)}/autocomplete`,
  );
  if (!res.ok) throw new Error(`postcodes_io_auto_http_${res.status}`);
  const data = await res.json();
  const codes = Array.isArray(data?.result) ? data.result.slice(0, 6) : [];
  const detailed = await Promise.all(
    codes.map(async (code) => {
      try {
        const r = await fetch(`${POSTCODES_IO}/${encodeURIComponent(code)}`);
        if (!r.ok) return null;
        const body = await r.json();
        return body?.result ? mapPostcodesIoResult(body.result) : null;
      } catch (_) {
        return null;
      }
    }),
  );
  return detailed.filter(Boolean);
}

function mapPostcodesIoResult(row) {
  const postalCode = String(row.postcode || "");
  const city = String(
    row.admin_district || row.parish || row.nuts || row.region || "",
  );
  const region = String(row.region || row.european_electoral_region || "");
  const primary = postalCode;
  const secondary = [city, region, "United Kingdom"].filter(Boolean).join(", ");
  return {
    placeId: `pc:${postalCode.replace(/\s+/g, "")}`,
    primaryText: primary,
    secondaryText: secondary,
    fullText: [primary, secondary].filter(Boolean).join(", "),
    houseNumber: "",
    street: "",
    city,
    region,
    postalCode,
    countryCode: "gb",
  };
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
  looksLikeUkPostcode,
  relaxAddressQuery,
  uniqueQueryVariants,
  filterByQueryTokens,
  significantQueryTokens,
};
