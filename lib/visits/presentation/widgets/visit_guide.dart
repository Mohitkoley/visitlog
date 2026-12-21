import 'package:flutter/material.dart';
import 'package:showcaseview/showcaseview.dart';

class VisitGuide {
  final search = GlobalKey();
  final filters = GlobalKey();
  final retry = GlobalKey();
  final add = GlobalKey();
  final shop = GlobalKey();
  final outcome = GlobalKey();
  final note = GlobalKey();
  final save = GlobalKey();

  List<GlobalKey> get listSteps => [search, filters, retry, add];
  List<GlobalKey> get formSteps => [shop, outcome, note, save];

  Widget step(
    GlobalKey key,
    String description,
    Widget child, {
    bool above = false,
  }) => Showcase(
    key: key,
    description: description,
    tooltipPosition: above ? TooltipPosition.top : null,
    tooltipActionConfig: const TooltipActionConfig(
      position: TooltipActionPosition.inside,
      actionGap: 8,
    ),
    tooltipActions: identical(key, save)
        ? const [
            TooltipActionButton(
              type: TooltipDefaultActionType.next,
              name: 'Done',
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              backgroundColor: Color(0xFF146B5C),
              textStyle: TextStyle(color: Colors.white),
            ),
          ]
        : null,
    child: child,
  );
}
