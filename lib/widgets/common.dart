import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/session.dart';
import '../app/theme.dart';
import '../core/format.dart';
import '../core/strings.dart';
import '../data/repository.dart';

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

/// Helium brand mark drawn as vector shapes (no binary asset needed):
/// green rounded tile with a white H, matching the kit mark.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 72});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: HeliumColors.primary,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: CustomPaint(painter: _MarkPainter()),
    );
  }
}

class _MarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white;
    final s = size.width / 40;
    void bar(double x, double y, double w, double h) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x * s, y * s, w * s, h * s),
          Radius.circular(2 * s),
        ),
        paint,
      );
    }

    bar(9, 9, 7, 22);
    bar(21, 9, 10, 9);
    bar(21, 22, 10, 9);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Text(text, style: Theme.of(context).textTheme.titleLarge),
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
            Icon(
              Icons.inbox_outlined,
              size: 48,
              color: Theme.of(context).colorScheme.outline,
            ),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        obscureText: obscure,
        maxLines: maxLines,
        onChanged: onChanged,
        textDirection: textDirection,
        decoration: InputDecoration(
          labelText: tr(context.fa, labelFa, labelEn),
          suffixIcon: suffixIcon,
        ),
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
        icon: Icon(_visible ? Icons.visibility_off : Icons.visibility),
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
    this.route,
    this.actionId,
  });
  final String titleFa;
  final String titleEn;
  final Widget value;
  final IconData icon;
  final String? route;
  final String? actionId;

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return Card(
      child: InkWell(
        key: actionId == null ? null : Key(actionId!),
        borderRadius: BorderRadius.circular(20),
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
                      color: HeliumColors.mint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: HeliumColors.primary, size: 20),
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
          prefixIcon: const Icon(Icons.search),
        ),
      ),
    );
  }
}
