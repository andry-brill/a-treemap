import 'package:any_treemap/any_treemap.dart';
import 'package:flutter/painting.dart';

import 'settings.dart';

const categoryColors = [
  Color(0xFF355CDE),
  Color(0xFF159A8C),
  Color(0xFF8257C9),
  Color(0xFFD98331),
  Color(0xFF4D83C4),
  Color(0xFFB75B85),
  Color(0xFF477C79),
  Color(0xFF8C73B8),
  Color(0xFFC37859),
  Color(0xFF6E8A48),
  Color(0xFF6374A7),
  Color(0xFFA76D8F),
];

/// Deterministic demo datasets. Keys survive period changes.
TreemapNode<String> demoSource(Demo demo, {int period = 0}) => switch (demo) {
  Demo.spending => spendingSource(),
  Demo.sales => salesSource(period),
  Demo.storage => storageSource(),
  Demo.screenshot => screenshotSource(),
};

const screenshotColors = [Color(0xFF2962FF), Color(0xFFE6008D)];

/// The original blue/pink opacity fixture, with real ancestors for breadcrumbs.
TreemapNode<String> screenshotSource() => TreemapNode(
  key: 'screenshot-root',
  label: 'Level 1',
  children: [
    TreemapNode(
      key: 'screenshot-level-2',
      label: 'Level 2',
      color: const Color(0x00000000),
      children: [
        for (final (group, name) in ['Blue', 'Pink'].indexed)
          TreemapNode(
            key: 'screenshot-${name.toLowerCase()}',
            label: name,
            color: const Color(0x00000000),
            children: [
              for (var i = 0; i < 16; i++)
                TreemapNode(
                  key: 'screenshot-${name.toLowerCase()}-item-$i',
                  label: '$name ${i + 1}',
                  weight: i < 8
                      ? [28.0, 24.0, 20.0, 18.0, 16.0, 14.0, 12.0, 10.0][i]
                      : .9,
                  color: screenshotColors[group].withValues(
                    alpha: 1 - (i % 8) * .8 / 7,
                  ),
                ),
            ],
          ),
      ],
    ),
  ],
);

TreemapNode<String> spendingSource() {
  const groups = [
    ('home', 'Home', ['housing', 'utilities', 'insurance']),
    ('food', 'Food', ['groceries', 'restaurants']),
    ('everyday', 'Everyday', ['transport', 'healthcare', 'shopping']),
    (
      'lifestyle',
      'Lifestyle',
      ['subscriptions', 'leisure', 'education', 'gifts'],
    ),
  ];
  const categories = [
    ('Housing', [('Rent', 1700), ('Maintenance', 100)]),
    ('Groceries', [('Supermarket', 520), ('Fresh produce', 160)]),
    ('Transport', [('Public transit', 180), ('Fuel', 140)]),
    ('Restaurants', [('Dining out', 180), ('Coffee', 60)]),
    ('Utilities', [('Electricity', 110), ('Internet', 70)]),
    ('Subscriptions', [('Software', 75), ('Streaming', 45)]),
    ('Insurance', [('Home cover', 55), ('Travel cover', 40)]),
    ('Healthcare', [('Pharmacy', 35), ('Appointments', 50)]),
    ('Shopping', [('Clothing', 100), ('Household items', 60)]),
    ('Leisure', [('Fitness', 80), ('Events', 60)]),
    ('Education', [('Courses', 60), ('Books', 30)]),
    ('Gifts', [('Birthdays', 80), ('Donations', 30)]),
  ];
  final nodes = <String, TreemapNode<String>>{
    for (final (i, (name, expenses)) in categories.indexed)
      name.toLowerCase(): TreemapNode(
        key: name.toLowerCase(),
        label: name,
        color: categoryColors[i],
        children: [
          for (final (j, (label, amount)) in expenses.indexed)
            TreemapNode(
              key: '${name.toLowerCase()}-$j',
              label: label,
              weight: amount.toDouble(),
              color: Color.lerp(
                categoryColors[i],
                const Color(0xFFFFFFFF),
                j * .2,
              ),
            ),
        ],
      ),
  };
  return TreemapNode(
    key: 'spending',
    label: 'All spending',
    children: [
      for (final (i, (key, label, members)) in groups.indexed)
        TreemapNode(
          key: 'spending-$key',
          label: label,
          color: categoryColors[i],
          children: [for (final key in members) nodes[key]!],
        ),
    ],
  );
}

