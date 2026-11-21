/**
 * Address autocomplete + place details — Google Places API (New) first,
 * then Nominatim, then Photon (Komoot). UK postcode-shaped queries also
 * try postcodes.io. Reverse geocode powers Find me.
 *
 * Why: Flutter web cannot call Google Places JSON APIs (CORS). A callable
 * keeps the Maps key server-side. Nominatim often rate-limits under burst
 * typing from Cloud Functions, so Photon / postcodes.io keep the finder
 * usable when `GOOGLE_MAPS_API_KEY` is unset.
 */

const GOOGLE_AUTOCOMPLETE =
  "https://places.googleapis.com/v1/places:autocomplete";
const GOOGLE_GEOCODE = "https://maps.googleapis.com/maps/api/geocode/json";
const NOMINATIM_SEARCH = "https://nominatim.openstreetmap.org/search";
const NOMINATIM_REVERSE = "https://nominatim.openstreetmap.org/reverse";
const PHOTON_SEARCH = "https://photon.komoot.io/api/";
const POSTCODES_IO = "https://api.postcodes.io/postcodes";

const OSM_UA = "gudgide-address-finder/1.0 (team@gudgide.com)";

/** Cap provider retries so long typed addresses stay snappy. */
const MAX_QUERY_VARIANTS = 16;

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
      const google = rankByQueryTokens(
        filterByQueryTokens(
          await googleAutocomplete(input, region, mapsApiKey),
          relevanceQuery,
        ),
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
    const osm = rankByQueryTokens(
      filterByQueryTokens(
        await nominatimAutocomplete(input, region),
        relevanceQuery,
      ),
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
    const photon = rankByQueryTokens(
      filterByQueryTokens(
        await photonAutocomplete(input, region),
        relevanceQuery,
      ),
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

/** Prefer predictions that share more tokens with the typed query. */
function rankByQueryTokens(predictions, input) {
  const list = Array.isArray(predictions) ? [...predictions] : [];
  const tokens = significantQueryTokens(input);
  if (tokens.length === 0) return list;
  return list.sort((a, b) => {
    const score = (p) => {
      const hay = String(p?.fullText || p?.primaryText || "").toLowerCase();
      let hits = 0;
      for (const t of tokens) {
        if (tokenMatchesHay(t, hay)) hits += 1;
      }
      return hits;
    };
    return score(b) - score(a);
  });
}

/**
 * Build original + relaxed query variants (Suite/Unit strip, house number strip,
 * drop trailing tokens, UK spelling, drop-one-token for typos). Caps length so
 * we do not hammer providers.
 * @param {string} q
 * @returns {string[]}
 */
function uniqueQueryVariants(q) {
  const out = [];
  const seen = new Set();
  const push = (value) => {
    if (out.length >= MAX_QUERY_VARIANTS) return;
    const v = String(value || "").trim().replace(/\s+/g, " ");
    if (v.length < 2) return;
    const key = v.toLowerCase();
    if (seen.has(key)) return;
    seen.add(key);
    out.push(v);
  };

  const words = q.split(/\s+/).filter(Boolean);

  push(q);
  push(applyUkSpelling(q));

  // Why: one mistyped word ("woodfiled") poisons every prefix/relax variant.
  // Drop the first long token early — users often mistype the building name
  // while street/area tokens are still good ("business centre carr hill").
  if (words.length >= 3) {
    const firstLong = words.findIndex((w) => w.length >= 5);
    if (firstLong >= 0) {
      const withoutFirstLong = words.filter((_, j) => j !== firstLong).join(" ");
      push(withoutFirstLong);
      push(applyUkSpelling(withoutFirstLong));
    }
  }

  // Location tail with expansions — OSM often has the street when not the POI.
  if (words.length >= 2) {
    const tail2 = words.slice(-2).join(" ");
    const tail3 = words.length >= 3 ? words.slice(-3).join(" ") : "";
    push(applyUkSpelling(tail2));
    push(tail2);
    if (tail3) {
      push(applyUkSpelling(tail3));
      push(tail3);
    }
  }

  let cur = q;
  for (let i = 0; i < 4; i += 1) {
    const next = relaxAddressQuery(cur);
    if (!next) break;
    push(next);
    push(applyUkSpelling(next));
    cur = next;
  }

  if (words.length >= 3) {
    for (let i = 0; i < words.length && out.length < MAX_QUERY_VARIANTS; i += 1) {
      if (words[i].length < 5) continue;
      const dropped = words.filter((_, j) => j !== i).join(" ");
      push(dropped);
      push(applyUkSpelling(dropped));
    }
  }

  const sig = significantQueryTokens(q);
  if (sig.length >= 2) {
    push(sig.slice(0, Math.min(3, sig.length)).join(" "));
    push(applyUkSpelling(sig.slice(0, Math.min(3, sig.length)).join(" ")));
  }

  return out;
}

/**
 * UK/US spelling swaps so "business center" can hit "Business Centre".
 * @param {string} raw
 * @returns {string}
 */
function applyUkSpelling(raw) {
  const q = String(raw || "");
  const pairs = [
    ["center", "centre"],
    ["centers", "centres"],
    ["theater", "theatre"],
    ["favor", "favour"],
    ["color", "colour"],
  ];
  let out = q;
  for (const [us, uk] of pairs) {
    const re = new RegExp(`\\b${us}\\b`, "gi");
    if (re.test(out)) {
      out = out.replace(re, uk);
    }
  }
  return expandTruncatedPlaceWords(out);
}

/**
 * Expand common truncated place words (hil→hill) so OSM can match.
 * @param {string} raw
 * @returns {string}
 */
function expandTruncatedPlaceWords(raw) {
  const expansions = {
    hil: "hill",
    rd: "road",
    ave: "avenue",
    ctr: "centre",
    cntre: "centre",
  };
  return String(raw || "")
    .split(/\s+/)
    .map((w) => {
      const key = w.toLowerCase().replace(/[^a-z]/g, "");
      const exp = expansions[key];
      if (!exp) return w;
      // Preserve simple capitalization of the typed token.
      if (w[0] && w[0] === w[0].toUpperCase()) {
        return exp.charAt(0).toUpperCase() + exp.slice(1);
      }
      return exp;
    })
    .join(" ");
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
 * Long mistyped queries require two soft matches so "business" alone cannot keep junk.
 * @param {Array<object>} predictions
 * @param {string} input
 */
function filterByQueryTokens(predictions, input) {
  const list = Array.isArray(predictions) ? predictions : [];
  const tokens = significantQueryTokens(input);
  if (tokens.length === 0) return list;
  const need = tokens.length >= 4 ? 2 : 1;
  return list.filter((p) => {
    const hay = String(p?.fullText || p?.primaryText || "").toLowerCase();
    let hits = 0;
    for (const t of tokens) {
      if (tokenMatchesHay(t, hay)) hits += 1;
      if (hits >= need) return true;
    }
    return false;
  });
}

/**
 * Exact substring, edit-distance-1 (≥5 chars), or shared prefix for long tokens.
 * Why: "woodfiled" must still accept "Woodfield"; "hil" still hits inside "hill".
 * @param {string} token
 * @param {string} hay
 */
function tokenMatchesHay(token, hay) {
  const t = String(token || "").toLowerCase();
  const h = String(hay || "").toLowerCase();
  if (!t || !h) return false;
  if (h.includes(t)) return true;
  if (t.length < 5) return false;
  const words = h.split(/[^a-z0-9]+/).filter(Boolean);
  for (const w of words) {
    if (w.length < 4) continue;
    if (editDistanceAtMost1(t, w)) return true;
    if (t.length >= 6 && w.length >= 6 && t.slice(0, 5) === w.slice(0, 5)) {
      return true;
    }
  }
  return false;
}

/**
 * True when Damerau-Levenshtein distance between a and b is at most 1
 * (insert, delete, substitute, or adjacent transposition — e.g. woodfiled/woodfield).
 */
function editDistanceAtMost1(a, b) {
  if (a === b) return true;
  const la = a.length;
  const lb = b.length;
  if (Math.abs(la - lb) > 1) return false;
  if (la === lb) {
    let diffs = 0;
    let transposeAt = -1;
    for (let i = 0; i < la; i += 1) {
      if (a[i] !== b[i]) {
        diffs += 1;
        if (diffs > 2) return false;
        if (diffs === 1) transposeAt = i;
      }
    }
    if (diffs === 1) return true;
    // Adjacent transposition: two neighbouring chars swapped.
    if (
      diffs === 2 &&
      transposeAt >= 0 &&
      transposeAt + 1 < la &&
      a[transposeAt] === b[transposeAt + 1] &&
      a[transposeAt + 1] === b[transposeAt]
    ) {
      return true;
    }
    return false;
  }
  const longer = la > lb ? a : b;
  const shorter = la > lb ? b : a;
  let i = 0;
  let j = 0;
  let skipped = false;
  while (i < longer.length && j < shorter.length) {
    if (longer[i] === shorter[j]) {
      i += 1;
      j += 1;
      continue;
    }
    if (skipped) return false;
    skipped = true;
    i += 1;
  }
  return true;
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
 * Reverse-geocode a GPS fix into structured address parts (Find me).
 * @param {object} opts
 * @param {number} opts.latitude
 * @param {number} opts.longitude
 * @param {'gb'|'ng'} [opts.regionCode]
 * @param {string} [opts.mapsApiKey]
 * @returns {Promise<{ok: boolean, source?: string, reason?: string} & Partial<AddressComponents & {fullText: string, placeId: string}>}>}
 */
async function reverseGeocodeAddress({
  latitude,
  longitude,
  regionCode,
  mapsApiKey,
}) {
  const lat = Number(latitude);
  const lng = Number(longitude);
  if (!Number.isFinite(lat) || !Number.isFinite(lng)) {
    return { ok: false, reason: "invalid_coordinates" };
  }
  if (Math.abs(lat) > 90 || Math.abs(lng) > 180) {
    return { ok: false, reason: "invalid_coordinates" };
  }
  const region = regionCode === "ng" ? "ng" : "gb";

  if (mapsApiKey) {
    try {
      const google = await googleReverseGeocode(lat, lng, mapsApiKey, region);
      if (google) {
        return { ok: true, source: "google", ...google };
      }
    } catch (err) {
      console.warn("places_reverse_google_failed", err?.message || String(err));
    }
  }

  try {
    const osm = await nominatimReverseGeocode(lat, lng, region);
    if (osm) {
      return { ok: true, source: "nominatim", ...osm };
    }
  } catch (err) {
    console.warn("places_reverse_nominatim_failed", err?.message || String(err));
  }

  return { ok: false, reason: "no_address" };
}

async function googleReverseGeocode(lat, lng, apiKey, regionCode) {
  const url = new URL(GOOGLE_GEOCODE);
  url.searchParams.set("latlng", `${lat},${lng}`);
  url.searchParams.set("key", apiKey);
  url.searchParams.set("language", "en");
  url.searchParams.set("result_type", "street_address|premise|subpremise|route");
  if (regionCode) {
    url.searchParams.set("region", regionCode);
  }
  const res = await fetch(url);
  const data = await res.json();
  if (!res.ok) {
    throw new Error(data?.error_message || `google_geocode_http_${res.status}`);
  }
  if (data.status && data.status !== "OK" && data.status !== "ZERO_RESULTS") {
    throw new Error(`google_geocode_${data.status}`);
  }
  const rows = Array.isArray(data.results) ? data.results : [];
  if (rows.length === 0) return null;
  const row = rows[0];
  const components = mapGoogleGeocodeComponents(row.address_components || []);
  if (components.countryCode && components.countryCode !== regionCode) {
    // Why: still return the address — user may be abroad; UI keeps their country toggle.
  }
  return {
    placeId: String(row.place_id || `geo:${lat},${lng}`),
    fullText: String(row.formatted_address || ""),
    ...components,
  };
}

/** Classic Geocoding API uses short_name / long_name (not Places New longText). */
function mapGoogleGeocodeComponents(rows) {
  const byType = {};
  const shortByType = {};
  for (const row of rows) {
    const types = Array.isArray(row.types) ? row.types : [];
    for (const t of types) {
      byType[t] = row.long_name || row.short_name || "";
      shortByType[t] = row.short_name || row.long_name || "";
    }
  }
  const street = [byType.route, byType.street_address]
    .filter(Boolean)
    .join(" ")
    .trim();
  const countryShort = String(shortByType.country || "").toLowerCase();
  return {
    houseNumber: byType.street_number || "",
    street: street || byType.premise || "",
    line2: byType.subpremise || "",
    city:
      byType.postal_town ||
      byType.locality ||
      byType.sublocality ||
      byType.administrative_area_level_2 ||
      "",
    region: byType.administrative_area_level_1 || "",
    postalCode: byType.postal_code || "",
    countryCode: countryShort === "uk" ? "gb" : countryShort,
  };
}

async function nominatimReverseGeocode(lat, lng, regionCode) {
  const url = new URL(NOMINATIM_REVERSE);
  url.searchParams.set("lat", String(lat));
  url.searchParams.set("lon", String(lng));
  url.searchParams.set("format", "json");
  url.searchParams.set("addressdetails", "1");
  url.searchParams.set("zoom", "18");
  const res = await fetch(url, {
    headers: {
      "User-Agent": OSM_UA,
      Accept: "application/json",
    },
  });
  if (!res.ok) {
    throw new Error(`nominatim_reverse_http_${res.status}`);
  }
  const row = await res.json();
  if (!row || row.error) return null;
  const fullText = String(row.display_name || "").trim();
  if (!fullText) return null;
  const mapped = mapNominatimAddress(row.address || {});
  if (
    mapped.countryCode &&
    regionCode &&
    mapped.countryCode !== regionCode
  ) {
    // Keep result; country mismatch is a soft signal only.
  }
  return {
    placeId: `osm:${row.place_id || `${lat},${lng}`}`,
    fullText,
    ...mapped,
  };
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

  // Why: postcodes.io ids can resolve lat/lng for Discover anchors.
  if (id.startsWith("pc:")) {
    const code = id.slice(3);
    const geo = await geocodeUkPostcode(code);
    if (!geo.ok) return { ok: false, reason: geo.reason || "pc_geocode_failed" };
    return {
      ok: true,
      source: "postcodes.io",
      houseNumber: "",
      street: "",
      city: geo.city || "",
      region: "",
      postalCode: geo.postalCode || code,
      fullText: geo.postalCode || code,
      lat: geo.lat,
      lng: geo.lng,
    };
  }

  // Why: Nominatim/Photon predictions already embed components;
  // osm: / photon: ids are not Google place resources.
  if (id.startsWith("osm:") || id.startsWith("photon:")) {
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
  const lat = Number(row.latitude);
  const lng = Number(row.longitude);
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
    ...(Number.isFinite(lat) ? { lat } : {}),
    ...(Number.isFinite(lng) ? { lng } : {}),
  };
}

/**
 * Resolve WGS84 for a UK postcode via postcodes.io (Discover Near Me anchor).
 * @param {string} postalCode
 * @returns {Promise<{ ok: boolean, lat?: number, lng?: number, postalCode?: string, city?: string, reason?: string }>}
 */
async function geocodeUkPostcode(postalCode) {
  const cleaned = String(postalCode || "")
    .trim()
    .toUpperCase()
    .replace(/\s+/g, "");
  if (!cleaned) return { ok: false, reason: "missing_postcode" };
  try {
    const res = await fetch(`${POSTCODES_IO}/${encodeURIComponent(cleaned)}`);
    if (res.status === 404) return { ok: false, reason: "not_found" };
    if (!res.ok) return { ok: false, reason: `http_${res.status}` };
    const data = await res.json();
    const row = data?.result;
    if (!row) return { ok: false, reason: "not_found" };
    const lat = Number(row.latitude);
    const lng = Number(row.longitude);
    if (!Number.isFinite(lat) || !Number.isFinite(lng)) {
      return { ok: false, reason: "no_coordinates" };
    }
    return {
      ok: true,
      lat,
      lng,
      postalCode: String(row.postcode || postalCode),
      city: String(row.admin_district || row.parish || ""),
    };
  } catch (err) {
    return { ok: false, reason: err?.message || "geocode_failed" };
  }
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
  reverseGeocodeAddress,
  geocodeUkPostcode,
  mapNominatimAddress,
  splitHouseAndStreet,
  mapGoogleComponents,
  mapGoogleGeocodeComponents,
  looksLikeUkPostcode,
  relaxAddressQuery,
  applyUkSpelling,
  uniqueQueryVariants,
  filterByQueryTokens,
  rankByQueryTokens,
  significantQueryTokens,
  tokenMatchesHay,
  editDistanceAtMost1,
};
