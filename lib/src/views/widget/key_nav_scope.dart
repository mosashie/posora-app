// lib/src/widgets/key_nav_scope.dart
//
// Keyboard moving for forms made of many text boxes (Receive Stock):
//   • Up / Down    → the box above / below
//   • Left / Right → the box on the left / right, but only when the cursor is
//                    already at the start / end of the text (otherwise the
//                    cursor moves as normal)
//   • [focusNextOnce] → what Enter should call to go to the next box.
//
// Wrap the form in [KeyNavScope]. Boxes that are not text boxes (dropdowns,
// buttons) are left alone.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:posora/src/services/colour_code_service.dart';
import 'package:posora/src/views/widget/colour_autocomplete.dart';

DateTime? _lastNext;

/// Move to the next box. A second call within 250 ms is ignored: on desktop
/// one Enter can arrive twice, and moving twice skips a box.
void focusNextOnce(BuildContext context) {
  final now = DateTime.now();
  final last = _lastNext;
  if (last != null &&
      now.difference(last) < const Duration(milliseconds: 250)) {
    return;
  }
  _lastNext = now;
  FocusScope.of(context).nextFocus();
}

class KeyNavScope extends StatelessWidget {
  final Widget child;
  const KeyNavScope({super.key, required this.child});

  static KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final hw = HardwareKeyboard.instance;
    if (hw.isShiftPressed ||
        hw.isControlPressed ||
        hw.isMetaPressed ||
        hw.isAltPressed) {
      return KeyEventResult.ignored; // selecting text, shortcuts …
    }

    final key = event.logicalKey;
    TraversalDirection? dir;
    if (key == LogicalKeyboardKey.arrowUp) dir = TraversalDirection.up;
    if (key == LogicalKeyboardKey.arrowDown) dir = TraversalDirection.down;
    if (key == LogicalKeyboardKey.arrowLeft) dir = TraversalDirection.left;
    if (key == LogicalKeyboardKey.arrowRight) dir = TraversalDirection.right;
    if (dir == null) return KeyEventResult.ignored;

    final cur = FocusManager.instance.primaryFocus;
    final ctx = cur?.context;
    if (cur == null || ctx == null) return KeyEventResult.ignored;

    final state = ctx.findAncestorStateOfType<EditableTextState>();
    if (state == null) return KeyEventResult.ignored; // not a text box
    if (state.widget.maxLines != 1) return KeyEventResult.ignored; // notes

    final c = state.widget.controller;
    final sel = c.selection;
    final len = c.text.length;
    // a box entered with its text selected counts as "at the edge"
    final all = sel.isValid && sel.start == 0 && sel.end == len;

    if (dir == TraversalDirection.left &&
        !(all || (sel.isCollapsed && sel.start == 0))) {
      return KeyEventResult.ignored;
    }
    if (dir == TraversalDirection.right &&
        !(all || (sel.isCollapsed && sel.end == len))) {
      return KeyEventResult.ignored;
    }

    // an open colour list uses Up / Down itself
    if ((dir == TraversalDirection.up || dir == TraversalDirection.down) &&
        ctx.findAncestorWidgetOfExactType<RawAutocomplete<ColourEntry>>() !=
            null &&
        ColourAutocomplete.hasOptions(c.text)) {
      return KeyEventResult.ignored;
    }

    return cur.focusInDirection(dir)
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: child,
    );
  }
}

/// Draws a ring around [child] while the keyboard is on it (or inside it) and
/// lets [onKeyEvent] handle keys that reach it — used for dropdowns.
class FocusRing extends StatefulWidget {
  final Widget child;
  final KeyEventResult Function(FocusNode node, KeyEvent event)? onKeyEvent;
  const FocusRing({super.key, required this.child, this.onKeyEvent});

  @override
  State<FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<FocusRing> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (v) {
        if (mounted) setState(() => _focused = v);
      },
      onKeyEvent: widget.onKeyEvent,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: _focused ? const Color(0xFF4F7CFF) : Colors.transparent,
              width: 1.8),
        ),
        child: widget.child,
      ),
    );
  }
}
