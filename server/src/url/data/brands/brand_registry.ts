// GENERATED FILE — DO NOT EDIT.
// Produced by scripts/build_brands.mjs from
// src/url/data/brands/brands.source.json.
// Regenerate with `npm run build:brands`;
// test/url/brand_registry.test.ts fails if this file and the source disagree.
//
// NOTHING HERE IS A SAFETY CLAIM. A domain listed below is a domain an
// authoritative publisher associated with an organisation. A real bank's real
// domain can still serve a compromised or malicious page. See
// src/url/data/brands/README.md.

/// Bumped on every registry change, and reported as `sourceVersion` on every
/// finding the registry produces, so an old finding stays traceable.
export const BRAND_REGISTRY_VERSION = '2026-11-24-3';

/// SHA-256 of brands.source.json, so staleness is detectable without it.
export const BRAND_REGISTRY_DIGEST = '2fdb02cecef3e046d151800f30f6a0df4a366c63eade500bfad29158b9a394ae';

export const BRAND_ENTRY_COUNT = 13;
export const BRAND_DOMAIN_COUNT = 15;

/// Domains that cleared BOTH gates — independent publishers and human
/// review — and may therefore attribute and anchor findings.
export const USABLE_DOMAIN_COUNT = 0;

/// Distinct PUBLISHERS a domain needs. Publications of one institution
/// collapse to one publisher.
export const REQUIRED_PUBLISHERS = 2;

/// Of those publishers, how many must NOT be the subject of the claim.
/// An organisation's own filings can corroborate a third party but can never
/// be the only voices.
export const REQUIRED_THIRD_PARTY_PUBLISHERS = 1;

/// A gate a domain has not cleared.
export type BlockedBy =
  /// Fewer than `REQUIRED_PUBLISHERS` distinct publishing institutions.
  | 'independence'
  /// Enough publishers, but all of them are the subject of the claim.
  | 'third_party_corroboration'
  /// No named human has inspected the evidence.
  | 'review';

/// One domain an authoritative publisher associated with a brand.
export interface BrandDomainRecord {
  readonly domain: string;
  /// Ids of the distinct sources that named THIS domain.
  readonly sourceIds: readonly string[];
  readonly sourceCount: number;
  /// Distinct publishing INSTITUTIONS behind those sources. Two
  /// publications of one institution appear here once.
  readonly publishers: readonly string[];
  readonly publisherCount: number;
  /// The subset of `publishers` that are not the subject of the claim.
  readonly thirdPartyPublishers: readonly string[];
  readonly thirdPartyPublisherCount: number;
  readonly independence: 'independent' | 'single_publisher';
  /// Dates of the dated evidence items, if any. Null where no source
  /// publishes a date — the Bank of Israel publications do not.
  readonly oldestEvidenceOn: string | null;
  readonly newestEvidenceOn: string | null;
  /// Whether this domain may produce attribution and anchor findings.
  /// False means "listed, but not evidence" — it still protects the domain
  /// from being reported as an imitation of its own brand.
  readonly usable: boolean;
  /// Every gate not cleared. Empty exactly when `usable`.
  readonly blockedBy: readonly BlockedBy[];
}

export interface BrandRecord {
  readonly id: string;
  readonly sector: string;
  readonly displayName: { readonly he?: string; readonly en: string; readonly ar?: string };
  readonly distinctiveTokens: readonly string[];
  readonly domains: readonly BrandDomainRecord[];
  readonly reviewStatus: 'pending' | 'approved';
  /// Null until a named human has inspected the evidence and approved it.
  readonly reviewedBy: string | null;
  readonly reviewedOn: string | null;
  readonly reviewDueOn: string | null;
}

export interface SourceRecord {
  /// The publishing INSTITUTION. Sources sharing this are not independent.
  readonly publisherId: string;
  readonly publisher: string;
  /// Whether the publisher is the subject of its own claim. A
  /// `first_party` source is self-attestation: stronger than a web-page
  /// claim when filed under a statutory duty, but never corroboration on its
  /// own.
  readonly attestation: 'first_party' | 'third_party';
  readonly title: string;
  readonly urls: readonly string[];
  /// When the source itself was published, where it states one.
  readonly publishedOn: string | null;
  readonly retrievedOn: string;
  readonly countsAs?: string;
}

