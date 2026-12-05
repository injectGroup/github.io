# Topic research — AI briefs under every chat topic

**Product:** gudgide Admin dashboard
**Status:** Built; Functions and rules not yet deployed
**Parents:** [chat-tagging.md](./chat-tagging.md) · [iso-document-control.md](./iso-document-control.md)

## What it does

The AI researches every chat `#topic` (63 topics; the three room tags are not subjects) with live Google Search through Vertex. Each result is a dated, sourced brief that staff read in **Admin → Topic research**, grouped by bucket. Each brief is renewed on a review date.

Staff use it to learn the subject and to check what the AI says. It is **not** shown to members and chat does **not** answer from it: Tier 1 content (visa, tax, benefits) needs human review before it can ground advice, and that path is still Knowledge reviews.

## Flow

```mermaid
flowchart LR
  Sched["refreshTopicResearchDue (daily 03:00 UTC)"] --> Pick["pickDueTopics"]
  Staff["Admin: Research now"] --> One["refreshTopicResearch (staff callable)"]
  Pick --> R["researchTopic"]
  One --> R
  R --> G["Gemini + Google Search"]
  G --> V["verify sources, normalise brief"]
  V --> S["topicResearch/{tag}"]
  V --> A["knowledgeVersions (prior brief)"]
  S --> Admin["Admin: Topic research"]
```

## Review dates

Cadence reuses the ISO cycles in `documentControl.js`.

| Tier | Topics | Renewed every |
| --- | --- | --- |
| 1 | Immigration & Legal, Banking & Finance, Family & Education, plus `#council-tax`, `#tv-licence`, `#tenancy-rights` | 7 days |
| 2 | Employment & Career, Housing, Healthcare, Service requests, Fraud / Scams & Safety | 90 days |
| 3 | Lifecycle transitions | 180 days |

- Never-researched topics go first (Tier 1 first), then the longest overdue.
- Each daily run researches at most 8 topics within a 7-minute budget, so the first full pass takes about 8 days and later runs only touch what is due.
- A failed topic keeps its old brief, records `lastError`, and retries after 24 hours.
- Staff can refresh one topic at any time (2-minute cooldown per topic).

## Stored data: `topicResearch/{tag}`

Staff read only; written by Functions (Admin SDK).

| Field | Meaning |
| --- | --- |
| `bucket`, `stages`, `taskIds`, `corridor` | Copied from the taxonomy |
| `isoTier`, `cycleDays` | Review cadence |
| `brief` | `summary`, `keyFacts[{fact, asOf}]`, `commonQuestions`, `pitfalls`, `corridorNotes`, `whatChangesOften`, `whatChangedSinceLast` |
| `sources[{title, url}]` | Verified sources only |
| `researchedAt`, `nextResearchAt`, `researchVersion`, `model` | Dating and version |
| `lastAttemptAt`, `lastError` | Last run, and why it failed |

Every refresh archives the prior brief to `knowledgeVersions` (reason `research_refresh`), so the audit trail and the BigQuery / GCS mirrors cover research too. Wording differs run to run, so each refresh is a new version; `whatChangedSinceLast` says what actually moved.

## Guardrails

- **Evidence required.** No search result means no brief (`no_search_grounding`); an unparseable answer keeps the old brief (`unusable_model_answer`).
- **No invented sources.** A URL the model lists is kept only if search returned that domain; search results are added as sources too.
- **No guessed numbers.** The prompt allows a fee, threshold or deadline only if a source found in that run states it, with an `asOf` date; otherwise "unconfirmed, check the source".
- **No advice.** Briefs describe rules and who to ask. British English, no personal data.

## Knowledge library (the other resources)

**Admin → Knowledge library** lists every official source in `ragCorpus` with its ISO tier, last verified date and next review date, most overdue first. The daily `watchCorpus` job re-verifies them and now also renews `nextReviewDate` on each check (before this it kept its seed value, so every source looked overdue). Tier 1 changes still wait in **Knowledge reviews**.

## Keeping the topic list in sync

`functions/lib/data/chatTopics.json` mirrors `kChatTopicTaxonomy`; `test/chat_topic_taxonomy_test.dart` fails if they drift. After editing the Dart taxonomy, regenerate JSON with:

```bash
dart run tool/export_chat_topics.dart
```

Housing ownership: `#lease-review` → Stage 3 `s3-housing-lease` (never Stage 4 Move-in day pack). `#housing-scam` includes both `s3-scam-housing` and `s4-scam-housing-job`.

## Operating it

- Deploy: `firebase deploy --only functions:refreshTopicResearchDue,functions:refreshTopicResearch,firestore:rules`.
- Cost: up to 8 grounded Gemini calls a day; Tier 1 topics (31) add roughly 31 calls a week once the first pass is done.
- Needs the Functions service account to call Vertex (already true for `ragChat`).

## Follow-ups

- Staff "reviewed" sign-off per brief before any of it may ground member chat.
- Research the Journey tasks and `verifiedRules` the same way.
- Alert staff when `whatChangedSinceLast` reports a material change on a Tier 1 topic.
