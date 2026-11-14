# Two-speed AI verification & caching

**Product:** gudgide Community  
**Status:** Implemented (MVP gate) — volatility TTL + conditional Search + allowlist citation filter shipped; corpus watcher still separate board item  
**HLD parent:** [../architecture.md](../architecture.md)  
**Companions:** [chat-data-tiers.md](./chat-data-tiers.md) · [iso-document-control.md](./iso-document-control.md) (ISO Document Control matrix / owners / audit archive)

## Goal

Deliver **up-to-date** diaspora guidance (visas, fees, healthcare registration) without paying live web-search / grounding tokens on **every** chat message. Strategy: **verify once, reuse many times** — internal KB first; scoped live verification only on miss or expired volatility TTL.

## Team decisions (adopt / cut)

| Idea | Decision |
| --- | --- |
| Check-before-answer gate (internal KB first) | **Adopt** |
| Volatility TTL (7 / 30 / 180 days by category) | **Adopt** — replaces flat 90-day SLA |
| Conditional Google Search (not always-on) | **Adopt** |
| Domain allowlist enforced in code | **Adopt** |
| Proactive GOV.UK / feed watcher | **Adopt** (Cloud Scheduler + Function) |
| Citation + verified-date enforcement | **Adopt** |
| Conflict quarantine → HITL / admin | **Adopt** (reuse `escalations`) |
| Vertex Context Caching | **Defer** until static prompt blocks are large |
| Partner push webhooks | **Schema now; portal later** |

## As-built gap

Today `ragChat` always attaches Google Search (`functions/lib/vertexAgent.js`). Corpus freshness is a single global `RAG_FRESHNESS_DAYS` (default 90) on `fetchedAt` (`functions/lib/corpus.js`). Refresh is manual `npm run seed:corpus`. No domain post-filter, no watcher, no prompt cache.

---

## Knowledge model

### Evolve `ragCorpus/{id}`

| Field | Purpose |
| --- | --- |
| `title`, `summary`, `url`, `tags` | Existing |
| `sourceAuthority` / `sourceDomain` | Allowlist membership |
| `fetchedAt` | Original fetch / seed time |
| `lastVerifiedAt` | Last successful verify (watcher or live gate) |
| `volatilityTtlDays` | 7 / 30 / 180 by category |
| `contentHash` | Diff target for watcher |
| `status` | `active` \| `quarantined` \| `stale` |

### Optional `verifiedRules/{id}`

Structured facts (fees, salary thresholds, dependent rules) when a free-text corpus chunk is awkward:

| Field | Purpose |
| --- | --- |
| `country`, `topic`, `ruleKey` | Lookup keys |
| `value`, `summary` | Human-readable fact |
| `sourceUrl`, `sourceDomain` | Citation |
| `lastVerifiedAt`, `volatilityTtlDays` | Freshness |
| `status` | `active` \| `quarantined` |
| `partnerId?` | When fed by partner webhook |

### Volatility defaults (ISO tiers)

| ISO tier | Category | TTL |
| --- | --- | --- |
| 1 | Immigration & visa rules / fees / thresholds | **7 days** |
| 2 | Partner pricing & agency services | **30–90 days** |
| 3 | General relocation / cultural tips | **180 days** |

Owner, version, `nextReviewDate`, and audit archive rules: [iso-document-control.md](./iso-document-control.md).

Legacy env `RAG_FRESHNESS_DAYS` remains a fallback ceiling until all docs carry `volatilityTtlDays`.

### Domain allowlist (MVP)

- `gov.uk` (and subdomains)
- `nhs.uk`
- `moneyhelper.org.uk`
- Partner domains from an allowlist config doc (`config/aiAllowlist`)
- Additional destination portals (e.g. `canada.ca`, `uscis.gov`, `make-it-in-germany.com`) only when those corridors/rooms ship

Citations and grounding URIs that fail the allowlist are **dropped** server-side (not prompt-only).

---

## Request path (1.5–3s target)