/// Where each claim came from, for provenance in the finding text.
export const BRAND_SOURCES: Readonly<Record<string, SourceRecord>> = {
  "boi-zahav": {
    "publisherId": "bank-of-israel",
    "publisher": "Bank of Israel",
    "attestation": "third_party",
    "title": "Zahav (RTGS) Participants' Websites",
    "urls": [
      "https://www.boi.org.il/en/economic-roles/payment-systems/payment-systems-in-israel/zahav/zahav-participants-websites/",
      "https://boi.org.il/roles/paymentsystems/ilpaymentsystems/zahav/zahavparticipants/"
    ],
    "publishedOn": null,
    "retrievedOn": "2026-11-24",
    "countsAs": "one source"
  },
  "datagov-boi-banks": {
    "publisherId": "bank-of-israel",
    "publisher": "Bank of Israel",
    "attestation": "third_party",
    "title": "Banking corporations dataset (resource 8f994f73-45a5-4544-b808-c9ae593b0eb3), field Internet_Address",
    "urls": [
      "https://data.gov.il/he/datasets/bank_israel/375/8f994f73-45a5-4544-b808-c9ae593b0eb3",
      "https://data.gov.il/api/3/action/datastore_search?resource_id=8f994f73-45a5-4544-b808-c9ae593b0eb3"
    ],
    "publishedOn": null,
    "retrievedOn": "2026-11-24",
    "countsAs": "one source"
  },
  "boi-supervised-list": {
    "publisherId": "bank-of-israel",
    "publisher": "Bank of Israel",
    "attestation": "third_party",
    "title": "Supervised Banking Corporations and Merchant Acquirers",
    "urls": [
      "https://www.boi.org.il/en/economic-roles/supervision-and-regulation/list_supervised"
    ],
    "publishedOn": null,
    "retrievedOn": "2026-11-24",
    "countsAs": "entity existence only — NEVER a domain"
  },
  "magna-hapoalim-2022": {
    "publisherId": "bank-hapoalim",
    "publisher": "Bank Hapoalim B.M. (בנק הפועלים בע\"מ), Israeli registrar number 520000118",
    "attestation": "first_party",
    "title": "Immediate report (דוח מיידי), MAGNA form ת121, reference 2022-01-057550",
    "urls": [
      "https://www.magna.isa.gov.il/public/2022-01-057550/File2022-01-057550.htm"
    ],
    "publishedOn": "2022-05-12",
    "retrievedOn": "2026-11-24",
    "countsAs": "one source"
  },
  "magna-leumi-2024": {
    "publisherId": "bank-leumi",
    "publisher": "Bank Leumi le-Israel B.M. (בנק לאומי לישראל בע\"מ), Israeli registrar number 520018078",
    "attestation": "first_party",
    "title": "Capital and securities-register statement (מצבת הון, הענקת זכויות לרכישת מניות ומרשמי ניירות הערך של התאגיד והשינויים בה), MAGNA form ת087, reference 2024-01-040939",
    "urls": [
      "https://www.magna.isa.gov.il/public/2024-01-040939/File2024-01-040939.htm"
    ],
    "publishedOn": "2024-04-25",
    "retrievedOn": "2026-11-24",
    "countsAs": "one source"
  },
  "magna-fibi-2010": {
    "publisherId": "first-international-bank",
    "publisher": "The First International Bank of Israel Ltd. (הבנק הבינלאומי הראשון לישראל בע\"מ), Israeli registrar number 520029083",
    "attestation": "first_party",
    "title": "Immediate report on the appointment of a senior officer (דוח מיידי על מינוי נושא משרה בכירה), MAGNA form ת091, reference 2010-01-652599",
    "urls": [
      "https://www.magna.isa.gov.il/public/2010-01-652599/File2010-01-652599.htm"
    ],
    "publishedOn": "2010-10-19",
    "retrievedOn": "2026-11-24",
    "countsAs": "one source"
  }
};

