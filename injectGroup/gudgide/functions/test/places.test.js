const { describe, it } = require("node:test");
const assert = require("node:assert/strict");
const {
  looksLikeUkPostcode,
  splitHouseAndStreet,
  mapNominatimAddress,
  mapGoogleComponents,
  relaxAddressQuery,
  uniqueQueryVariants,
  filterByQueryTokens,
  significantQueryTokens,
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
});
