import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/session.dart';
import '../app/theme.dart';
import '../core/format.dart';
import '../core/strings.dart';
import '../data/repository.dart';
import 'kit_assets.dart';

extension Ctx on BuildContext {
  AppController get app =>
      ProviderScope.containerOf(this, listen: false).read(controllerProvider);
  bool get fa => app.fa;
}

void showError(BuildContext context, Object e) {
  final fa = context.fa;
  final msg = e is HeliumException ? e.message(fa) : '$e';
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(msg), backgroundColor: HeliumColors.danger),
  );
}

void showOk(BuildContext context, String faText, String enText) {
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(tr(context.fa, faText, enText))));
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String actionId,
  required String titleFa,
  required String titleEn,
  String bodyFa = '',
  String bodyEn = '',
  bool destructive = false,
}) async {
  final fa = context.fa;
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr(fa, titleFa, titleEn)),
      content: bodyFa.isEmpty ? null : Text(tr(fa, bodyFa, bodyEn)),
      actions: [
        TextButton(
          key: Key('$actionId.cancel'),
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(tr(fa, 'لغو', 'Cancel')),
        ),
        FilledButton(
          key: Key('$actionId.confirm'),
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: HeliumColors.danger,
                  minimumSize: const Size(96, 48),
                )
              : FilledButton.styleFrom(minimumSize: const Size(96, 48)),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(tr(fa, 'تأیید', 'Confirm')),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Helium brand mark: the provided kit asset
/// (assets/images/helium-mark.png), as in every reference header
/// and onboarding brand block.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 72});
  final double size;

  @override
  Widget build(BuildContext context) =>
      KitImage('helium-mark', width: size, height: size);
}

/// Reference brand block (.brand): kit mark 76dp, "Helium" 32sp,
/// offline subtitle — onboarding and login headers.
class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, this.markSize = 76});
  final double markSize;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        BrandMark(size: markSize),
        const Text(
          'Helium',
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w700,
            fontFamily: 'Vazirmatn',
          ),
        ),
        Text(
          tr(
            context.fa,
            'حسابداری و انبارداری آفلاین',
            'Offline accounting & inventory',
          ),
          style: const TextStyle(fontSize: 12, color: HeliumColors.muted),
        ),
      ],
    );
  }
}

/// Reference notice pill (.notice): mint background, green text.
class NoticeBox extends StatelessWidget {
  const NoticeBox(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF19433E) : const Color(0xFFE8F5EB),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          color: dark ? const Color(0xFFD0F0E7) : const Color(0xFF0B6739),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(
    this.text, {
    super.key,
    this.linkText,
    this.onLink,
    this.linkKey,
  });
  final String text;
  final String? linkText;
  final VoidCallback? onLink;
  final Key? linkKey;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                fontFamily: 'Vazirmatn',
              ),
            ),
          ),
          if (linkText != null)
            TextButton(
              key: linkKey,
              onPressed: onLink,
              child: Text(
                linkText!,
                style: const TextStyle(
                  fontSize: 12,
                  color: HeliumColors.primary,
                  fontFamily: 'Vazirmatn',
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.faText, required this.enText});
  final String faText;
  final String enText;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      child: Center(
        child: Column(
          children: [
            const KitImage('plant', width: 96, height: 84),
            const SizedBox(height: 12),
            Text(
              tr(context.fa, faText, enText),
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).hintColor),
            ),
          ],
        ),
      ),
    );
  }
}

/// FutureBuilder that reloads whenever the app data revision bumps.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({super.key, required this.future, required this.builder});
  final Future<T> Function() future;
  final Widget Function(BuildContext, T) builder;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => FutureBuilder<T>(
        key: ValueKey(app.dataRevision),
        future: future(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return EmptyState(
              faText: 'خطا: ${snap.error}',
              enText: 'Error: ${snap.error}',
            );
          }
          return builder(context, snap.data as T);
        },
      ),
    );
  }
}

class TextFieldX extends StatelessWidget {
  const TextFieldX({
    super.key,
    required this.controller,
    required this.labelFa,
    required this.labelEn,
    this.keyboardType,
    this.obscure = false,
    this.maxLines = 1,
    this.suffixIcon,
    this.onChanged,
    this.textDirection,
  });
  final TextEditingController controller;
  final String labelFa;
  final String labelEn;
  final TextInputType? keyboardType;
  final bool obscure;
  final int maxLines;
  final Widget? suffixIcon;
  final ValueChanged<String>? onChanged;
  final TextDirection? textDirection;

