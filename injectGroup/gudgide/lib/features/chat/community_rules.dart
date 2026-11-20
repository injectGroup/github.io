import 'package:gudgide/services/community_chat_service.dart';

/// Ids of the pinned intro messages; never stored in Firestore.
const kCommunityWelcomeMessageId = 'community-welcome';
const kCommunityRulesMessageId = 'community-rules';

/// First intro line of every room (AI voice, first person).
///
/// Why: the welcome is its own message so it shows first and the rules follow,
/// instead of one long bubble that opens with a rules heading.
const kCommunityWelcomeText = '''
Welcome to the community. I am gudgide, your guide here.

This chat is for talking about your stage of the Journey with your community. Ask a question, or tag me with @gudgide and I will answer. Please read the community rules below before you post.
''';

/// Rules the guide posts right after the welcome.
///
/// Why: this replaced a one-line tip under the header so the chat keeps its
/// height. Members who need the rules scroll to the top of the room.
const kCommunityRulesText = '''
## Community rules

**Stay on your stage**
1. Ask questions about the Journey stage selected in the dropdown at the top. If you ask about a different stage, I will correct you or suggest you change the stage in the dropdown.
2. This chat is for discussing your stage with your community: share your experience and learn from each other.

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

/// Synthetic AI messages shown first in every room: welcome, then rules.
List<RoomMessage> communityIntroMessages() => [
  _introMessage(kCommunityWelcomeMessageId, kCommunityWelcomeText),
  _introMessage(kCommunityRulesMessageId, kCommunityRulesText),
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