export const BRANDS: readonly BrandRecord[] = [
  {
    "id": "bank-hapoalim",
    "sector": "bank",
    "displayName": {
      "he": "בנק הפועלים",
      "en": "Bank Hapoalim B.M."
    },
    "distinctiveTokens": [
      "hapoalim",
      "bankhapoalim"
    ],
    "domains": [
      {
        "domain": "bankhapoalim.co.il",
        "sourceIds": [
          "boi-zahav",
          "datagov-boi-banks",
          "magna-hapoalim-2022"
        ],
        "sourceCount": 3,
        "publishers": [
          "bank-hapoalim",
          "bank-of-israel"
        ],
        "publisherCount": 2,
        "thirdPartyPublishers": [
          "bank-of-israel"
        ],
        "thirdPartyPublisherCount": 1,
        "independence": "independent",
        "oldestEvidenceOn": "2022-05-12",
        "newestEvidenceOn": "2022-05-12",
        "usable": false,
        "blockedBy": [
          "review"
        ]
      },
      {
        "domain": "bankhapoalim.com",
        "sourceIds": [
          "boi-zahav"
        ],
        "sourceCount": 1,
        "publishers": [
          "bank-of-israel"
        ],
        "publisherCount": 1,
        "thirdPartyPublishers": [
          "bank-of-israel"
        ],
        "thirdPartyPublisherCount": 1,
        "independence": "single_publisher",
        "oldestEvidenceOn": null,
        "newestEvidenceOn": null,
        "usable": false,
        "blockedBy": [
          "independence",
          "review"
        ]
      }
    ],
    "reviewStatus": "pending",
    "reviewedBy": null,
    "reviewedOn": null,
    "reviewDueOn": null
  },
  {
    "id": "israel-discount-bank",
    "sector": "bank",
    "displayName": {
      "he": "בנק דיסקונט",
      "en": "Israel Discount Bank Ltd."
    },
    "distinctiveTokens": [
      "discountbank"
    ],
    "domains": [
      {
        "domain": "discountbank.co.il",
        "sourceIds": [
          "boi-zahav",
          "datagov-boi-banks"
        ],
        "sourceCount": 2,
        "publishers": [
          "bank-of-israel"
        ],
        "publisherCount": 1,
        "thirdPartyPublishers": [
          "bank-of-israel"
        ],
        "thirdPartyPublisherCount": 1,
        "independence": "single_publisher",
        "oldestEvidenceOn": null,
        "newestEvidenceOn": null,
        "usable": false,
        "blockedBy": [
          "independence",
          "review"
        ]
      }
    ],
    "reviewStatus": "pending",
    "reviewedBy": null,
    "reviewedOn": null,
    "reviewDueOn": null
  },
  {
    "id": "first-international-bank",
    "sector": "bank",
    "displayName": {
      "he": "הבנק הבינלאומי",
      "en": "The First International Bank of Israel Ltd."
    },
    "distinctiveTokens": [
      "fibi"
    ],
    "domains": [
      {
        "domain": "fibi.co.il",
        "sourceIds": [
          "boi-zahav",
          "datagov-boi-banks",
          "magna-fibi-2010"
        ],
        "sourceCount": 3,
        "publishers": [
          "bank-of-israel",
          "first-international-bank"
        ],
        "publisherCount": 2,
        "thirdPartyPublishers": [
          "bank-of-israel"
        ],
        "thirdPartyPublisherCount": 1,
        "independence": "independent",
        "oldestEvidenceOn": "2010-10-19",
        "newestEvidenceOn": "2010-10-19",
        "usable": false,
        "blockedBy": [
          "review"
        ]
      }
    ],
    "reviewStatus": "pending",
    "reviewedBy": null,
    "reviewedOn": null,
    "reviewDueOn": null
  },
  {
    "id": "mercantile-discount-bank",
    "sector": "bank",
    "displayName": {
      "he": "בנק מרכנתיל דיסקונט",
      "en": "Mercantile Discount Bank Ltd."
    },
    "distinctiveTokens": [
      "mercantile"
    ],
    "domains": [
      {
        "domain": "mercantile.co.il",
        "sourceIds": [
          "boi-zahav",
          "datagov-boi-banks"
        ],
        "sourceCount": 2,
        "publishers": [
          "bank-of-israel"
        ],
        "publisherCount": 1,
        "thirdPartyPublishers": [
          "bank-of-israel"
        ],
        "thirdPartyPublisherCount": 1,
        "independence": "single_publisher",
        "oldestEvidenceOn": null,
        "newestEvidenceOn": null,
        "usable": false,
        "blockedBy": [
          "independence",
          "review"
        ]
      }
    ],
    "reviewStatus": "pending",
    "reviewedBy": null,
    "reviewedOn": null,
    "reviewDueOn": null
  },
  {
    "id": "bank-of-jerusalem",
    "sector": "bank",
    "displayName": {
      "he": "בנק ירושלים",
      "en": "Bank of Jerusalem Ltd."
    },
    "distinctiveTokens": [
      "bankjerusalem"
    ],
    "domains": [
      {
        "domain": "bankjerusalem.co.il",
        "sourceIds": [
          "boi-zahav",
          "datagov-boi-banks"
        ],
        "sourceCount": 2,
        "publishers": [
          "bank-of-israel"
        ],
        "publisherCount": 1,
        "thirdPartyPublishers": [
          "bank-of-israel"
        ],
        "thirdPartyPublisherCount": 1,
        "independence": "single_publisher",
        "oldestEvidenceOn": null,
        "newestEvidenceOn": null,
        "usable": false,
        "blockedBy": [
          "independence",
          "review"
        ]
      }
    ],
    "reviewStatus": "pending",
    "reviewedBy": null,
    "reviewedOn": null,
    "reviewDueOn": null
  },
  {
    "id": "bank-yahav",
    "sector": "bank",
    "displayName": {
      "he": "בנק יהב",
      "en": "Bank Yahav for Government Employees Ltd."
    },
    "distinctiveTokens": [
      "bankyahav"
    ],
    "domains": [
      {
        "domain": "bank-yahav.co.il",
        "sourceIds": [
          "boi-zahav",
          "datagov-boi-banks"
        ],
        "sourceCount": 2,
        "publishers": [
          "bank-of-israel"
        ],
        "publisherCount": 1,
        "thirdPartyPublishers": [
          "bank-of-israel"
        ],
        "thirdPartyPublisherCount": 1,
        "independence": "single_publisher",
        "oldestEvidenceOn": null,
        "newestEvidenceOn": null,
        "usable": false,
        "blockedBy": [
          "independence",
          "review"
        ]
      }
    ],
    "reviewStatus": "pending",
    "reviewedBy": null,
    "reviewedOn": null,
    "reviewDueOn": null
  },
  {
    "id": "one-zero-bank",
    "sector": "bank",
    "displayName": {
      "he": "וואן זירו",
      "en": "One Zero Digital Bank Ltd."
    },
    "distinctiveTokens": [
      "onezerobank"
    ],
    "domains": [
      {
        "domain": "onezerobank.com",
        "sourceIds": [
          "boi-zahav",
          "datagov-boi-banks"
        ],
        "sourceCount": 2,
        "publishers": [
          "bank-of-israel"
        ],
        "publisherCount": 1,
        "thirdPartyPublishers": [
          "bank-of-israel"
        ],
        "thirdPartyPublisherCount": 1,
        "independence": "single_publisher",
        "oldestEvidenceOn": null,
        "newestEvidenceOn": null,
        "usable": false,
        "blockedBy": [
          "independence",
          "review"
        ]
      }
    ],
    "reviewStatus": "pending",
    "reviewedBy": null,
    "reviewedOn": null,
    "reviewDueOn": null
  },
  {
    "id": "bank-leumi",
    "sector": "bank",
    "displayName": {
      "he": "בנק לאומי",
      "en": "Bank Leumi Le-Israel B.M."
    },
    "distinctiveTokens": [
      "bankleumi"
    ],
    "domains": [
      {
        "domain": "leumi.co.il",
        "sourceIds": [
          "boi-zahav",
          "magna-leumi-2024"
        ],
        "sourceCount": 2,
        "publishers": [
          "bank-leumi",
          "bank-of-israel"
        ],
        "publisherCount": 2,
        "thirdPartyPublishers": [
          "bank-of-israel"
        ],
        "thirdPartyPublisherCount": 1,
        "independence": "independent",
        "oldestEvidenceOn": "2024-04-25",
        "newestEvidenceOn": "2024-04-25",
        "usable": false,
        "blockedBy": [
          "review"
        ]
      },
      {
        "domain": "bankleumi.co.il",
        "sourceIds": [
          "datagov-boi-banks"
        ],
        "sourceCount": 1,
        "publishers": [
          "bank-of-israel"
        ],
        "publisherCount": 1,
        "thirdPartyPublishers": [
          "bank-of-israel"
        ],
        "thirdPartyPublisherCount": 1,
        "independence": "single_publisher",
        "oldestEvidenceOn": null,
        "newestEvidenceOn": null,
        "usable": false,
        "blockedBy": [
          "independence",
          "review"
        ]
      }
    ],
    "reviewStatus": "pending",
    "reviewedBy": null,
    "reviewedOn": null,
    "reviewDueOn": null
  },
  {
    "id": "mizrahi-tefahot",
    "sector": "bank",
    "displayName": {
      "he": "בנק מזרחי טפחות",
      "en": "Mizrahi Tefahot Bank Ltd."
    },
    "distinctiveTokens": [
      "mizrahitefahot"
    ],
    "domains": [
      {
        "domain": "mizrahi-tefahot.co.il",
        "sourceIds": [
          "boi-zahav"
        ],
        "sourceCount": 1,
        "publishers": [
          "bank-of-israel"
        ],
        "publisherCount": 1,
        "thirdPartyPublishers": [
          "bank-of-israel"
        ],
        "thirdPartyPublisherCount": 1,
        "independence": "single_publisher",
        "oldestEvidenceOn": null,
        "newestEvidenceOn": null,
        "usable": false,
        "blockedBy": [
          "independence",
          "review"
        ]
      }
    ],
    "reviewStatus": "pending",
    "reviewedBy": null,
    "reviewedOn": null,
    "reviewDueOn": null
  },
  {
    "id": "israel-post",
    "sector": "delivery",
    "displayName": {
      "he": "דואר ישראל",
      "en": "Israel Post"
    },
    "distinctiveTokens": [
      "israelpost"
    ],
    "domains": [
      {
        "domain": "israelpost.co.il",
        "sourceIds": [
          "boi-zahav"
        ],
        "sourceCount": 1,
        "publishers": [
          "bank-of-israel"
        ],
        "publisherCount": 1,
        "thirdPartyPublishers": [
          "bank-of-israel"
        ],
        "thirdPartyPublisherCount": 1,
        "independence": "single_publisher",
        "oldestEvidenceOn": null,
        "newestEvidenceOn": null,
        "usable": false,
        "blockedBy": [
          "independence",
          "review"
        ]
      }
    ],
    "reviewStatus": "pending",
    "reviewedBy": null,
    "reviewedOn": null,
    "reviewDueOn": null
  },
  {
    "id": "postal-bank",
    "sector": "bank",
    "displayName": {
      "he": "בנק הדואר",
      "en": "Postal Bank"
    },
    "distinctiveTokens": [
      "bankhadoar"
    ],
    "domains": [
      {
        "domain": "bankhadoar.co.il",
        "sourceIds": [
          "boi-zahav"
        ],
        "sourceCount": 1,
        "publishers": [
          "bank-of-israel"
        ],
        "publisherCount": 1,
        "thirdPartyPublishers": [
          "bank-of-israel"
        ],
        "thirdPartyPublisherCount": 1,
        "independence": "single_publisher",
        "oldestEvidenceOn": null,
        "newestEvidenceOn": null,
        "usable": false,
        "blockedBy": [
          "independence",
          "review"
        ]
      }
    ],
    "reviewStatus": "pending",
    "reviewedBy": null,
    "reviewedOn": null,
    "reviewDueOn": null
  },
  {
    "id": "bank-massad",
    "sector": "bank",
    "displayName": {
      "he": "בנק מסד",
      "en": "Bank Massad Ltd."
    },
    "distinctiveTokens": [
      "bankmassad"
    ],
    "domains": [
      {
        "domain": "bankmassad.co.il",
        "sourceIds": [
          "datagov-boi-banks"
        ],
        "sourceCount": 1,
        "publishers": [
          "bank-of-israel"
        ],
        "publisherCount": 1,
        "thirdPartyPublishers": [
          "bank-of-israel"
        ],
        "thirdPartyPublisherCount": 1,
        "independence": "single_publisher",
        "oldestEvidenceOn": null,
        "newestEvidenceOn": null,
        "usable": false,
        "blockedBy": [
          "independence",
          "review"
        ]
      }
    ],
    "reviewStatus": "pending",
    "reviewedBy": null,
    "reviewedOn": null,
    "reviewDueOn": null
  },
  {
    "id": "hsbc-israel",
    "sector": "bank",
    "displayName": {
      "he": "HSBC",
      "en": "HSBC Bank plc"
    },
    "distinctiveTokens": [],
    "domains": [
      {
        "domain": "hsbc.co.il",
        "sourceIds": [
          "boi-zahav"
        ],
        "sourceCount": 1,
        "publishers": [
          "bank-of-israel"
        ],
        "publisherCount": 1,
        "thirdPartyPublishers": [
          "bank-of-israel"
        ],
        "thirdPartyPublisherCount": 1,
        "independence": "single_publisher",
        "oldestEvidenceOn": null,
        "newestEvidenceOn": null,
        "usable": false,
        "blockedBy": [
          "independence",
          "review"
        ]
      }
    ],
    "reviewStatus": "pending",
    "reviewedBy": null,
    "reviewedOn": null,
    "reviewDueOn": null
  }
];
