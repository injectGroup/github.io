const { describe, it } = require("node:test");
const assert = require("node:assert/strict");
const {
  looksLikeUkPostcode,
  splitHouseAndStreet,
  mapNominatimAddress,
  mapGoogleComponents,
  mapGoogleGeocodeComponents,
  relaxAddressQuery,
  applyUkSpelling,
  uniqueQueryVariants,
  filterByQueryTokens,
  significantQueryTokens,
  tokenMatchesHay,
  editDistanceAtMost1,
} = require("../lib/places");

describe("places helpers", () => {
  it("detects UK postcodes loosely", () => {
    assert.equal(looksLikeUkPostcode("SW1A 2AA"), true);
    assert.equal(looksLikeUkPostcode("sw1a2aa"), true);
    assert.equal(looksLikeUkPostcode("SW1A"), true);
    assert.equal(looksLikeUkPostcode("M1"), true);
    assert.equal(looksLikeUkPostcode("10 Downing"), false);
  });

  it("splits house number from primary street line", () => {
    assert.deepEqual(splitHouseAndStreet("10 Downing Street"), {
      houseNumber: "10",
      street: "Downing Street",
    });
    assert.deepEqual(splitHouseAndStreet("Downing Street"), {
      houseNumber: "",
      street: "Downing Street",
    });
  });

  it("maps nominatim address parts", () => {
    const mapped = mapNominatimAddress({
      house_number: "10",
      road: "Downing Street",
      city: "London",
      postcode: "SW1A 2AA",
      country_code: "gb",
    });
    assert.equal(mapped.houseNumber, "10");
    assert.equal(mapped.street, "Downing Street");
    assert.equal(mapped.postalCode, "SW1A 2AA");
    assert.equal(mapped.countryCode, "gb");
  });

  it("maps google address components", () => {
    const mapped = mapGoogleComponents([
      { types: ["street_number"], longText: "10" },
      { types: ["route"], longText: "Downing Street" },
      { types: ["postal_town"], longText: "London" },
      { types: ["postal_code"], longText: "SW1A 2AA" },
      { types: ["country"], shortText: "GB" },
    ]);
    assert.equal(mapped.houseNumber, "10");
    assert.equal(mapped.street, "Downing Street");
    assert.equal(mapped.city, "London");
    assert.equal(mapped.postalCode, "SW1A 2AA");
  });

  it("relaxes suite / house prefixes for OSM matching", () => {
    // Why: Suite/Unit strip also consumes the following unit number.
    assert.equal(
      relaxAddressQuery("Suit 15 Woodfield Business"),
      "Woodfield Business",
    );
    assert.equal(relaxAddressQuery("15 Woodfield Business"), "Woodfield Business");
    assert.equal(relaxAddressQuery("Suite 4A High Street"), "High Street");
  });

  it("builds unique relaxed query variants", () => {
    const variants = uniqueQueryVariants("Suit 15 Woodfield Business");
    assert.equal(variants[0], "Suit 15 Woodfield Business");
    assert.ok(variants.includes("Woodfield Business"));
    assert.ok(variants.includes("Woodfield"));
  });

  it("filters photon-style junk by query tokens", () => {
    assert.deepEqual(significantQueryTokens("Suit 15 Woodfield Business"), [
      "woodfield",
      "business",
    ]);
    const filtered = filterByQueryTokens(
      [
        { fullText: "52 Upper Street, London, England" },
        { fullText: "Woodfield Business Centre, Doncaster" },
      ],
      "Suit 15 Woodfield Business",
    );
    assert.equal(filtered.length, 1);
    assert.match(filtered[0].fullText, /Woodfield/i);
  });

  it("recovers long mistyped Woodfield / Carr Hill queries", () => {
    const q = "woodfiled business center carr hil";
    const variants = uniqueQueryVariants(q);
    assert.ok(variants.includes(q));
    assert.ok(
      variants.some((v) => /centre/i.test(v)),
      "should try UK spelling centre",
    );
    assert.ok(
      variants.some((v) => !/woodfiled/i.test(v) && /business/i.test(v)),
      "should drop mistyped woodfiled token",
    );
    assert.equal(editDistanceAtMost1("woodfiled", "woodfield"), true);
    assert.equal(tokenMatchesHay("woodfiled", "woodfield business centre"), true);
    const filtered = filterByQueryTokens(
      [
        { fullText: "52 Upper Street, London, England" },
        {
          fullText:
            "Woodfield Business Centre, Carr Hill, Doncaster DN4 8DE, UK",
        },
      ],
      q,
    );
    assert.equal(filtered.length, 1);
    assert.match(filtered[0].fullText, /Woodfield/i);
  });

  it("maps classic Google Geocoding components", () => {
    const mapped = mapGoogleGeocodeComponents([
      { types: ["street_number"], long_name: "15", short_name: "15" },
      {
        types: ["route"],
        long_name: "Carr Hill",
        short_name: "Carr Hill",
      },
      {
        types: ["postal_town"],
        long_name: "Doncaster",
        short_name: "Doncaster",
      },
      {
        types: ["postal_code"],
        long_name: "DN4 8DE",
        short_name: "DN4 8DE",
      },
      { types: ["country"], long_name: "United Kingdom", short_name: "GB" },
    ]);
    assert.equal(mapped.houseNumber, "15");
    assert.equal(mapped.street, "Carr Hill");
    assert.equal(mapped.city, "Doncaster");
    assert.equal(mapped.postalCode, "DN4 8DE");
    assert.equal(mapped.countryCode, "gb");
  });

  it("applies UK spelling for centre", () => {
    assert.equal(applyUkSpelling("business center"), "business centre");
  });
});
