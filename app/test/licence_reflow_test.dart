// Licence texts come hard-wrapped for a terminal; the reader reflows them
// (lib/ui/about.dart, reflowLicence).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nearspan/ui/about.dart';

void main() {
  test('the GPL reads as headings and whole paragraphs', () {
    final blocks = reflowLicence(File('../LICENSE').readAsStringSync());
    String? kindOf(String text) => blocks.where((b) => b.text == text).firstOrNull?.kind.name;
    expect(kindOf('GNU GENERAL PUBLIC LICENSE'), 'heading');
    expect(kindOf('Preamble'), 'heading');
    expect(kindOf('TERMS AND CONDITIONS'), 'heading');
    expect(kindOf('0. Definitions.'), 'heading');
    expect(
      blocks.any(
        (b) =>
            b.kind == LicenceBlockKind.paragraph &&
            b.text ==
                'The GNU General Public License is a free, copyleft license for software and other kinds of works.',
      ),
      isTrue,
    );
    // No paragraph keeps the terminal's line breaks.
    final paragraphs = blocks.where((b) => b.kind == LicenceBlockKind.paragraph);
    expect(paragraphs.every((b) => !b.text.contains('\n')), isTrue);
  });

  test('a short MIT text keeps its notice and its paragraphs', () {
    const mit =
        'MIT License\n\nCopyright (c) 2026 Example\n\nPermission is hereby granted, free of charge,\nto any person.\n';
    final blocks = reflowLicence(mit);
    expect(blocks.first.kind, LicenceBlockKind.heading);
    expect(blocks.last.text, 'Permission is hereby granted, free of charge, to any person.');
  });
}
