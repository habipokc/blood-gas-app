import 'package:flutter_test/flutter_test.dart';
import 'package:blood_gas_app/core/utils/text_parser.dart';

void main() {
  late TextParser parser;

  setUp(() {
    parser = TextParser();
  });

  group('TextParser - Basic Parsing', () {
    test('should parse standard clean labels correctly', () {
      const input = '''
pH 7.35
pCO2 35.0
pO2 80.0
cNa 135
cK 4.5
''';
      final result = parser.parse(input);

      expect(result['pH'], 7.35);
      expect(result['pCO2'], 35.0);
      expect(result['pO2'], 80.0);
      expect(result['cNa'], 135.0);
      expect(result['cK'], 4.5);
    });

    test('should handle commas instead of dots', () {
      const input = '''
pH 7,35
pCO2 35,0
''';
      final result = parser.parse(input);

      expect(result['pH'], 7.35);
      expect(result['pCO2'], 35.0);
    });

    test('should handle common OCR typos in labels', () {
      const input = '''
pC02 35.0
p02 80.0
''';
      final result = parser.parse(input);

      expect(result['pCO2'], 35.0);
      expect(result['pO2'], 80.0);
    });

    test('should handle labels and values on the same line', () {
      const input = 'pH 7.42 pCO2 38.5';
      final result = parser.parse(input);
      expect(result['pH'], 7.42);
      expect(result['pCO2'], 38.5);
    });

    test('should return empty map for empty input', () {
      final result = parser.parse('');
      expect(result, isEmpty);
    });
  });

  group('TextParser - Negative Values', () {
    test('should parse negative BE values', () {
      const input = '''
BE(Ecf) -2.5
cBase(B)c -3.1
''';
      final result = parser.parse(input);
      expect(result['cBaseEcf'], -2.5);
      expect(result['cBaseB'], -3.1);
    });

    test('should parse standalone BE with negative value', () {
      const input = 'BE -4.0';
      final result = parser.parse(input);
      expect(result['cBaseEcf'], -4.0);
    });
  });

  group('TextParser - OCR Typo Normalization', () {
    test('should fix O→0 in numeric sequences', () {
      // If OCR reads "7.3O" instead of "7.30"
      const input = 'pH 7.3O';
      final result = parser.parse(input);
      // After normalization: "7.30" → 7.30
      // But "O" at end of number gets fixed
      expect(result.containsKey('pH'), true);
    });
  });

  group('TextParser - Separator Handling', () {
    test('should handle colon separator', () {
      const input = 'pH : 7.35';
      final result = parser.parse(input);
      expect(result['pH'], 7.35);
    });

    test('should handle equals separator', () {
      const input = 'cK+ = 5.2 mmol/L';
      final result = parser.parse(input);
      expect(result['cK'], 5.2);
    });
  });

  group('TextParser - Units Handling', () {
    test('should skip unit tokens between label and value', () {
      const input = '''
cK+ mmol/L 4.0
cNa+ mmol/L 135
Glu mg/dL 90
''';
      final result = parser.parse(input);
      expect(result['cK'], 4.0);
      expect(result['cNa'], 135.0);
      expect(result['cGlu'], 5.0); // mg/dL → mmol/L
    });
  });

  group('TextParser - Acid Base & Special Keys', () {
    test('should parse HCO3 values', () {
      const input = '''
HCO3 24.5
HCO3std 22.0
''';
      final result = parser.parse(input);
      expect(result['cHCO3P'], 24.5);
      expect(result['cHCO3Pst'], 22.0);
    });
  });

  group('TextParser - Multi-line Parsing', () {
    test('should handle label on one line, value on next', () {
      const input = '''
pH
7.35
pCO2
38.0
''';
      final result = parser.parse(input);
      expect(result['pH'], 7.35);
      expect(result['pCO2'], 38.0);
    });
  });

  group('TextParser - Validation', () {
    test('should reject physiologically impossible values', () {
      const input = '''
pH 14.0
pCO2 35.0
''';
      final result = parser.parse(input);
      expect(result.containsKey('pH'), false); // 14.0 is out of range
      expect(result['pCO2'], 35.0);
    });
  });

  group('TextParser - Case Insensitivity', () {
    test('should handle mixed case labels', () {
      const input = '''
ph 7.40
PCO2 40
''';
      final result = parser.parse(input);
      expect(result['pH'], 7.40);
      expect(result['pCO2'], 40.0);
    });
  });

  group('TextParser - Noise Handling', () {
    test('should handle noisy OCR output', () {
      const input = '''
      Report
      
      pH : 7.35
      cK+ = 5.2 mmol/L
      ''';
      final result = parser.parse(input);
      expect(result['pH'], 7.35);
      expect(result['cK'], 5.2);
    });
  });

  group('TextParser - Section-Based Fallback', () {
    test('should parse values using section headers when labels are garbled', () {
      const input = '''
Blood as Values
ph 7.230
538
69 8
Oximetry Values
Hb 131
Hcte 40.2
sO2 88 4
FO0-b 86.6
09
FHHD 11.4
EMettHb 1.1
Electrolyte Values
Na 140
K 2.7
Ca 1.09
Metabolite Values
1 3lu 106
1c.ac 153
Acid Base Status
G 3ase(B)c -59
-47
194
21.7
''';
      final parser = TextParser();
      final result = parser.parse(input);
      
      expect(result['pH'], 7.230);
      expect(result['cNa'], 140.0);
      expect(result['cK'], 2.7);
      expect(result['cCa'], 1.09);
      
      print('Section fallback test results: $result');
    });
  });

  group('TextParser - Units are converted to the displayed unit', () {
    const cases = {
      'Glu 106 mg/dL': ('cGlu', 5.88),
      'Glu 5.9 mmol/L': ('cGlu', 5.9),
      'cLac 15.3 mg/dL': ('cLac', 1.7),
      'cLac 1.7 mmo1/L': ('cLac', 1.7),
      'pCO2 5.3 kPa': ('pCO2', 39.75),
      'pCO2(T) 42 mmHg': ('pCO2T', 5.6),
      'pO2(T) 130 mmHg': ('pO2T', 17.33),
      'p50 26.6 mmHg': ('p50c', 3.55),
      'ctBil 0.8 mg/dL': ('ctBil', 13.68),
      'ctBil 14 µmol/L': ('ctBil', 14.0),
      'ctHb 131 g/L': ('ctHb', 13.1),
    };
    cases.forEach((input, expected) {
      test(input, () => expect(parser.parse(input), {expected.$1: expected.$2}));
    });

    test('unit on the value line is used when the label is on its own line', () {
      expect(parser.parse('Glu\n106 mg/dL'), {'cGlu': 5.88});
    });
  });

  group('TextParser - Uncertain values stay empty', () {
    const inputs = [
      'Glu 106', // no unit: mg/dL or mmol/L?
      'cLac 15.3',
      'pO2(T) 38',
      'Glu\n106',
      'ctBil 14 mmol/L', // misread µmol/L
      'pH 7 23', // lost decimal point, not 7.0
      'pH\n7 23',
      'pH 7',
      'K 2 7',
    ];
    for (final input in inputs) {
      test(input.replaceAll('\n', ' / '), () => expect(parser.parse(input), isEmpty));
    }

    test('a rejected value is not given to the label waiting above it', () {
      expect(parser.parse('cNa\nGlu 106'), isEmpty);
    });
  });

  group('TextParser - Section fallback does not shift values', () {
    test('digits inside a garbled label are not the value', () {
      const input = '''
Acid Base Status
G 3ase(X)c -5.9 mmol/L
xx -4.7 mmol/L
yy 19.4 mmol/L
zz 21.7 mmol/L
''';
      expect(parser.parse(input), {
        'cBaseB': -5.9, 'cBaseEcf': -4.7, 'cHCO3Pst': 19.4, 'cHCO3P': 21.7,
      });
    });

    test('a section with a missing row is left empty', () {
      const input = '''
Metabolite Values
xx 1.5 mmol/L
yy 12 umol/L
zz 290 mmol/kg
''';
      expect(parser.parse(input), isEmpty);
    });
  });
}
