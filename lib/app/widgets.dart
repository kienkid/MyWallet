import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/calc.dart';
import '../core/models.dart';
import '../core/money.dart';
import '../core/util.dart';
import 'providers.dart';
import 'strings.dart';

/// Runs a write action, bumps the data version, and shows a localized error
/// snackbar on failure. Returns true on success. Never logs financial data.
Future<bool> runAction(BuildContext context, WidgetRef ref, Future<void> Function() action) async {
  final s = ref.read(stringsProvider);
  try {
    await action();
    ref.read(dataVersionProvider.notifier).bump();
    return true;
  } on AppException catch (e) {
    if (context.mounted) showSnack(context, s.err(e.code));
  } catch (_) {
    if (context.mounted) showSnack(context, s['err_generic']);
  }
  return false;
}

void showSnack(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

Future<bool> confirmDialog(BuildContext context, S s,
    {required String title, required String message, String? confirmLabel}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(s['cancel'])),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Theme.of(c).colorScheme.error),
          onPressed: () => Navigator.pop(c, true),
          child: Text(confirmLabel ?? s['delete']),
        ),
      ],
    ),
  );
  return ok ?? false;
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.message, this.action, this.onAction});
  final IconData icon;
  final String message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 56, color: cs.outline),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
          if (action != null) ...[
            const SizedBox(height: 16),
            FilledButton.tonal(onPressed: onAction, child: Text(action!)),
          ],
        ]),
      ),
    );
  }
}

class ErrorView extends ConsumerWidget {
  const ErrorView({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    return EmptyState(
      icon: Icons.error_outline,
      message: s['err_load'],
      action: s['retry'],
      onAction: () => ref.read(dataVersionProvider.notifier).bump(),
    );
  }
}

class Loading extends StatelessWidget {
  const Loading({super.key});
  @override
  Widget build(BuildContext context) => const Center(child: CircularProgressIndicator());
}

class ColoredIcon extends StatelessWidget {
  const ColoredIcon({super.key, required this.icon, required this.color, this.size = 40});
  ColoredIcon.fromKey({super.key, required String iconKey, required this.color, this.size = 40})
      : icon = iconFor(iconKey);
  final IconData icon;
  final int color;
  final double size;
  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: size / 2,
        backgroundColor: Color(color),
        child: Icon(icon, color: Colors.white, size: size * 0.55),
      );
}

const int transferColor = 0xFF546E7A;
const int debtColor = 0xFF5E35B1;

Color amountColor(BuildContext context, TxType type) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final cs = Theme.of(context).colorScheme;
  return switch (type) {
    TxType.income => dark ? incomeColorDark : incomeColor,
    TxType.expense => dark ? expenseColorDark : expenseColor,
    TxType.transfer => cs.onSurfaceVariant,
    _ => cs.tertiary,
  };
}

IconData debtIcon(TxType t) => switch (t) {
      TxType.lend => Icons.call_made,
      TxType.borrow => Icons.call_received,
      TxType.collect => Icons.south_west,
      _ => Icons.north_east,
    };

class TxTile extends ConsumerWidget {
  const TxTile({super.key, required this.view, this.onTap});
  final TxView view;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final t = view.tx;
    final isTransfer = t.type == TxType.transfer;
    final amount = isTransfer
        ? formatMoney(t.amount, view.currencyCode, s.lang)
        : formatMoney(t.signed, view.currencyCode, s.lang, signed: true);
    final date = DateFormat.yMd(s.lang).add_Hm().format(t.occurredAt);
    final title = s.txTitle(view);
    final walletText = isTransfer ? '${view.walletName} → ${view.toWalletName ?? ''}' : view.walletName;
    final Widget leading = switch (t.type) {
      TxType.income || TxType.expense when view.category != null =>
        ColoredIcon.fromKey(iconKey: view.category!.iconKey, color: view.category!.colorValue),
      TxType.transfer => const ColoredIcon(icon: Icons.swap_horiz, color: transferColor),
      _ => ColoredIcon(icon: debtIcon(t.type), color: debtColor),
    };
    return Semantics(
      label: '$title, $amount, $walletText, $date',
      button: onTap != null,
      excludeSemantics: true,
      child: ListTile(
        onTap: onTap,
        minVerticalPadding: 8,
        leading: leading,
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          [walletText, date, if ((t.note ?? '').isNotEmpty) t.note!].join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Text(amount,
            style: TextStyle(fontWeight: FontWeight.w600, color: amountColor(context, t.type))),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 8, 4),
        child: Row(children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(text, style: Theme.of(context).textTheme.titleMedium),
            ),
          ),
          ?trailing,
        ]),
      );
}

