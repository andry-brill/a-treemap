import 'package:any_treemap/any_treemap.dart';

const layoutStrategies = <TreemapLayoutStrategy<String>>[
  TreemapLayoutStrategy.squarified(),
  TreemapLayoutStrategy.resquarified(),
  TreemapLayoutStrategy.slice(),
  TreemapLayoutStrategy.dice(),
  TreemapLayoutStrategy.alternatingSliceDice(),
  TreemapLayoutStrategy.strip(),
  TreemapLayoutStrategy.binaryByWeight(),
  TreemapLayoutStrategy.binaryByCount(),
];
const layoutStrategyNames = [
  'squarified',
  'resquarified',
  'slice',
  'dice',
  'alternatingSliceDice',
  'strip',
  'binaryByWeight',
  'binaryByCount',
];
TreemapLayoutStrategy<String> withLayoutAxis(
  TreemapLayoutStrategy<String> strategy,
  TreemapAxis axis,
) {
  if (strategy == const TreemapLayoutStrategy<String>.alternatingSliceDice()) {
    return TreemapLayoutStrategy.alternatingSliceDice(oddDepthAxis: axis);
  }
  if (strategy == const TreemapLayoutStrategy<String>.strip()) {
    return TreemapLayoutStrategy.strip(flowAxis: axis);
  }
  if (strategy == const TreemapLayoutStrategy<String>.binaryByWeight()) {
    return TreemapLayoutStrategy.binaryByWeight(squareSplitAxis: axis);
  }
  if (strategy == const TreemapLayoutStrategy<String>.binaryByCount()) {
    return TreemapLayoutStrategy.binaryByCount(squareSplitAxis: axis);
  }
  return strategy;
}
