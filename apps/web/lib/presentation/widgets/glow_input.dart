import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_text_styles.dart';

/// A text field with an outer purple glow on focus — shadcn/ui style.
class GlowInput extends StatefulWidget {
  const GlowInput({
    super.key,
    this.controller,
    this.hint,
    this.label,
    this.maxLines = 1,
    this.minLines,
    this.onSubmitted,
    this.onChanged,
    this.autofocus = false,
    this.suffix,
    this.enabled = true,
    this.keyboardType,
  });

  final TextEditingController? controller;
  final String? hint;
  final String? label;
  final int maxLines;
  final int? minLines;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  final Widget? suffix;
  final bool enabled;
  final TextInputType? keyboardType;

  @override
  State<GlowInput> createState() => _GlowInputState();
}

class _GlowInputState extends State<GlowInput> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: _focused
            ? [
                BoxShadow(
                  color: AppColors.accentGlow,
                  blurRadius: 20,
                  spreadRadius: 2,
                ),
              ]
            : [],
      ),
      child: Focus(
        onFocusChange: (v) => setState(() => _focused = v),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.label != null) ...[
              Text(widget.label!, style: AppTextStyles.label),
              const SizedBox(height: 6),
            ],
            TextField(
              controller: widget.controller,
              maxLines: widget.maxLines,
              minLines: widget.minLines,
              autofocus: widget.autofocus,
              enabled: widget.enabled,
              onSubmitted: widget.onSubmitted,
              onChanged: widget.onChanged,
              keyboardType: widget.keyboardType,
              style: AppTextStyles.body,
              decoration: InputDecoration(
                hintText: widget.hint,
                suffixIcon: widget.suffix,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