/// Grid picker for icon + colour. Returns (iconKey, colorValue) or null.
Future<(String, int)?> pickIconAndColor(BuildContext context, S s, String icon, int color) {
  var selIcon = icon;
  var selColor = color;
  return showModalBottomSheet<(String, int)>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s['color'], style: Theme.of(c).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final col in colorPalette)
                Semantics(
                  label: '${s['color']} ${colorToHex(col)}',
                  selected: col == selColor,
                  button: true,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() => selColor = col),
                    child: CircleAvatar(
                      radius: 22,
                      backgroundColor: Color(col),
                      child: col == selColor ? const Icon(Icons.check, color: Colors.white) : null,
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 16),
            Text(s['icon'], style: Theme.of(c).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final k in iconCatalog.keys)
                IconButton.filledTonal(
                  tooltip: k,
                  isSelected: k == selIcon,
                  onPressed: () => setState(() => selIcon = k),
                  icon: Icon(iconFor(k)),
                  selectedIcon: Icon(iconFor(k), color: Color(selColor)),
                ),
            ]),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(c, (selIcon, selColor)),
                child: Text(s['done']),
              ),
            ),
          ]),
        ),
      ),
    ),
  );
}

/// Grouped, searchable category picker (parents with indented children).
/// Returns the chosen category id, or null if dismissed.
Future<String?> pickCategory(BuildContext context, S s, List<Category> categories, String? selectedId) {
  final ordered = orderTree(categories);
  var query = '';
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => StatefulBuilder(builder: (c, setState) {
      final q = normalizeText(query.trim());
      final parentName = {for (final x in categories) x.id: s.categoryName(x)};
      final visible = q.isEmpty
          ? ordered
          : ordered.where((x) {
              final own = normalizeText(s.categoryName(x));
              final par = x.parentId == null ? '' : normalizeText(parentName[x.parentId] ?? '');
              return own.contains(q) || par.contains(q);
            }).toList();
      return SafeArea(
        child: SizedBox(
          height: MediaQuery.of(c).size.height * 0.75,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: s['searchCategory']),
                onChanged: (v) => setState(() => query = v),
              ),
            ),
            Expanded(
              child: visible.isEmpty
                  ? Center(child: Text(s['noResults']))
                  : ListView(children: [
                      for (final x in visible)
                        ListTile(
                          contentPadding: EdgeInsets.only(left: x.parentId == null ? 16 : 48, right: 16),
                          leading: ColoredIcon.fromKey(
                              iconKey: x.iconKey, color: x.colorValue, size: x.parentId == null ? 36 : 30),
                          title: Text(
                            s.categoryName(x),
                            style: x.parentId == null ? const TextStyle(fontWeight: FontWeight.w600) : null,
                          ),
                          trailing: x.id == selectedId ? const Icon(Icons.check) : null,
                          onTap: () => Navigator.pop(c, x.id),
                        ),
                    ]),
            ),
          ]),
        ),
      );
    }),
  );
}

/// Bottom sheet with every "add" action. [debtOnly] limits it to lend/borrow.
Future<TxType?> chooseAddType(BuildContext context, S s, {bool debtOnly = false}) {
  final items = <(TxType, IconData, String)>[
    if (!debtOnly) (TxType.expense, Icons.remove_circle_outline, s['expense']),
    if (!debtOnly) (TxType.income, Icons.add_circle_outline, s['income']),
    if (!debtOnly) (TxType.transfer, Icons.swap_horiz, s['transfer']),
    (TxType.lend, Icons.call_made, s['lend']),
    (TxType.borrow, Icons.call_received, s['borrow']),
  ];
  return showModalBottomSheet<TxType>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final it in items)
          ListTile(
            leading: Icon(it.$2),
            title: Text(it.$3),
            subtitle: it.$1.isLoan ? Text(s['${it.$1.name}Hint']) : null,
            onTap: () => Navigator.pop(c, it.$1),
          ),
        const SizedBox(height: 8),
      ]),
    ),
  );
}

