import 'package:flutter_test/flutter_test.dart';
import 'package:super_editor/super_editor.dart';

/// Markdown only opens emphasis when the delimiter is followed by a
/// non-space character, and only closes it when the delimiter is preceded by
/// one. A styled run whose first or last character is whitespace must
/// therefore be serialized with the markers moved inside that whitespace, or
/// the markers come back as literal asterisks after a save and reload.
void main() {
  group('Markdown emphasis with edge whitespace', () {
    for (final c in _cases) {
      test(c.name, () {
        final markdown = serializeDocumentToMarkdown(
          MutableDocument(nodes: [ParagraphNode(id: '1', text: c.text())]),
        );
        expect(markdown, c.markdown);

        // Reload: the styled characters stay styled, the edge whitespace is
        // plain, and no delimiter leaks into the text.
        final reloaded = deserializeMarkdownToDocument(markdown);
        final text = (reloaded.first as ParagraphNode).text;
        expect(text.toPlainText(), c.plain);
        for (var i = 0; i < c.plain.length; i++) {
          for (final attribution in c.attributions) {
            expect(
              text.hasAttributionAt(i, attribution: attribution),
              c.styled.contains(i),
              reason: '$attribution at $i ("${c.plain[i]}") in "${c.plain}"',
            );
          }
        }
      });
    }
  });
}

class _Case {
  const _Case(this.name, this.plain, this.attributions, this.start, this.end, this.markdown, this.styled);

  final String name;
  final String plain;
  final List<Attribution> attributions;

  /// The styled run as typed, inclusive offsets.
  final int start;
  final int end;

  final String markdown;

  /// Offsets that carry [attributions] after reload.
  final Set<int> styled;

  AttributedText text() => AttributedText(
        plain,
        AttributedSpans(attributions: [
          for (final a in attributions) ...[
            SpanMarker(attribution: a, offset: start, markerType: SpanMarkerType.start),
            SpanMarker(attribution: a, offset: end, markerType: SpanMarkerType.end),
          ],
        ]),
      );
}

Set<int> _range(int start, int end) => {for (var i = start; i <= end; i++) i};

final _cases = [
  // The #510 report: Ctrl+B, then a space, then "Bold".
  _Case('bold with a leading space', 'Plain and more. Bold', [boldAttribution], 15, 19, 'Plain and more. **Bold**',
      _range(16, 19)),
  _Case('bold with a trailing space', 'Bold and more', [boldAttribution], 0, 4, '**Bold** and more', _range(0, 3)),
  _Case('bold with spaces on both edges', 'a Both b', [boldAttribution], 1, 6, 'a **Both** b', _range(2, 5)),
  _Case('italics with a leading space', 'Plain and more. Italic', [italicsAttribution], 15, 21,
      'Plain and more. *Italic*', _range(16, 21)),
  _Case('italics with a trailing space', 'Italic and more', [italicsAttribution], 0, 6, '*Italic* and more',
      _range(0, 5)),
  _Case('bold and italics with a leading space', 'x Both', [boldAttribution, italicsAttribution], 1, 5,
      'x ***Both***', _range(2, 5)),
  _Case('bold run that is only spaces', 'A   B', [boldAttribution], 1, 3, 'A   B', {}),
  _Case('italics run that is only spaces', 'A   B', [italicsAttribution], 1, 3, 'A   B', {}),
];
