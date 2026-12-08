import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/compliance.dart';
import '../domain/dates.dart';
import 'theme.dart';

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Copies [text] and says so.
Future<void> copyText(BuildContext context, String text, String what) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) showMessage(context, '$what copied');
}

/// Hands [text] to the system share sheet — the user picks the app (email,
/// WhatsApp, a printer app). This app sends nothing itself.
Future<void> shareText(
  BuildContext context,
  String text,
  String subject,
) async {
  try {
    await SharePlus.instance.share(ShareParams(text: text, subject: subject));
  } on Exception {
    if (context.mounted) {
      await copyText(context, text, 'Sharing is not available here, so it was');
    }
  }
}

String today() => isoOf(DateTime.now());

Future<void> push(BuildContext context, Widget screen) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

/// COMPLIANT / CHECK / NOT COMPLIANT in its colour.
class VerdictBadge extends StatelessWidget {
  const VerdictBadge(this.verdict, {super.key});

  final Verdict verdict;

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.verdictColor(verdict, Theme.of(context).colorScheme);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: color, width: 1.5),
        borderRadius: const BorderRadius.all(Radius.circular(8)),
      ),
      child: Text(
        verdict.label,
        style: TextStyle(color: color, fontWeight: FontWeight.w800),
      ),
    );
  }
}

/// A finding, coloured by how serious it is.
class FindingTile extends StatelessWidget {
  const FindingTile(this.finding, {super.key});

  final Finding finding;

  @override
  Widget build(BuildContext context) {
    final breach = finding.severity == Severity.breach;
    final color = AppTheme.verdictColor(
      breach ? Verdict.breach : Verdict.check,
      Theme.of(context).colorScheme,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            breach ? Icons.block : Icons.warning_amber_rounded,
            color: color,
            size: 20,
            semanticLabel: breach ? 'Breach' : 'Check',
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(finding.message)),
        ],
      ),
    );
  }
}

/// A red card for something the user must know before trusting the screen.
class Notice extends StatelessWidget {
  const Notice(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(message, style: TextStyle(color: scheme.onErrorContainer)),
      ),
    );
  }
}

/// A plain text field with a label; [error] shown under it when not null.
class Field extends StatelessWidget {
  const Field(
    this.controller,
    this.label, {
    this.onChanged,
    this.error,
    this.helper,
    this.number = false,
    this.lines = 1,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final ValueChanged<String>? onChanged;
  final String? error;
  final String? helper;
  final bool number;
  final int lines;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          errorText: error,
          helperText: helper,
          helperMaxLines: 3,
        ),
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true)
            : null,
        minLines: 1,
        maxLines: lines,
        onChanged: onChanged,
      ),
    );
  }
}

/// A `yyyy-mm-dd` field with a calendar button.
class DateField extends StatelessWidget {
  const DateField(
    this.controller,
    this.label, {
    required this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final ValueChanged<String> onChanged;

  Future<void> _pick(BuildContext context) async {
    final day = dayNumber(controller.text);
    final initial = day == null
        ? DateTime.now()
        : DateTime.utc(1970).add(Duration(days: day));
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(initial.year, initial.month, initial.day),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    controller.text = isoOf(picked);
    onChanged(controller.text);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          hintText: 'yyyy-mm-dd',
          errorText: controller.text.isEmpty || isDate(controller.text)
              ? null
              : 'Use yyyy-mm-dd, e.g. ${today()}',
          suffixIcon: IconButton(
            tooltip: 'Pick a date',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () => _pick(context),
          ),
        ),
        keyboardType: TextInputType.datetime,
        onChanged: onChanged,
      ),
    );
  }
}

/// A labelled figure in a summary card.
class Figure extends StatelessWidget {
  const Figure(this.label, this.value, {this.color, super.key});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: text.bodySmall),
        Text(value, style: text.titleLarge?.copyWith(color: color)),
      ],
    );
  }
}

/// Section heading inside a list.
class Heading extends StatelessWidget {
  const Heading(this.text, {this.trailing, super.key});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.titleLarge),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
