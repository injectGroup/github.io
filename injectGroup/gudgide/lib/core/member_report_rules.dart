/// Reasons a member can give when reporting a chat message.
///
/// Rule ids match docs/design/reporting-and-risk.md and the server allow-list
/// in functions/lib/memberReports.js. R9 and R11 are staff findings, so they
/// are not offered to members.
enum MemberReportRule {
  contactOffPlatform('R1', 'Asking me to talk off gudgide'),
  scamOrPayment('R2', 'A scam or a request for upfront payment'),
  fakeDocuments('R3', 'Fake documents or selling visas'),
  spamOrPromotion('R4', 'Spam or unauthorised promotion'),
  disrespect('R5', 'Harassment or disrespect'),
  otherPeoplesDetails('R6', "Sharing someone else's personal details"),

  /// Severe: the message is hidden for everyone and the team is alerted at once.
  severeHarm(
    'R7',
    'Threats, harm to children, sexual exploitation or doxxing',
    severe: true,
  ),
  impersonation('R8', 'Pretending to be someone else'),
  unverifiedAdvice(
    'R10',
    'Personal immigration or legal advice stated as fact',
  );

  const MemberReportRule(this.ruleId, this.label, {this.severe = false});

  final String ruleId;
  final String label;
  final bool severe;
}