```mermaid
sequenceDiagram
  participant User
  participant Rag as ragChat
  participant KB as ragCorpus_verifiedRules
  participant Live as Scoped_whitelist_grounding
  participant Hitl as escalations

  User->>Rag: question
  Rag->>Rag: Intent_entity_router_Flash
  Rag->>KB: Internal_lookup
  alt fresh_hit
    Rag-->>User: Answer_plus_Verified_badge
  else miss_or_TTL_expired
    Rag->>Live: Scoped_live_verify
    alt match_or_update
      Live->>KB: Update_lastVerifiedAt_or_overwrite
      Rag-->>User: Answer_plus_source_badge
    else major_conflict_high_stakes
      Live->>Hitl: Quarantine_flag
      Rag-->>User: Official_link_plus_caution
    end
  end
```

1. **Intent & entity router** (Gemini Flash, ~150 tokens) → country, topic, category, stakes (`high` for fees/thresholds/deadlines).
2. **Internal DB lookup** — `ragCorpus` / `verifiedRules` / optional `communityWisdom` top-k.
3. **Freshness check** — `now - lastVerifiedAt <= volatilityTtlDays`.
4. **If fresh** — answer immediately; attach `sourceUrl` + `Verified against {domain} on {date}` badge; **no Google Search tool**.
5. **If expired / miss** — scoped live verification (Flash + grounding restricted to allowlist / site: filters); compare to stored summary/hash.
6. **Match** → bump `lastVerifiedAt`. **Material change** → overwrite KB + admin alert. **High-stakes contradiction** → `status: quarantined` + HITL / admin review; user still gets official link + caution (do not invent a reconciled fee).
7. **Citation enforcement** — system prompt **and** server post-check: high-stakes claims require `sourceUrl` + `verifiedDate` or refuse / escalate.

### Community wisdom (Tier 3)

When answering “how did people solve X?”, retrieve distilled `communityWisdom` vectors **in addition to** official KB. Wisdom never overrides a quarantined or expired official rule without a live verify step.

---

## Proactive watcher

- **Trigger:** Cloud Scheduler daily (and optional RSS/webhook push).
- **Job:** Cloud Function walks allowlisted feed URLs / corpus docs near TTL expiry.
- **Action:** Flash extract + diff vs `contentHash` / summary.
  - No material change → `lastVerifiedAt = now` (cheap).
  - Change → update summary/hash, notify admin, flag users in related journey stages when product wiring exists.
- Replaces “only manual `seed:corpus`” as the primary freshness path; seed script remains for bootstrap.

---

## Partner updates (schema now)

`verifiedRules` may be upserted by a future partner webhook / portal:

- Authenticated partner role → write only their `partnerId` rows.
- AI must prefer partner-pushed rates over scraped marketing pages.
- Portal UI is **out of this design slice**; schema + security rules sketch only.

---

## Deferred

| Item | When |
| --- | --- |
| Vertex Context Caching | System / partner directory prompt blocks are large enough that cache hit rate pays for itself |
| Partner portal UI | After partner contracts + webhook auth |
| AlloyDB / dedicated Vector Search | Only if Firestore vector QPS/cost becomes limiting |

---

## Mapping to existing code

| Surface | Change direction |
| --- | --- |
| `functions/lib/corpus.js` | Per-doc TTL; `lastVerifiedAt`; prefer fresh by volatility |
| `functions/lib/vertexAgent.js` | Attach Google Search **only** when gate says live verify; post-filter citations |
| `functions/index.js` `ragChat` | Intent router → check-before-answer; verified badge fields on response |
| `lib/services/rag_client.dart` | Surface `verifiedAt` / badge in UI |
| New scheduled Function | Corpus watcher |
| `config/aiAllowlist` | Domains + partner hosts |

## Done when (design)

- [x] Two-speed gate and volatility TTLs documented
- [x] Allowlist + citation/HITL quarantine rules explicit
- [x] Watcher and partner schema noted; context cache deferred
- [x] Linked from architecture + ops + SRS Should list
