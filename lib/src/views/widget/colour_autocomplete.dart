// lib/src/widgets/colour_autocomplete.dart
//
// Wraps a colour text field: as the user types (or when the field gets the
// focus) the shop's colour list drops down, one tap fills it in. A colour
// that is not in the list can still be typed; it is added to the list when
// the product / stock receipt is saved.

import 'package:flutter/material.dart';

import 'package:posora/src/services/colour_code_service.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class ColourAutocomplete extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;

  /// Builds the actual TextField. It MUST use [controller] and [focusNode].
  /// [pickHighlighted] picks the highlighted colour of the open list (does
  /// nothing when the list is closed) — call it when Enter is pressed.
  final Widget Function(BuildContext context, VoidCallback pickHighlighted)
      fieldBuilder;

  /// Called after a colour is picked from the list (the text is already set).
  final ValueChanged<String>? onPicked;

  const ColourAutocomplete({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.fieldBuilder,
    this.onPicked,
  });

  /// True while the drop-down list would be showing for [text].
  static bool hasOptions(String text) => _options(text).isNotEmpty;

  static List<ColourEntry> _options(String text) {
    final list = ColourCodeService.instance.suggest(text);
    // exact match already typed → nothing more to suggest
    if (list.length == 1 && ColourCodeService.norm(text) == list.first.key) {
      return const <ColourEntry>[];
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return RawAutocomplete<ColourEntry>(
      textEditingController: controller,
      focusNode: focusNode,
      displayStringForOption: (e) => e.name,
      optionsBuilder: (v) => _options(v.text),
      onSelected: (e) => onPicked?.call(e.name),
      fieldViewBuilder: (ctx, c, f, onSubmit) => fieldBuilder(ctx, onSubmit),
      optionsViewBuilder: (ctx, onSelected, options) {
        final list = options.toList();
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 6,
            color: C.card,
            borderRadius: BorderRadius.circular(10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260, maxWidth: 240),
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 4),
                shrinkWrap: true,
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final e = list[i];
                  final hl = AutocompleteHighlightedOption.of(ctx) == i;
                  return InkWell(
                    onTap: () => onSelected(e),
                    child: Container(
                      color: hl ? AppColors.primary.withOpacity(0.12) : null,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      child: Row(children: [
                        Expanded(
                            child: Text(e.name,
                                style: TextStyle(
                                    color: C.text,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600))),
                        Text(e.code,
                            style: TextStyle(
                                color: C.textMuted,
                                fontSize: 11,
                                fontFamily: 'monospace')),
                      ]),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
