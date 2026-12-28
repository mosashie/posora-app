// lib/src/widgets/touch_keyboard.dart
//
// On-screen keyboard for Touch mode (Settings → POS Settings → Touch mode).
//
// It sits at the bottom of the POS and appears only when
//   • Touch mode is ON, and
//   • a text box has the cursor.
// Number boxes (price, cash, quantity ...) get a big number pad, every other
// box gets a letter keyboard. The keys never take focus away from the text
// box, they type into it. With Touch mode OFF nothing here is ever shown.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:posora/src/services/touch_mode_service.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class TouchKeyboardBar extends StatefulWidget {
  const TouchKeyboardBar({super.key});
  @override
  State<TouchKeyboardBar> createState() => _TouchKeyboardBarState();
}

class _TouchKeyboardBarState extends State<TouchKeyboardBar> {
  EditableTextState? _field;
  bool _shift = false;
  bool _hidden = false; // the user pressed "hide" for this box

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocus);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocus);
    super.dispose();
  }

  EditableTextState? _currentField() {
    final ctx = FocusManager.instance.primaryFocus?.context;
    if (ctx == null) return null;
    return ctx.findAncestorStateOfType<EditableTextState>();
  }

  void _onFocus() {
    final f = _currentField();
    if (!mounted) return;
    if (!identical(f, _field)) {
      setState(() {
        _field = f;
        _hidden = false;
      });
    }
  }

  bool get _numeric {
    final f = _field;
    if (f == null) return false;
    return f.widget.keyboardType.index == TextInputType.number.index;
  }

  void _insert(String t) {
    final st = _field;
    if (st == null) return;
    final v = st.textEditingValue;
    final sel = v.selection;
    final start = sel.isValid ? sel.start : v.text.length;
    final end = sel.isValid ? sel.end : start;
    var text = t;
    if (_shift && !_numeric) {
      text = t.toUpperCase();
      setState(() => _shift = false);
    }
    final nt = v.text.replaceRange(start, end, text);
    st.userUpdateTextEditingValue(
        TextEditingValue(
            text: nt,
            selection: TextSelection.collapsed(offset: start + text.length)),
        SelectionChangedCause.keyboard);
  }

  void _backspace() {
    final st = _field;
    if (st == null) return;
    final v = st.textEditingValue;
    final sel = v.selection;
    if (!sel.isValid) return;
    String nt;
    int at;
    if (!sel.isCollapsed) {
      nt = v.text.replaceRange(sel.start, sel.end, '');
      at = sel.start;
    } else if (sel.start > 0) {
      nt = v.text.replaceRange(sel.start - 1, sel.start, '');
      at = sel.start - 1;
    } else {
      return;
    }
    st.userUpdateTextEditingValue(
        TextEditingValue(text: nt, selection: TextSelection.collapsed(offset: at)),
        SelectionChangedCause.keyboard);
  }

  void _enter() {
    _field?.performAction(TextInputAction.done);
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final on = TouchModeService.instance.enabled.value;
      if (!on || _field == null || _hidden || !_field!.mounted) {
        return const SizedBox.shrink();
      }
      return TextFieldTapRegion(
        // taps on the keys count as "inside the text box": it keeps focus
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          decoration: BoxDecoration(
            color: C.sidebar,
            border: Border(top: BorderSide(color: C.cardBorder)),
          ),
          child: _numeric ? _numberPad() : _letters(),
        ),
      );
    });
  }

  // ── keys ───────────────────────────────────────────────────────────────

  Widget _key(String label,
      {VoidCallback? onTap,
      double flex = 1,
      Color? bg,
      Color? fg,
      IconData? icon,
      double height = 46}) {
    return Expanded(
      flex: (flex * 10).round(),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap ?? () => _insert(label),
          child: Container(
            height: height,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg ?? C.card,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: C.cardBorder),
            ),
            child: icon != null
                ? Icon(icon, color: fg ?? C.text, size: 20)
                : Text(label,
                    style: TextStyle(
                        color: fg ?? C.text,
                        fontSize: 18,
                        fontWeight: FontWeight.w700)),
          ),
        ),
      ),
    );
  }

  Widget _row(List<Widget> keys) => Row(children: keys);

  Widget _numberPad() {
    Widget k(String d) => _key(d, height: 54);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _row([k('1'), k('2'), k('3')]),
          _row([k('4'), k('5'), k('6')]),
          _row([k('7'), k('8'), k('9')]),
          _row([
            _key('.', height: 54),
            k('0'),
            _key('', icon: Icons.backspace_outlined, onTap: _backspace,
                fg: AppColors.red, height: 54),
          ]),
          _row([
            _key('Hide',
                onTap: () => setState(() => _hidden = true),
                flex: 1,
                height: 50),
            _key('Enter',
                onTap: _enter,
                flex: 2,
                bg: AppColors.green,
                fg: Colors.white,
                height: 50),
          ]),
        ]),
      ),
    );
  }

  Widget _letters() {
    const r1 = '1234567890';
    const r2 = 'qwertyuiop';
    const r3 = 'asdfghjkl';
    const r4 = 'zxcvbnm';
    String c(String ch) => _shift ? ch.toUpperCase() : ch;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      _row([for (final ch in r1.split('')) _key(ch)]),
      _row([for (final ch in r2.split('')) _key(c(ch), onTap: () => _insert(ch))]),
      _row([
        for (final ch in r3.split('')) _key(c(ch), onTap: () => _insert(ch)),
      ]),
      _row([
        _key('', icon: Icons.arrow_upward_rounded,
            onTap: () => setState(() => _shift = !_shift),
            flex: 1.5,
            bg: _shift ? AppColors.primary : null,
            fg: _shift ? Colors.white : null),
        for (final ch in r4.split('')) _key(c(ch), onTap: () => _insert(ch)),
        _key('', icon: Icons.backspace_outlined, onTap: _backspace,
            flex: 1.5, fg: AppColors.red),
      ]),
      _row([
        _key('Hide', onTap: () => setState(() => _hidden = true), flex: 1.5),
        _key('-'),
        _key('Space', onTap: () => _insert(' '), flex: 5),
        _key('.'),
        _key('Enter',
            onTap: _enter, flex: 2, bg: AppColors.green, fg: Colors.white),
      ]),
    ]);
  }
}
