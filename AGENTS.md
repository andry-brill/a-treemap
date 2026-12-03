# Contributor notes

## Example coverage

Keep the four runnable demos and the compact feature tree in `example/README.md`
aligned with the public API.

- Keep four top-level demos: Spending, Sales, Storage, and Screenshot. Use realistic,
  deterministic data for the three domain demos; preserve the original blue/pink
  visual fixture in Screenshot. Keep stable keys and focused controls.
- Cover new features through a relevant demo control, shared check, or reference
  entry linked to its API and a focused test. Do not add a preset for every
  property or retain a hidden legacy catalog.
- Keep appearance defaults/current values shared. Apply data and environment
  checks to each demo instead of creating more datasets.
- Group related features in the README tree. Clearly mark reference-only features;
  a live demo is not required for every public API variant.
- Preserve coverage for data/errors, layout and node strategies, colors/legends,
  visual layers, interaction/navigation, surroundings, keyboard, RTL, text,
  theme, locale, reduced motion and isolates. Prefer package tests for library
  contracts and example tests for actual demo behavior.
- Use the bundled app font for new screenshot goldens, inspect generated images,
  and synchronize the README screenshot with default Spending.

Before completing an example or public-API change, run `flutter analyze` and
`flutter test` from both the root and `example`. Run `flutter build web` from
`example` when the example UI changed.
