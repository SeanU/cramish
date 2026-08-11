// test serialization / deserialization of types

import 'dart:convert';
import 'dart:io';

import 'package:srs/srs.dart';
import 'package:test/test.dart';

Map<String, dynamic> loadTestFile(String name) {
  final relativePath = 'test/data/$name.json';
  final file = File.fromUri(Uri.base.resolve(relativePath));
  final jsonString = file.readAsStringSync();
  return jsonDecode(jsonString) as Map<String, dynamic>;
}

void main() {
  late Map<String, dynamic> emptyDeckData;
  late Map<String, dynamic> simpleDeckData;

  setUpAll(() {
    emptyDeckData = loadTestFile('empty_deck');
    simpleDeckData = loadTestFile('simple_deck');
  });

  test('deserialize empty_deck.json', () {
    final emptyDeck = Deck.fromJson(emptyDeckData);

    expect(emptyDeck.noteTypes, isEmpty);
    expect(emptyDeck.cardTypes, isEmpty);
    expect(emptyDeck.notes, isEmpty);
    expect(emptyDeck.cards, isEmpty);
  });

  test('deserialize simple_deck.json', () {
    final simpleDeck = Deck.fromJson(simpleDeckData);

    expect(
      simpleDeck.toJson(),
      equals(
        Deck(
          noteTypes: [
            NoteType(name: 'basicNote', fields: ['front', 'back']),
          ],
          cardTypes: [
            CardType(
              name: 'basicCard',
              noteType: 'basicNote',
              front: CardTemplate(root: FieldDisplay(fieldName: 'front')),
              back: CardTemplate(root: FieldDisplay(fieldName: 'back')),
            ),
          ],
          notes: [
            Note(
              id: 1,
              type: 'basicNote',
              values: {'front': "front text", 'back': 'back text'},
            ),
          ],
          cards: [Card(cardType: 'basicCard', noteId: 1)],
        ).toJson(),
      ),
    );
  });
}
