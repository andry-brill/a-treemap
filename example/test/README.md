# Coverage after the example rewrite

The old catalog, property schema, editors and preset/full-schema URL contract
were removed. Tests asserting those UI contracts or preset counts were retired.
No old catalog code is retained as test infrastructure.

| Retired catalog coverage | Retained or replacement coverage |
| --- | --- |
| Config/presets, property/padding editors, location/history | `settings_test.dart`, `showcase_test.dart`: typed defaults, ranges, compact URLs, retirement, history, reset/shared state |
| Every-preset smoke runs, data states/recovery | Every demo × data check in `showcase_test.dart`; root `data_issues_test.dart` retains lifecycle/builders/issue contracts |
| Screenshot/palette/custom-builder goldens | `showcase_golden_test.dart`: real-font product compositions; root `golden_test.dart` retains library visuals |
| Native/custom recipe buttons, legends and tooltips | `presentation_recipes_test.dart` retains keyboard, semantics, theme, RTL, scaling and recipe goldens; new Sales integration tests cover live wiring |
| Aggregation/hidden items | Storage integration; root `node_strategy_test.dart`, `minimum_aggregation_test.dart`, `hidden_items_test.dart` |
| Layout variants, custom category columns, parent headers/depth | Storage algorithm matrix; root `configurable_layout_test.dart`, `layout_strategy_regression_test.dart`, `parent_header_*_test.dart`, `visible_depth_*_test.dart` |
| Label styles/spacing, centered text/widgets, placement and appearance | Root `label_style_test.dart`, `title_value_spacing_test.dart`, `centered_*_test.dart`, `label_placement_test.dart`, `tile_appearance_sharing_test.dart` |
| Promotion and single presentation flow | Root `single_child_promotion_test.dart`, `single_flow_test.dart`, `presentation_state_test.dart` |
| Automatic colors, legends, scale variants | Sales integration; root `automatic_color_*_test.dart`, `color_scale_test.dart`, `overlays_test.dart` |
| Sizing/grid/standalone views | Storage integration; root `sizing_test.dart`, `surrounding_grid_test.dart`, `hidden_items_test.dart` |
| Isolates and low-level integrations | Root `layout_engine_test.dart`, `api_extension_test.dart`, `design_independence_test.dart` |

Package tests and the 512-fixture geometry baseline are unchanged by this
example rewrite. Demo tests verify application wiring instead of duplicating
every lower-level assertion.
