import 'package:json_annotation/json_annotation.dart';

part 'types.g.dart';

@JsonSerializable(checked: true)
final class NoteType {
  final String name;
  final List<String> fields;

  NoteType({required this.name, required this.fields});

  factory NoteType.fromJson(Map<String, dynamic> json) =>
      _$NoteTypeFromJson(json);

  Map<String, dynamic> toJson() => _$NoteTypeToJson(this);
}

@JsonSerializable(checked: true)
final class Note {
  final int id;
  final String type;
  final Map<String, String> values;

  Note({required this.id, required this.type, required this.values});

  factory Note.fromJson(Map<String, dynamic> json) => _$NoteFromJson(json);

  Map<String, dynamic> toJson() => _$NoteToJson(this);
}

sealed class Control {
  final String type;

  Control(this.type);

  factory Control.fromJson(Map<String, dynamic> json) {
    throw Exception("Control is abstract and cannot be directly instantiated.");
  }

  Map<String, dynamic> toJson() {
    throw Exception("Control is abstract. How did you get here?");
  }
}

@JsonSerializable(checked: true)
final class StackPanel extends Control {
  @JsonKey(fromJson: _controlListFromJson, toJson: _controlListToJson)
  final List<Control> children;

  StackPanel({required this.children}) : super('StackPanel');

  factory StackPanel.fromJson(Map<String, dynamic> json) =>
      _$StackPanelFromJson(json);

  @override
  Map<String, dynamic> toJson() => _$StackPanelToJson(this);
}

List<Control> _controlListFromJson(List<dynamic> json) {
  return json.cast<Map<String, dynamic>>().map(_controlFromJson).toList();
}

Control _controlFromJson(Map<String, dynamic> json) {
  final type = json['type'] as String?;
  switch (type) {
    case 'TextDisplay':
      return TextDisplay.fromJson(json);
    case 'FieldDisplay':
      return FieldDisplay.fromJson(json);
    case 'StackPanel':
      return StackPanel.fromJson(json);
    case 'Control':
      throw Exception("'Control' type is abstract and cannot be instantiated.");
    default:
      throw Exception('Unknown control type: $type');
  }
}

List<Map<String, dynamic>> _controlListToJson(List<Control> controls) {
  return controls.map(_controlToJson).toList();
}

Map<String, dynamic> _controlToJson(Control control) {
  if (control is TextDisplay) {
    return control.toJson();
  } else if (control is FieldDisplay) {
    return control.toJson();
  } else if (control is StackPanel) {
    return control.toJson();
  } else {
    throw Exception('Unknown control type: ${control.runtimeType}');
  }
}

@JsonSerializable(checked: true)
final class TextDisplay extends Control {
  final String text;

  TextDisplay({required this.text}) : super('TextDisplay');

  factory TextDisplay.fromJson(Map<String, dynamic> json) =>
      _$TextDisplayFromJson(json);

  @override
  Map<String, dynamic> toJson() => _$TextDisplayToJson(this);
}

@JsonSerializable(checked: true)
final class FieldDisplay extends Control {
  final String fieldName;

  FieldDisplay({required this.fieldName}) : super('FieldDisplay');

  factory FieldDisplay.fromJson(Map<String, dynamic> json) =>
      _$FieldDisplayFromJson(json);

  @override
  Map<String, dynamic> toJson() => _$FieldDisplayToJson(this);
}

@JsonSerializable(checked: true, explicitToJson: true)
final class CardTemplate {
  @JsonKey(fromJson: _controlFromJson, toJson: _controlToJson)
  final Control root;

  CardTemplate({required this.root});

  factory CardTemplate.fromJson(Map<String, dynamic> json) =>
      _$CardTemplateFromJson(json);

  Map<String, dynamic> toJson() => _$CardTemplateToJson(this);
}

@JsonSerializable(checked: true, explicitToJson: true)
final class CardType {
  final String name;
  final String noteType;
  final CardTemplate front;
  final CardTemplate back;

  CardType({
    required this.name,
    required this.noteType,
    required this.front,
    required this.back,
  });

  factory CardType.fromJson(Map<String, dynamic> json) =>
      _$CardTypeFromJson(json);

  Map<String, dynamic> toJson() => _$CardTypeToJson(this);
}

@JsonSerializable(checked: true)
final class Card {
  final String cardType;
  final int noteId;

  Card({required this.cardType, required this.noteId});

  factory Card.fromJson(Map<String, dynamic> json) => _$CardFromJson(json);

  Map<String, dynamic> toJson() => _$CardToJson(this);
}

@JsonSerializable(checked: true, explicitToJson: true)
final class Deck {
  final List<NoteType> noteTypes;
  final List<CardType> cardTypes;
  final List<Note> notes;
  final List<Card> cards;

  Deck({
    required this.noteTypes,
    required this.cardTypes,
    required this.notes,
    required this.cards,
  });

  factory Deck.fromJson(Map<String, dynamic> json) => _$DeckFromJson(json);

  Map<String, dynamic> toJson() => _$DeckToJson(this);
}
