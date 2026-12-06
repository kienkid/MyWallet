// Pure-Dart calculator behind the amount keypad. No Flutter widgets here.
//
// - Standard order of operations: × and ÷ before + and −.
// - Exact arithmetic with BigInt fractions, so 100.000 ÷ 3 × 3 = 100.000.
// - The final result is rounded to the nearest whole number (half away from
//   zero) because VND has no decimals.
// - A trailing operator is ignored: "50000+" evaluates to 50000.
import 'money.dart' show maxAmount;

const String opAdd = '+';
const String opSub = '−'; // U+2212 minus sign
const String opMul = '×';
const String opDiv = '÷';
const Set<String> calcOps = {opAdd, opSub, opMul, opDiv};

/// Max digits in one number on the keypad (same limit as stored amounts).
const int maxCalcDigits = 15;

bool isCalcOp(String c) => calcOps.contains(c);

bool _isDigit(String c) => c.length == 1 && c.codeUnitAt(0) >= 0x30 && c.codeUnitAt(0) <= 0x39;

/// Converts displayed text ("50.000 + 25.000 ₫", "1,250,000") into the raw
/// keypad form ("50000+25000"). Grouping separators, spaces and currency
/// symbols are dropped; ASCII operators are mapped to the keypad symbols.
String normalizeExpr(String text) {
  final b = StringBuffer();
  for (final r in text.runes) {
    final c = String.fromCharCode(r);
    if (_isDigit(c)) {
      b.write(c);
    } else if (c == '+') {
      b.write(opAdd);
    } else if (c == '-' || c == opSub) {
      b.write(opSub);
    } else if (c == '*' || c == 'x' || c == 'X' || c == opMul) {
      b.write(opMul);
    } else if (c == '/' || c == ':' || c == opDiv) {
      b.write(opDiv);
    }
  }
  return b.toString();
}

/// True when [raw] contains at least one operator.
bool hasCalcOp(String raw) => raw.split('').any(isCalcOp);

String _group(String digits, String lang) {
  final sep = lang == 'vi' ? '.' : ',';
  final b = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) b.write(sep);
    b.write(digits[i]);
  }
  return b.toString();
}

/// Display form of a raw expression: "50000+25000" -> "50.000 + 25.000" (vi).
String formatExpr(String raw, String lang) {
  final b = StringBuffer();
  final digits = StringBuffer();
  void flush() {
    if (digits.isNotEmpty) {
      b.write(_group(digits.toString(), lang));
      digits.clear();
    }
  }

  for (final c in raw.split('')) {
    if (_isDigit(c)) {
      digits.write(c);
    } else if (isCalcOp(c)) {
      flush();
      b.write(' $c ');
    }
  }
  flush();
  return b.toString().trimRight();
}

/// Applies one keypad key to a raw expression and returns the new expression.
/// Keys: '0'..'9', '000', the four operators, 'back', 'clear'.
/// ('=' and 'Done' are handled by the widget using [evaluateExpr].)
String calcInput(String raw, String key) {
  if (key == 'clear') return '';
  if (key == 'back') return raw.isEmpty ? raw : raw.substring(0, raw.length - 1);

  // Digits of the number currently being typed (after the last operator).
  var start = raw.length;
  while (start > 0 && _isDigit(raw[start - 1])) {
    start--;
  }
  final current = raw.substring(start);

  if (isCalcOp(key)) {
    if (raw.isEmpty) return raw; // no leading operator / negative numbers
    if (isCalcOp(raw[raw.length - 1])) return raw.substring(0, raw.length - 1) + key;
    return raw + key;
  }
  if (key == '000') {
    if (current.isEmpty || current == '0') return raw;
    if (current.length + 3 > maxCalcDigits) return raw;
    return '${raw}000';
  }
  if (_isDigit(key)) {
    if (current == '0') return raw.substring(0, raw.length - 1) + key; // no leading zeros
    if (current.length >= maxCalcDigits) return raw;
    return raw + key;
  }
  return raw;
}

