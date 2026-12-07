import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_test_robots/flutter_test_robots.dart';
import 'package:super_editor/super_editor.dart';
import 'package:super_editor/super_editor_test.dart';
import 'package:super_editor/super_test.dart';

void main() {
  const expectedOffset = int.fromEnvironment('EXPECTED_OFFSET');
  testGoldensOnMac('Option–Left after the first word past a soft break', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester
        .createDocument()
        .withCustomContent(
          MutableDocument(
            nodes: [
              ParagraphNode(
                id: '1',
                text: AttributedText('The cow jumped\nover the moon'),
              ),
            ],
          ),
        )
        .withCaretStyle(
          caretStyle: const CaretStyle(color: Color(0xff004dda), width: 3),
        )
        .useStylesheet(
          defaultStylesheet.copyWith(
            addRulesAfter: [
              StyleRule(
                BlockSelector.all,
                (doc, node) => {
                  Styles.textStyle: const TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: 21,
                    color: Colors.black,
                  ),
                },
              ),
            ],
          ),
        )
        .pump();
    await tester.placeCaretInParagraph('1', 19);
    final initial = SuperEditorInspector.findDocumentSelection();
    expect((initial?.extent.nodePosition as TextNodePosition?)?.offset, 19);
    await tester.pressAltLeftArrow();
    await tester.pump();
    final selection = SuperEditorInspector.findDocumentSelection()!;
    expect(
      (selection.extent.nodePosition as TextNodePosition).offset,
      expectedOffset,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('captures/offset-$expectedOffset.png'),
    );
  }, windowSize: const Size(340, 200));
}
