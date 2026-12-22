import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showcaseview/showcaseview.dart';

import '../visit_form_page.dart';
import '../widgets/visit_guide.dart';

class VisitGuideManager {
  final BuildContext context;
  final ScrollController _scroll;
  final VoidCallback _onVisitSaved;
  final guide = VisitGuide();
  bool _guidingList = false;
  bool _guidingForm = false;
  bool _disposed = false;
  late final ShowcaseView _showcase;
  static const _onboardingKey = 'visit_onboarding_complete';
  bool get _mounted => !_disposed && context.mounted;

  VisitGuideManager(this.context, this._scroll, this._onVisitSaved) {
    _showcase = ShowcaseView.register(
      semanticEnable: true,
      disableMovingAnimation: true,
      disableScaleAnimation: true,
      enableAutoScroll: true,
      globalTooltipActionConfig: const TooltipActionConfig(
        position: TooltipActionPosition.inside,
        actionGap: 8,
      ),
      globalTooltipActions: const [
        TooltipActionButton(
          type: TooltipDefaultActionType.skip,
          name: 'Skip',
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          backgroundColor: Color(0xFF146B5C),
          textStyle: TextStyle(color: Colors.white),
        ),
        TooltipActionButton(
          type: TooltipDefaultActionType.next,
          name: 'Next',
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          backgroundColor: Color(0xFF146B5C),
          textStyle: TextStyle(color: Colors.white),
        ),
      ],
      onFinish: _guideFinished,
      onDismiss: (_) => _completeOnboarding(),
    );
    _startOnboarding();
  }

  Future<void> _startOnboarding() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final completed = preferences.getBool(_onboardingKey) ?? false;
      if (!completed && _mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_mounted && MediaQuery.viewInsetsOf(context).bottom == 0) {
            startGuide();
          }
        });
        WidgetsBinding.instance.scheduleFrame();
      }
    } catch (_) {
      // The visit screen remains usable if preferences are unavailable.
    }
  }

  void startGuide() {
    if (!_mounted || _showcase.isShowcaseRunning || _guidingForm) return;
    _guidingList = true;
    _guidingForm = false;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_mounted && _guidingList) _showcase.startShowCase(guide.listSteps);
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void _guideFinished() {
    if (_guidingList) {
      _guidingList = false;
      _guidingForm = true;
      unawaited(_openGuidedForm());
    } else {
      _completeOnboarding();
    }
  }

  Future<void> _openGuidedForm() async {
    if (!_mounted) return;
    final route = MaterialPageRoute<bool>(
      builder: (_) => VisitFormPage(guide: guide),
    );
    final result = Navigator.push(context, route);
    void onAnimation(AnimationStatus status) {
      if (status == AnimationStatus.completed) {
        route.animation?.removeStatusListener(onAnimation);
        if (_mounted && route.isCurrent && _guidingForm) {
          _showcase.startShowCase(guide.formSteps);
        }
      }
    }

    route.animation?.addStatusListener(onAnimation);
    final saved = await result;
    route.animation?.removeStatusListener(onAnimation);
    if (_mounted && _guidingForm) {
      if (_showcase.isShowcaseRunning) {
        _showcase.dismiss();
      } else {
        _completeOnboarding();
      }
    }
    if (saved == true && _mounted) _onVisitSaved();
  }

  void _completeOnboarding() {
    _guidingList = false;
    _guidingForm = false;
    unawaited(_saveOnboarding());
  }

  Future<void> _saveOnboarding() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(_onboardingKey, true);
    } catch (_) {
      // A failed preference write only causes the guide to appear again.
    }
  }

  void dispose() {
    _disposed = true;
    _showcase.unregister();
  }
}