TreemapNode<String> salesSource(int period) {
  const regions = ['North America', 'Europe', 'Asia Pacific', 'Latin America'];
  const products = [
    'Workspace',
    'Analytics',
    'Automation',
    'Security',
    'Support',
    'Training',
  ];
  const revenue = [420000, 295000, 190000, 142000, 85000, 38000];
  const growth = [18.0, 8.0, -14.0, 24.0, -6.0, 3.0];
  return TreemapNode(
    key: 'sales',
    label: 'All regions',
    children: [
      for (final (r, region) in regions.indexed)
        TreemapNode(
          key: 'region-$r',
          label: region,
          color: growth[(r + period) % growth.length],
          children: [
            for (final (p, product) in products.indexed)
              TreemapNode(
                key: 'region-$r-product-$p',
                label: product,
                weight:
                    revenue[p] *
                    (1 - r * .16) *
                    (period == 0
                        ? 1
                        : 1 + growth[(p + r) % growth.length] / 100),
                color: growth[(p + r + period) % growth.length],
              ),
          ],
        ),
    ],
  );
}

TreemapNode<String> storageSource() {
  const folders = [
    'Projects',
    'Video',
    'Photos',
    'Documents',
    'Design',
    'Archives',
  ];
  const stems = ['Release', 'Interview', 'Summer', 'Report', 'Brand', 'Backup'];
  const extensions = ['zip', 'mov', 'raw', 'pdf', 'fig', 'tar'];
  return TreemapNode(
    key: 'storage',
    label: 'Team drive',
    children: [
      for (final (f, folder) in folders.indexed)
        TreemapNode(
          key: 'folder-$f',
          label: folder,
          color: categoryColors[f],
          children: [
            for (var i = 0; i < 20; i++)
              TreemapNode(
                key: 'file-$f-$i',
                label: '${stems[f]} ${i + 1}.${extensions[f]}',
                // Three large files per folder and a genuinely tiny long tail.
                weight: i < 3
                    ? (3 - i) * (6 - f) * 120000000.0
                    : (20 - i) * (6 - f) * 1200.0,
                color: categoryColors[f],
              ),
          ],
        ),
    ],
  );
}

/// Checks transform a copy, then pass it through the real normalizer.
TreemapNode<String> applyDataCheck(TreemapNode<String> root, DataCheck check) {
  if (check == DataCheck.normal) return root;
  if (check == DataCheck.empty) {
    return TreemapNode(key: root.key, label: root.label);
  }
  var leaf = 0;
  TreemapNode<String> copy(TreemapNode<String> node) {
    final index = node.isLeaf ? leaf++ : -1;
    return TreemapNode(
      key: check == DataCheck.multipleIssues && index == 0
          ? ''
          : check == DataCheck.multipleIssues && (index == 1 || index == 2)
          ? 'duplicate'
          : node.key,
      label: node.label,
      color: node.color,
      data: node.data,
      weight: check == DataCheck.allZero
          ? 0
          : (check == DataCheck.invalid && index == 0) ||
                (check == DataCheck.multipleIssues && index >= 0 && index < 3)
          ? -1
          : node.weight,
      children: node.children.map(copy),
    );
  }

  return copy(root);
}

String money(double amount) {
  final digits = amount.round().toString();
  return '\$${digits.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')}';
}

String bytes(double value) => value >= 1e9
    ? '${(value / 1e9).toStringAsFixed(1)} GB'
    : value >= 1e6
    ? '${(value / 1e6).toStringAsFixed(1)} MB'
    : value >= 1e3
    ? '${(value / 1e3).toStringAsFixed(1)} KB'
    : '${value.round()} B';
String percent(double value) =>
    '${value > 0 ? '+' : ''}${value.toStringAsFixed(0)}%';
