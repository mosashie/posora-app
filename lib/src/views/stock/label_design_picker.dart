// lib/src/views/stock/label_design_picker.dart
//
//  • LabelDesignGrid  — the 13 designs drawn with a sample shoe, tap one to
//                       use it. Used in Settings → Barcodes & Labels. Every
//                       card draws itself, so the screen opens at once.
//  • LabelDesignInfo  — a one-line note in the print dialogs: which design
//                       is in use (it is chosen in Settings).

import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:posora/src/services/label_service.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class LabelDesignInfo extends StatelessWidget {
  final LabelDesign design;
  const LabelDesignInfo({super.key, required this.design});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: C.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: C.cardBorder),
      ),
      child: Row(children: [
        const Icon(Icons.style_rounded, size: 16, color: AppColors.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(TextSpan(children: [
            TextSpan(
                text: design.label,
                style: TextStyle(
                    color: C.text, fontSize: 13, fontWeight: FontWeight.w700)),
            TextSpan(
                text: '   —   change it in Settings → Barcodes & Labels',
                style: TextStyle(color: C.textSub, fontSize: 11.5)),
          ])),
        ),
      ]),
    );
  }
}

class LabelDesignGrid extends StatelessWidget {
  final LabelDesign selected;
  final LayoutChoice choice;
  final ValueChanged<LabelDesign> onSelect;
  const LabelDesignGrid({
    super.key,
    required this.selected,
    required this.choice,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 260,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.3,
      ),
      itemCount: LabelDesign.values.length,
      itemBuilder: (_, i) {
        final d = LabelDesign.values[i];
        return _DesignCard(
          index: i,
          design: d,
          choice: choice,
          selected: d == selected,
          onTap: () => onSelect(d),
        );
      },
    );
  }
}

class _DesignCard extends StatefulWidget {
  final int index;
  final LabelDesign design;
  final LayoutChoice choice;
  final bool selected;
  final VoidCallback onTap;
  const _DesignCard({
    required this.index,
    required this.design,
    required this.choice,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_DesignCard> createState() => _DesignCardState();
}

class _DesignCardState extends State<_DesignCard> {
  late Future<Uint8List> _png = _make();

  Future<Uint8List> _make() =>
      LabelService.instance.designPreview(widget.design, widget.choice);

  @override
  void didUpdateWidget(covariant _DesignCard old) {
    super.didUpdateWidget(old);
    final a = old.choice, b = widget.choice;
    if (a.layout != b.layout ||
        a.showPrice != b.showPrice ||
        a.showStore != b.showStore ||
        a.customWidthMm != b.customWidthMm ||
        a.customHeightMm != b.customHeightMm) {
      _png = _make();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    return GestureDetector(
      onTap: widget.onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: C.bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: sel ? AppColors.primary : C.cardBorder,
              width: sel ? 2 : 1),
        ),
        child: Column(children: [
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(6)),
              child: FutureBuilder<Uint8List>(
                future: _png,
                builder: (_, snap) {
                  final png = snap.data;
                  if (png != null && png.isNotEmpty) {
                    return Image.memory(png, fit: BoxFit.contain);
                  }
                  return Center(
                    child: snap.connectionState == ConnectionState.done
                        ? const Icon(Icons.image_not_supported_outlined,
                            color: Colors.grey)
                        : const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2)),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: Text('${widget.index + 1}. ${widget.design.label}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: sel ? AppColors.primary : C.text,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700)),
            ),
            if (sel)
              const Icon(Icons.check_circle_rounded,
                  size: 16, color: AppColors.primary),
          ]),
        ]),
      ),
    );
  }
}
