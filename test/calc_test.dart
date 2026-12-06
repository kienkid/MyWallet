import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_ledger/core/calc.dart';

int? ev(String raw) => evaluateExpr(raw).value;

void main() {
  group('evaluateExpr', () {
    test('× and ÷ before + and −', () {
      expect(ev('100+50×2'), 200);
      expect(ev('7−2×3'), 1);
      expect(ev('1000÷4+250'), 500);
    });
    test('division rounds to nearest whole number, exact fractions', () {
      expect(ev('100000÷3'), 33333);
      expect(ev('200000÷3'), 66667);
      expect(ev('1÷2'), 1); // half rounds up
      expect(ev('100000÷3×3'), 100000); // no floating-point drift
    });
    test('trailing operator is ignored (Save with unfinished sum)', () {
      expect(ev('50000+'), 50000);
      expect(ev('50000+25000×'), 75000);
    });
    test('invalid results', () {
      expect(evaluateExpr('').error, CalcError.empty);
      expect(evaluateExpr('5÷0').error, CalcError.divideByZero);
      expect(evaluateExpr('0').error, CalcError.notPositive);
      expect(evaluateExpr('10−20').error, CalcError.notPositive);
      expect(evaluateExpr('1÷3').error, CalcError.notPositive); // rounds to 0
      expect(evaluateExpr('999999999999999+1').error, CalcError.tooLarge);
      expect(evaluateExpr('+5').error, CalcError.malformed);
    });
  });

  group('amountFromInput', () {
    test('plain numbers in both languages', () {
      expect(amountFromInput('1.250.000'), 1250000);
      expect(amountFromInput('1,250,000'), 1250000);
      expect(amountFromInput('1250000 ₫'), 1250000);
      expect(amountFromInput(''), isNull);
      expect(amountFromInput('0'), isNull);
    });
    test('displayed expressions', () {
      expect(amountFromInput('50.000 + 25.000'), 75000);
      expect(amountFromInput('100.000 ÷ 3'), 33333);
      expect(amountFromInput('20,000 × 3 − 5,000'), 55000);
    });
  });

  group('keypad input', () {
    String type(List<String> keys) => keys.fold('', calcInput);
    test('digits, 000, no leading zeros', () {
      expect(type(['5', '000']), '5000');
      expect(type(['0', '0', '7']), '7');
      expect(type(['000']), ''); // 000 needs a leading digit
    });
    test('operators: no leading operator, last one replaces', () {
      expect(type(['+']), '');
      expect(type(['5', '+', '×']), '5×');
      expect(type(['5', '+', '3']), '5+3');
    });
    test('back and clear', () {
      expect(type(['1', '2', 'back']), '1');
      expect(type(['1', '+', '2', 'clear']), '');
    });
    test('15-digit limit per number', () {
      final fifteen = List.filled(15, '9');
      expect(type([...fifteen, '9']).length, 15);
      expect(type([...fifteen, '+', '1']), '${'9' * 15}+1');
    });
  });

  test('formatExpr groups digits per language', () {
    expect(formatExpr('50000+25000', 'vi'), '50.000 + 25.000');
    expect(formatExpr('1250000×3', 'en'), '1,250,000 × 3');
    expect(formatExpr('5000+', 'vi'), '5.000 +');
  });
}
