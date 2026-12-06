# Community chat — `@` mentions and `#` topics

**Product:** gudgide Community
**Status:** Adopted (suggestion-only; no tag index yet)
**Parents:** [chat-macro-phases.md](./chat-macro-phases.md) · [journey-curriculum.md](./journey-curriculum.md) · [keyword-analytics.md](./keyword-analytics.md)

## Behaviour

| Symbol | Meaning | Source of suggestions |
| --- | --- | --- |
| `@` | Reply to or search a member; `@gudgide` (also `@ai`, `@guide`) asks the AI guide | Guide first, then members who posted in the room (`memberHandles`) |
| `#` | Topic label | `rankedTopicTags(stage, corridor:)` in `lib/features/chat/chat_topic_taxonomy.dart` |

- `#` is **suggestion only**: nothing parses, stores or indexes it yet. The server still finds topics from message text (keyword analytics).
- Symbols only count at the start of a word, so `a@b.com` never opens suggestions and the contact-exfil check (`\w+@\w+\.\w+`) is unaffected. Tags are lowercase and hyphenated, with no spaces, dots or `@`.
- Rooms are Community Lounge plus the three Journey macro-phase rooms per corridor, not Visas/Housing topic rooms. Stages: launchpad 1–3, arrival 4–5, wealth 6–7.

## Taxonomy

`kChatTopicTaxonomy` rows carry: keyword-analytics bucket, tag, stage numbers (1–7), mapped catalogue task ids, and an optional corridor.

- Ranking: topics for the member's current stage first, then every other topic for their corridor, so typing still finds `#visa` in stage 4.
- Corridor filter: Nigeria-only topics (`#nin-passport`, `#certificates`, `#biometrics`) are hidden for UK-corridor members.
- Task ids are checked against `JourneyCatalog` in `test/chat_topic_taxonomy_test.dart`, so a renamed task fails the build instead of silently orphaning a topic.
- Functions research reads `functions/lib/data/chatTopics.json` — regenerate with `dart run tool/export_chat_topics.dart` after taxonomy edits (same test catches drift).
- Housing jobs: `#lease-review` is Stage 3 written-terms only; Stage 4 `s4-housing` is Move-in day pack (inventory / meters / contacts), not lease review.
- Keyword-analytics buckets with no tag by design: spam and PII are moderation signals, not topics a member would tag.

Buckets covered: Immigration & Legal, Housing & Accommodation, Banking & Finance, Employment & Career, Healthcare & Wellbeing, Family & Education, Service requests, Lifecycle transitions, Fraud / Scams & Safety, Journey phases.

## Decision: no PostgreSQL / Supabase layer

A proposed design added Postgres (Supabase) tables, materialized views, Drift offline storage and Redis for topic and tag data. **Not adopted.**

| Reason | Detail |
| --- | --- |
| Stack | Firebase (Firestore, Functions, Hosting) is the active stack; a second database is not an approved change. |
| Size | The taxonomy is a few dozen static rows. A compiled Dart constant needs no query, sync or cache. |
| Offline | Firestore already caches offline; Drift would duplicate it. |
| Analytics | Trending topics and heatmaps already come from keyword-analytics clusters in Firestore. |

The useful ideas are kept in Firestore terms:

- stage- and corridor-aware suggestions (this taxonomy),
- a topic-to-task mapping that can later drive deep links,
- a single static source of truth with tests.

### Revisit when

Real tag usage needs cross-room search or counts that Firestore queries cannot serve cheaply. Then add a `topics` field on messages and a server-side index in Functions first, and decide on a new store only with measured need.

## Research under each topic

The AI researches each topic and renews it on a review date; staff read the briefs in Admin: [topic-research.md](./topic-research.md).

## Mentions → inbox

Choosing `@Name` still inserts a handle into the composer text. On send, the client resolves handles to `authorId`s from posters already visible in the room and stamps `mentions: [uid, …]` (max 5; skips self and `@gudgide` / `@ai` / `@guide`). Cloud Function `onChatMentionCreated` writes a `chat_mention` inbox row per uid so the recipient gets the gold strip + OS banner (same bridge as `chat_reply`). Handles that never posted in the room cannot be resolved yet.

## Follow-ups

- Persist chosen `#tags` on `rooms/{roomId}/messages` (field `topics`) once analytics wants them.
- Deep link a topic chip to its mapped Journey task.
- Tier 1 topics (visa, tax, benefits) need staff review of the linked task copy.
- Resolve mentions for members who have not posted in the room yet (publicProfiles / directory) beyond staff Member Private AI (which already seeds the owner via `PublicProfileService`).