/// Shared amount field. Tapping it opens the calculator keypad instead of the
/// phone keyboard. When the keypad closes (Done, back button or tap outside)
/// any unfinished sum such as "50.000 + 25.000" is calculated automatically,
/// so the controller holds a plain formatted number and forms can keep using
/// parseAmount(controller.text).
class AmountField extends StatefulWidget {
  const AmountField({super.key, required this.controller, required this.s, this.max, this.autofocus = false});
  final TextEditingController controller;
  final S s;
  final int? max;
  final bool autofocus; // opens the keypad when the form appears

  @override
  State<AmountField> createState() => _AmountFieldState();
}

class _AmountFieldState extends State<AmountField> {
  bool _padOpen = false;

  @override
  void initState() {
    super.initState();
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openPad();
      });
    }
  }

  /// Replaces an expression left in the field with its result.
  void _resolve() {
    final c = widget.controller;
    final raw = normalizeExpr(c.text);
    if (raw.isEmpty) {
      if (c.text.isNotEmpty) c.text = '';
      return;
    }
    final r = evaluateExpr(raw);
    // Invalid (e.g. divide by 0): keep the expression so the validator shows the error.
    if (r.isOk) c.text = formatAmountInput(r.value!, widget.s.lang);
  }

  Future<void> _openPad() async {
    if (_padOpen) return;
    _padOpen = true;
    FocusScope.of(context).unfocus(); // close the system keyboard (e.g. from the note field)
    final s = widget.s;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => CalculatorPad(
        initial: normalizeExpr(widget.controller.text),
        s: s,
        max: widget.max,
        onChanged: (raw) => widget.controller.text = formatExpr(raw, s.lang),
      ),
    );
    _padOpen = false;
    if (mounted) _resolve();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return TextFormField(
      controller: widget.controller,
      readOnly: true, // input comes from the calculator keypad only
      showCursor: false,
      enableInteractiveSelection: false,
      onTap: _openPad,
      style: Theme.of(context).textTheme.headlineSmall,
      decoration: InputDecoration(
        labelText: s['amount'],
        suffixText: '₫',
        suffixIcon: IconButton(
          tooltip: s['calculator'],
          icon: const Icon(Icons.calculate_outlined),
          onPressed: _openPad,
        ),
        helperText: widget.max == null
            ? null
            : '${s['maxAmount']}: ${formatMoney(widget.max!, defaultCurrency, s.lang)}',
      ),
      validator: (v) {
        final a = amountFromInput(v ?? '');
        if (a == null) return s['err_amountInvalid'];
        if (widget.max != null && a > widget.max!) return s['err_overpayment'];
        // Safety net: never hand an expression to parseAmount in the forms.
        if (hasCalcOp(normalizeExpr(v ?? ''))) {
          widget.controller.text = formatAmountInput(a, s.lang);
        }
        return null;
      },
    );
  }
}

/// Calculator keypad shown in a bottom sheet by [AmountField].
/// Works on a raw expression such as "50000+25000" (see core/calc.dart).
class CalculatorPad extends StatefulWidget {
  const CalculatorPad({super.key, required this.initial, required this.s, required this.onChanged, this.max});
  final String initial;
  final S s;
  final int? max;
  final ValueChanged<String> onChanged; // live update of the amount field

  @override
  State<CalculatorPad> createState() => _CalculatorPadState();
}

class _CalculatorPadState extends State<CalculatorPad> {
  late String _raw = widget.initial;
  String? _error;

  void _set(String raw) {
    setState(() {
      _raw = raw;
      _error = null;
    });
    widget.onChanged(raw);
  }

  void _press(String key) {
    HapticFeedback.selectionClick();
    _set(calcInput(_raw, key));
  }

  String? _check(CalcResult r) {
    if (!r.isOk) return widget.s['err_amountInvalid'];
    if (widget.max != null && r.value! > widget.max!) return widget.s['err_overpayment'];
    return null;
  }

  void _equals() {
    HapticFeedback.selectionClick();
    if (_raw.isEmpty) return;
    final r = evaluateExpr(_raw);
    if (r.isOk) _set(r.value!.toString());
    setState(() => _error = _check(r));
  }

