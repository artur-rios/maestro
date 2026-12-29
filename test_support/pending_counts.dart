/// What is wrong with the counts pinned for one file on a guard's pending
/// list, one line for each pattern; empty when [found] is what is [expected].
///
/// A guard lets the file at [path] keep what it breaks today until [task]
/// clears it, and no more: [found] says how many times each pattern of the
/// guard matches now, [expected] how many times the list says, a pattern left
/// out being none. A count that went up is a new break. One that went down
/// must be lowered in the list, so that the list only ever shrinks and a
/// break cannot come back unseen.
List<String> pendingCountProblems({
  required String path,
  required int task,
  required Map<String, int> expected,
  required Map<String, int> found,
}) => [
  for (final what in {...expected.keys, ...found.keys})
    if ((expected[what] ?? 0, found[what] ?? 0) case (final before, final now)
        when before != now)
      if (now > before)
        '$path (Task $task): $what, expected $before, found $now: a listed '
            'file may not break the rule more than it did; take the new one '
            'out'
      else if (now > 0)
        '$path (Task $task): $what, expected $before, found $now: lower the '
            'number to $now in the pending list'
      else
        '$path (Task $task): $what, expected $before, found 0: take this '
            'pattern off the pending list, and the file with its last one',
];
