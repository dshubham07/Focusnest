const funLines = [
  'Nice try! The reel can wait 😄',
  'Nesty saw that. Back to your books!',
  'Future you says thank you.',
  'One more page, then you are a legend.',
  'Your phone is testing you. You can win!',
  'Small steps still move you forward.',
  'Start where you are.',
  'Focus now, relax later.',
  'Your goals miss you.',
  'That notification can wait.',
  'You opened the wrong door!',
  'Books first, memes later.',
  'You are closer than you think.',
  'Just five more focused minutes.',
  'Hard today, easier tomorrow.',
  'Be proud of tonight’s you.',
  'Scrolling will not solve that sum.',
  'One topic at a time.',
  'You promised yourself. Keep going!',
  'Great results love quiet hours.',
  'Your brain is warming up. Stay!',
  'The bird is watching 👀',
  'Consistency beats cramming.',
  'Less tapping, more learning.',
  'You can check it after the timer.',
  'Discipline is a superpower.',
  'Every minute counts.',
  'Dream big, study small chunks.',
  'Don’t break the streak of effort.',
  'Winners come back. Welcome back!',
  'Your future desk is waiting.',
  'Read it once more. You’ve got this.',
  'Stay in the nest a little longer.',
  'Progress, not perfection.',
  'The internet will still be there.',
];

const finishNotes = [
  'You did it! Your brain just levelled up 🚀',
  'Nesty is proud of you. Stretch and drink some water.',
  'Promise kept. That is how toppers are made!',
  'Great session! Want a few more minutes?',
];
final _bag = <String>[];
String nextLine() {
  if (_bag.isEmpty) _bag.addAll([...funLines]..shuffle());
  return _bag.removeLast();
}
