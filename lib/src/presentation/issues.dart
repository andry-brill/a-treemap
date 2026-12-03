import 'package:flutter/widgets.dart';

import '../model.dart';

/// Builds viewport content for a nonempty immutable list of presentation issues.
typedef TreemapIssueBuilder<K> = Widget Function(
  BuildContext context,
  List<TreemapValidationIssue<K>> issues,
);

Widget defaultNonSevereIssueBuilder<K>(
  BuildContext context,
  List<TreemapValidationIssue<K>> issues,
) => Text(
  issues.map((issue) => issue.code.name).toSet().join(', '),
  softWrap: true,
  textAlign: TextAlign.center,
  style: const TextStyle(decoration: TextDecoration.none),
);

Widget defaultSevereIssueBuilder<K>(
  BuildContext context,
  List<TreemapValidationIssue<K>> issues,
) => Text(
  'Issue with data: ${issues.map((issue) => issue.code.name).toSet().join(', ')}',
  softWrap: true,
  style: const TextStyle(decoration: TextDecoration.none),
);
