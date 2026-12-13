import 'dart:async';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import 'question_html_doc.dart';

class QuestionHtmlView extends StatefulWidget {
  const QuestionHtmlView({
    super.key,
    required this.htmlContent,
    this.minHeight = 40,
  });

  final String htmlContent;
  final double minHeight;

  @override
  State<QuestionHtmlView> createState() => _QuestionHtmlViewState();
}

class _QuestionHtmlViewState extends State<QuestionHtmlView> {
  static int _counter = 0;
  late String _viewType;
  late double _contentHeight;
  bool _ready = false;
  StreamSubscription<web.MessageEvent>? _msgSub;
  web.HTMLIFrameElement? _iframe;

  @override
  void initState() {
    super.initState();
    _contentHeight = widget.minHeight;
    _registerView();
    _msgSub = web.window.onMessage.listen((web.MessageEvent event) {
      final raw = event.data?.dartify();
      if (raw is Map &&
          raw['type'] == 'delta_html_height' &&
          raw['id'] == _viewType) {
        final hVal = raw['height'];
        final h = hVal is num ? hVal.toDouble() : double.tryParse('$hVal');
        if (h != null && h > 10 && mounted) {
          final target = (h + 8).clamp(widget.minHeight, 2400.0);
          if (!_ready || (_contentHeight - target).abs() > 1) {
            setState(() {
              _contentHeight = target;
              _ready = true;
            });
          }
        }
      }
    });
  }

  void _registerView() {
    _counter++;
    _viewType = 'delta-q-html-$_counter';
    final doc = buildQuestionHtmlDocument(
      widget.htmlContent,
      messageChannelId: _viewType,
    );
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) {
      final iframe = web.HTMLIFrameElement()
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.backgroundColor = 'transparent'
        ..style.overflow = 'hidden'
        ..style.pointerEvents = 'none'
        ..srcdoc = doc.toJS;
      _iframe = iframe;
      return iframe;
    });
  }

  @override
  void didUpdateWidget(covariant QuestionHtmlView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.htmlContent != widget.htmlContent) {
      setState(() => _ready = false);
      final doc = buildQuestionHtmlDocument(
        widget.htmlContent,
        messageChannelId: _viewType,
      );
      _iframe?.srcdoc = doc.toJS;
    }
  }

  @override
  void dispose() {
    _msgSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      height: _contentHeight,
      width: double.infinity,
      child: AnimatedOpacity(
        opacity: _ready ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        child: HtmlElementView(viewType: _viewType),
      ),
    );
  }
}