  @override
  Widget build(BuildContext context) {
    // Reference form pattern: bold 12sp label above a radius-15 field.
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(context.fa, labelFa, labelEn),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          TextField(
            controller: controller,
            keyboardType: keyboardType,
            obscureText: obscure,
            maxLines: maxLines,
            onChanged: onChanged,
            textDirection: textDirection,
            decoration: InputDecoration(suffixIcon: suffixIcon),
          ),
        ],
      ),
    );
  }
}

class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.labelFa,
    required this.labelEn,
    required this.actionId,
  });
  final TextEditingController controller;
  final String labelFa;
  final String labelEn;
  final String actionId;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    return TextFieldX(
      controller: widget.controller,
      labelFa: widget.labelFa,
      labelEn: widget.labelEn,
      obscure: !_visible,
      textDirection: TextDirection.ltr,
      suffixIcon: IconButton(
        key: Key('${widget.actionId}.visibility'),
        icon: KitIcon(
          'eye',
          color: _visible ? HeliumColors.primary : HeliumColors.muted,
        ),
        onPressed: () => setState(() => _visible = !_visible),
      ),
    );
  }
}

/// Dropdown picker over repository rows (id + label).
class RowPicker extends StatelessWidget {
  const RowPicker({
    super.key,
    required this.labelFa,
    required this.labelEn,
    required this.rows,
    required this.value,
    required this.onChanged,
    this.labelOf,
  });
  final String labelFa;
  final String labelEn;
  final List<Map<String, Object?>> rows;
  final int? value;
  final ValueChanged<int?> onChanged;
  final String Function(Map<String, Object?>)? labelOf;

  @override
  Widget build(BuildContext context) {
    final ids = rows.map((r) => (r['id'] as num).toInt()).toSet();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<int>(
        initialValue: ids.contains(value) ? value : null,
        decoration: InputDecoration(
          labelText: tr(context.fa, labelFa, labelEn),
        ),
        items: rows
            .map(
              (r) => DropdownMenuItem<int>(
                value: (r['id'] as num).toInt(),
                child: Text(labelOf?.call(r) ?? '${r['name'] ?? ''}'),
              ),
            )
            .toList(),
        onChanged: onChanged,
      ),
    );
  }
}

class MoneyText extends StatelessWidget {
  const MoneyText(this.minor, {super.key, this.style, this.signed = false});
  final int minor;
  final TextStyle? style;
  final bool signed;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    var s = formatMoney(minor, fa: app.fa, toman: app.toman);
    if (signed && minor > 0) s = '+$s';
    return Text(s, style: style, textDirection: TextDirection.rtl);
  }
}

class MetricCard extends StatelessWidget {
  const MetricCard({
    super.key,
    required this.titleFa,
    required this.titleEn,
    required this.value,
    required this.icon,
    this.tint,
    this.route,
    this.actionId,
  });
  final String titleFa;
  final String titleEn;
  final Widget value;
  final String icon;
  final Color? tint;
  final String? route;
  final String? actionId;

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      color: dark ? null : (tint ?? const Color(0xFFEEF8F0)),
      child: InkWell(
        key: actionId == null ? null : Key(actionId!),
        borderRadius: BorderRadius.circular(23),
        onTap: route == null ? null : () => context.push(route!),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: dark
                          ? const Color(0xFF284A35)
                          : Colors.white.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: KitIcon(icon, size: 20),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      tr(fa, titleFa, titleEn),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DefaultTextStyle(
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Vazirmatn',
                ),
                child: value,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SearchField extends StatelessWidget {
  const SearchField({super.key, required this.onChanged, this.actionId});
  final ValueChanged<String> onChanged;
  final String? actionId;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: TextField(
        key: actionId == null ? null : Key(actionId!),
        onChanged: onChanged,
        decoration: InputDecoration(
          hintText: tr(context.fa, 'جستجو…', 'Search…'),
          prefixIcon: const Padding(
            padding: EdgeInsets.all(13),
            child: KitIcon('search', size: 21),
          ),
          filled: true,
          fillColor: Theme.of(context).colorScheme.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(32),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(32),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(32),
            borderSide: const BorderSide(color: HeliumColors.primary),
          ),
        ),
      ),
    );
  }
}
