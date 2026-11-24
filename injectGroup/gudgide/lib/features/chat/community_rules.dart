import 'package:gudgide/services/community_chat_service.dart';

/// Ids of the pinned intro messages; never stored in Firestore.
const kCommunityWelcomeMessageId = 'community-welcome';
const kCommunityRulesMessageId = 'community-rules';

/// Lounge welcome — open peer chat, not Journey-stage chat.
const kLoungeWelcomeText = '''
Welcome to the Community Lounge. I am gudgide, your guide here.

This room is for general chat with your corridor community — ask about anything, share experience, and learn from each other. I may post shared diaspora discussion briefs for both corridors; reply to discuss, and use Report this reply if something looks wrong. Tag me with @gudgide when you want a guide answer (that uses your AI credits). Please read the community rules below before you post.
''';

/// Journey-room welcome — stage-aligned peer + guide chat.
const kJourneyWelcomeText = '''
Welcome to the community. I am gudgide, your guide here.

This chat is for talking about your stage of the Journey with your community. Ask a question, or tag me with @gudgide and I will answer. Please read the community rules below before you post.
''';

/// Shared safety / honesty / kindness block used in both Lounge and Journey rules.
const kCommunitySharedRulesBody = '''
**Talk to people**
3. Use @ and a name to speak to a member directly, for example @gudgide to speak to me. Tap Reply on a message to answer it.
4. Use # for a topic, for example #housing, so others can find it.

**Keep yourself safe**
5. Do not share contact details or personal details: phone numbers, emails, WhatsApp or Telegram, home address, passport or ID numbers, bank details.
6. Do not take the conversation outside the community. We cannot protect you if you do.
7. Never send money or documents to someone you met here.

**Keep it honest**
8. Share your own experience, not guarantees. Member advice is not legal or immigration advice, so check the official source.
9. I review advice and correct it gently. I am an AI and can make mistakes: use Report this reply if something looks wrong.
10. No paid offers, mentorship offers or guaranteed outcomes.

**Keep it kind**
11. Be respectful. No harassment, hate, spam or scams.
12. Use Report on any member message that worries you. Repeated or serious breaches can lead to strikes and removal from the community.

I will always be here to help make sure things are done right.
''';

/// Lounge rules — general peer chat; no “stay on your stage” gate.
const kLoungeRulesText = '''
## Community rules

**Keep it open and useful**
1. This Lounge is for general community chat in your corridor. Talk about travel, settling, work, daily life, or anything that helps other members. Shared diaspora briefs from me are discussion starters for everyone — not official government notices.
2. For stage-by-stage Journey help, switch to a Journey room (Launchpad, Arrival, or Wealth) from the dropdown at the top.

$kCommunitySharedRulesBody
''';

/// Journey rules — stay on the selected stage / room.
const kJourneyRulesText = '''
## Community rules

**Stay on your stage**
1. Ask questions about the Journey stage selected in the dropdown at the top. If you ask about a different stage, I will correct you or suggest you change the stage in the dropdown.
2. This chat is for discussing your stage with your community: share your experience and learn from each other.

$kCommunitySharedRulesBody
''';

/// Back-compat alias — Journey welcome (tests / older callers).
const kCommunityWelcomeText = kJourneyWelcomeText;

/// Back-compat alias — Journey rules.
const kCommunityRulesText = kJourneyRulesText;

/// Synthetic AI messages shown first in a room: welcome, then rules.
///
/// Lounge gets general-chat copy; Journey rooms keep stage-aligned copy.
List<RoomMessage> communityIntroMessages({bool isLounge = false}) => [
      _introMessage(
        kCommunityWelcomeMessageId,
        isLounge ? kLoungeWelcomeText : kJourneyWelcomeText,
      ),
      _introMessage(
        kCommunityRulesMessageId,
        isLounge ? kLoungeRulesText : kJourneyRulesText,
      ),
    ];

RoomMessage _introMessage(String id, String text) => RoomMessage(
  id: id,
  authorId: 'gudgide_ai',
  text: text,
  createdAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
  status: 'active',
  clientId: id,
  fromAi: true,
  nametag: const AuthorNametag(
    displayName: 'gudgide AI',
    trustScore: 99,
    topBadge: 'Guide',
  ),
);