enum CalcError { empty, malformed, divideByZero, notPositive, tooLarge }

class CalcResult {
  const CalcResult.ok(int this.value) : error = null;
  const CalcResult.fail(CalcError this.error) : value = null;
  final int? value;
  final CalcError? error;
  bool get isOk => value != null;
}

/// Exact fraction n/d with d > 0.
class _Frac {
  factory _Frac(BigInt n, [BigInt? d]) {
    var den = d ?? BigInt.one;
    var top = n;
    if (den.isNegative) {
      den = -den;
      top = -top;
    }
    final g = top.gcd(den);
    if (g > BigInt.one) {
      top = top ~/ g;
      den = den ~/ g;
    }
    return _Frac._(top, den);
  }
  const _Frac._(this.n, this.d);
  final BigInt n, d;

  bool get isZero => n == BigInt.zero;
  _Frac operator +(_Frac o) => _Frac(n * o.d + o.n * d, d * o.d);
  _Frac operator -(_Frac o) => _Frac(n * o.d - o.n * d, d * o.d);
  _Frac operator *(_Frac o) => _Frac(n * o.n, d * o.d);
  _Frac operator /(_Frac o) => _Frac(n * o.d, d * o.n);

  /// Nearest whole number, halves rounded away from zero.
  BigInt round() {
    final a = n.abs();
    var q = a ~/ d;
    if ((a % d) * BigInt.two >= d) q += BigInt.one;
    return n.isNegative ? -q : q;
  }
}

/// Evaluates a raw keypad expression (see [normalizeExpr]).
CalcResult evaluateExpr(String raw) {
  var e = raw;
  while (e.isNotEmpty && isCalcOp(e[e.length - 1])) {
    e = e.substring(0, e.length - 1);
  }
  if (e.isEmpty) return const CalcResult.fail(CalcError.empty);

  final nums = <BigInt>[];
  final ops = <String>[];
  final cur = StringBuffer();
  for (final c in e.split('')) {
    if (_isDigit(c)) {
      cur.write(c);
    } else if (isCalcOp(c)) {
      if (cur.isEmpty) return const CalcResult.fail(CalcError.malformed);
      nums.add(BigInt.parse(cur.toString()));
      cur.clear();
      ops.add(c);
    } else {
      return const CalcResult.fail(CalcError.malformed);
    }
  }
  if (cur.isEmpty) return const CalcResult.fail(CalcError.malformed);
  nums.add(BigInt.parse(cur.toString()));

  // Pass 1: × and ÷ (left to right) inside each term.
  final terms = <_Frac>[];
  final addOps = <String>[];
  var acc = _Frac(nums.first);
  for (var i = 0; i < ops.length; i++) {
    final next = _Frac(nums[i + 1]);
    switch (ops[i]) {
      case opMul:
        acc = acc * next;
      case opDiv:
        if (next.isZero) return const CalcResult.fail(CalcError.divideByZero);
        acc = acc / next;
      default:
        terms.add(acc);
        addOps.add(ops[i]);
        acc = next;
    }
  }
  terms.add(acc);

  // Pass 2: + and − (left to right).
  var total = terms.first;
  for (var i = 0; i < addOps.length; i++) {
    total = addOps[i] == opAdd ? total + terms[i + 1] : total - terms[i + 1];
  }

  final v = total.round();
  if (v <= BigInt.zero) return const CalcResult.fail(CalcError.notPositive);
  if (v > BigInt.from(maxAmount)) return const CalcResult.fail(CalcError.tooLarge);
  return CalcResult.ok(v.toInt());
}

/// Amount typed in an amount field: a plain number ("1.250.000") or an
/// expression ("50.000 + 25.000"). Returns null when invalid or not > 0.
int? amountFromInput(String text) {
  final r = evaluateExpr(normalizeExpr(text));
  return r.isOk ? r.value : null;
}