  void _done() {
    HapticFeedback.selectionClick();
    if (_raw.isEmpty) {
      Navigator.pop(context);
      return;
    }
    final r = evaluateExpr(_raw);
    final err = _check(r);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    _set(r.value!.toString());
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final live = hasCalcOp(_raw) ? evaluateExpr(_raw) : null;
    final String? liveText = _error ??
        (live == null
            ? null
            : live.isOk
                ? '= ${formatAmountInput(live.value!, s.lang)}'
                : (live.error == CalcError.empty ? null : s['err_amountInvalid']));
    final liveIsError = _error != null || (live != null && !live.isOk && live.error != CalcError.empty);

    Widget key(
      String label, {
      required VoidCallback onTap,
      VoidCallback? onLongPress,
      Color? bg,
      Color? fg,
      IconData? icon,
      String? semantic,
      int flex = 1,
    }) {
      final color = fg ?? cs.onSurface;
      return Expanded(
        flex: flex,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Semantics(
            button: true,
            label: semantic ?? label,
            excludeSemantics: true,
            child: Material(
              color: bg ?? cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: onTap,
                onLongPress: onLongPress,
                child: SizedBox(
                  height: 56,
                  child: Center(
                    child: icon != null
                        ? Icon(icon, color: color)
                        : Text(label,
                            style: theme.textTheme.titleLarge?.copyWith(color: color, fontWeight: FontWeight.w600)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget digit(String d) => key(d, onTap: () => _press(d));
    Widget op(String o) => key(o,
        onTap: () => _press(o), bg: cs.secondaryContainer, fg: cs.onSecondaryContainer);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(s['amount'], style: theme.textTheme.labelLarge),
          ),
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  _raw.isEmpty ? '0 ₫' : '${formatExpr(_raw, s.lang)} ₫',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: _raw.isEmpty ? cs.outline : cs.onSurface,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 24,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Align(
                alignment: Alignment.centerRight,
                child: liveText == null
                    ? null
                    : Text(liveText,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(color: liveIsError ? cs.error : cs.primary)),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(children: [
            key('C',
                onTap: () => _press('clear'),
                semantic: s['clear'],
                bg: cs.tertiaryContainer,
                fg: cs.onTertiaryContainer),
            key('⌫',
                onTap: () => _press('back'),
                onLongPress: () => _press('clear'),
                icon: Icons.backspace_outlined,
                semantic: s['delete'],
                bg: cs.tertiaryContainer,
                fg: cs.onTertiaryContainer),
            op(opDiv),
            op(opMul),
          ]),
          Row(children: [digit('7'), digit('8'), digit('9'), op(opSub)]),
          Row(children: [digit('4'), digit('5'), digit('6'), op(opAdd)]),
          Row(children: [
            digit('1'),
            digit('2'),
            digit('3'),
            key('=', onTap: _equals, bg: cs.secondaryContainer, fg: cs.onSecondaryContainer),
          ]),
          Row(children: [
            key('000', onTap: () => _press('000')),
            digit('0'),
            key(s['done'], onTap: _done, bg: cs.primary, fg: cs.onPrimary, flex: 2),
          ]),
        ]),
      ),
    );
  }
}

/// Date + time row used by every form.
class DateTimeRow extends StatelessWidget {
  const DateTimeRow({super.key, required this.value, required this.s, required this.onChanged});
  final DateTime value;
  final S s;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final future = value.isAfter(DateTime.now().add(const Duration(minutes: 1)));
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.event),
      title: Text(DateFormat.yMMMMEEEEd(s.lang).add_Hm().format(value)),
      subtitle: future ? Text(s['futureDateWarning']) : null,
      trailing: TextButton(
        onPressed: () async {
          final d = await showDatePicker(
            context: context,
            initialDate: value,
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
            locale: Locale(s.lang),
          );
          if (d == null || !context.mounted) return;
          final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(value));
          onChanged(DateTime(d.year, d.month, d.day, t?.hour ?? value.hour, t?.minute ?? value.minute));
        },
        child: Text(s['change']),
      ),
    );
  }
}

/// Wallet dropdown limited to active wallets (+ [keepId] if archived).
class WalletDropdown extends StatelessWidget {
  const WalletDropdown({
    super.key,
    required this.wallets,
    required this.value,
    required this.label,
    required this.onChanged,
    this.validator,
  });
  final List<WalletWithBalance> wallets;
  final String? value;
  final String label;
  final ValueChanged<String?> onChanged;
  final FormFieldValidator<String>? validator;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
        key: ValueKey('wd$label$value'),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        validator: validator,
        items: [
          for (final w in wallets)
            DropdownMenuItem(
              value: w.wallet.id,
              child: Row(children: [
                ColoredIcon.fromKey(iconKey: w.wallet.iconKey, color: w.wallet.colorValue, size: 28),
                const SizedBox(width: 12),
                Expanded(child: Text(w.wallet.name, overflow: TextOverflow.ellipsis)),
              ]),
            ),
        ],
        onChanged: onChanged,
      );
}

