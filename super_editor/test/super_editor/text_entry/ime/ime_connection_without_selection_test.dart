import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_test_robots/flutter_test_robots.dart';
import 'package:flutter_test_runners/flutter_test_runners.dart';
import 'package:super_editor/super_editor.dart';
import 'package:super_editor/super_editor_test.dart';

void main() {
  group('IME connection without a document selection >', () {
    testWidgetsOnAllPlatforms('sends an initial editing state when a descendant takes focus', (tester) async {
      final editorFocusNode = FocusNode(debugLabel: 'editor');
      final descendantFocusNode = FocusNode(debugLabel: 'descendant');
      addTearDown(editorFocusNode.dispose);
      addTearDown(descendantFocusNode.dispose);

      final context = await tester
          .createDocument() //
          .withSingleParagraph()
          .withInputSource(TextInputSource.ime)
          // Keep the document unselected when the editor gains focus.
          .withSelectionPolicies(const SuperEditorSelectionPolicies(placeCaretAtEndOfDocumentOnGainFocus: false))
          .withFocusNode(editorFocusNode)
          .withCustomWidgetTreeBuilder(
            (superEditor) => _wrapWithDescendantFocus(superEditor, editorFocusNode, descendantFocusNode),
          )
          .pump();
      expect(context.findEditContext().composer.selection, isNull);

      tester.testTextInput.log.clear();

      // Focus a widget inside the editor's focus subtree, like an inline chip
      // reached with Tab. The editor gains non-primary focus without a selection.
      descendantFocusNode.requestFocus();
      await tester.pumpAndSettle();

      expect(editorFocusNode.hasFocus, isTrue);
      expect(editorFocusNode.hasPrimaryFocus, isFalse);
      _expectInitialEditingStateAfterAttach(tester);
    });

    testWidgetsOnAllPlatforms('sends an initial editing state when the editor takes focus', (tester) async {
      final editorFocusNode = FocusNode(debugLabel: 'editor');
      addTearDown(editorFocusNode.dispose);

      final context = await tester
          .createDocument() //
          .withSingleParagraph()
          .withInputSource(TextInputSource.ime)
          // Keep the document unselected when the editor gains focus.
          .withSelectionPolicies(const SuperEditorSelectionPolicies(placeCaretAtEndOfDocumentOnGainFocus: false))
          .withFocusNode(editorFocusNode)
          .pump();
      expect(context.findEditContext().composer.selection, isNull);

      tester.testTextInput.log.clear();

      editorFocusNode.requestFocus();
      await tester.pumpAndSettle();

      expect(editorFocusNode.hasPrimaryFocus, isTrue);
      _expectInitialEditingStateAfterAttach(tester);
    });

    testWidgetsOnAllPlatforms(
      'hands descendant focus off to document editing',
      (tester) async {
        final editorFocusNode = FocusNode(debugLabel: 'editor');
        final descendantFocusNode = FocusNode(debugLabel: 'descendant');
        addTearDown(editorFocusNode.dispose);
        addTearDown(descendantFocusNode.dispose);
        final document = MutableDocument(
          nodes: [ParagraphNode(id: '1', text: AttributedText('hello world'))],
        );

        final context = await tester
            .createDocument()
            .withCustomContent(document)
            .withInputSource(TextInputSource.ime)
            .withSelectionPolicies(
              const SuperEditorSelectionPolicies(
                placeCaretAtEndOfDocumentOnGainFocus: false,
              ),
            )
            .withFocusNode(editorFocusNode)
            .withCustomWidgetTreeBuilder(
              (superEditor) => _wrapWithDescendantFocus(
                superEditor,
                editorFocusNode,
                descendantFocusNode,
              ),
            )
            .pump();
        descendantFocusNode.requestFocus();
        await tester.pumpAndSettle();
        expect(context.findEditContext().composer.selection, isNull);
        _expectInitialEditingStateAfterAttach(tester);

        tester.testTextInput.log.clear();
        await tester.placeCaretInParagraph('1', 5);
        final states = tester.testTextInput.log
            .where((call) => call.method == 'TextInput.setEditingState')
            .toList();
        expect(
          states,
          isNotEmpty,
          reason: 'the selected document must be serialized to the IME',
        );
        final state = states.last.arguments as Map;
        final serializedText = state['text'] as String;
        final offset = state['selectionExtent'] as int;
        expect(serializedText, contains('hello world'));
        expect(state['selectionBase'], offset);
        expect(serializedText.substring(offset), startsWith(' world'));

        await tester.ime.sendDeltas([
          TextEditingDeltaInsertion(
            oldText: serializedText,
            textInserted: '!',
            insertionOffset: offset,
            selection: TextSelection.collapsed(offset: offset + 1),
            composing: TextRange.empty,
          ),
        ], getter: imeClientGetter);
        expect(tester.takeException(), isNull);
        expect(
          (document.first as ParagraphNode).text.toPlainText(),
          'hello! world',
        );
      },
    );

    testWidgetsOnAllPlatforms('ignores platform deltas and resyncs the IME', (tester) async {
      final editorFocusNode = FocusNode(debugLabel: 'editor');
      final descendantFocusNode = FocusNode(debugLabel: 'descendant');
      addTearDown(editorFocusNode.dispose);
      addTearDown(descendantFocusNode.dispose);

      final context = await tester
          .createDocument() //
          .withSingleParagraph()
          .withInputSource(TextInputSource.ime)
          // Keep the document unselected when the editor gains focus.
          .withSelectionPolicies(const SuperEditorSelectionPolicies(placeCaretAtEndOfDocumentOnGainFocus: false))
          .withFocusNode(editorFocusNode)
          .withCustomWidgetTreeBuilder(
            (superEditor) => _wrapWithDescendantFocus(superEditor, editorFocusNode, descendantFocusNode),
          )
          .pump();
      final paragraph = context.document.first as ParagraphNode;
      final originalText = paragraph.text.toPlainText();

      descendantFocusNode.requestFocus();
      await tester.pumpAndSettle();
      tester.testTextInput.log.clear();

      // The platform reports a selection change and typed text into its empty
      // editing state, although the document has nothing selected to edit.
      await tester.ime.sendDeltas(const [
        TextEditingDeltaNonTextUpdate(
          oldText: '',
          selection: TextSelection.collapsed(offset: 0),
          composing: TextRange.empty,
        ),
        TextEditingDeltaInsertion(
          oldText: '',
          textInserted: 'a',
          insertionOffset: 0,
          selection: TextSelection.collapsed(offset: 1),
          composing: TextRange.empty,
        ),
      ], getter: imeClientGetter);

      expect(tester.takeException(), isNull);
      expect((context.document.first as ParagraphNode).text.toPlainText(), originalText);
      expect(context.findEditContext().composer.selection, isNull);

      final resync = tester.testTextInput.log.where((call) => call.method == 'TextInput.setEditingState').toList();
      expect(resync, isNotEmpty, reason: 'the IME should be reset to the empty editing state');
      expect((resync.last.arguments as Map)['text'], '');
    });
  });
}

Widget _wrapWithDescendantFocus(Widget superEditor, FocusNode editorFocusNode, FocusNode descendantFocusNode) {
  return MaterialApp(
    home: Scaffold(
      body: Column(
        children: [
          Expanded(child: superEditor),
          Focus(
            parentNode: editorFocusNode,
            focusNode: descendantFocusNode,
            child: const SizedBox(width: 10, height: 10),
          ),
        ],
      ),
    ),
  );
}

void _expectInitialEditingStateAfterAttach(WidgetTester tester) {
  final methods = tester.testTextInput.log.map((call) => call.method).toList();
  final attachIndex = methods.lastIndexOf('TextInput.setClient');
  expect(attachIndex, isNot(-1), reason: 'the editor should open an IME connection: $methods');

  // Flutter web reads the previous editing state on the next DOM input or
  // selectionchange event, so a connection must never be left without one.
  final stateIndex = methods.indexOf('TextInput.setEditingState', attachIndex);
  expect(stateIndex, isNot(-1), reason: 'no editing state was sent after attaching: $methods');
  final state = tester.testTextInput.log[stateIndex].arguments as Map;
  expect(state['text'], '');
  expect(state['selectionBase'], 0);
  expect(state['selectionExtent'], 0);
}
