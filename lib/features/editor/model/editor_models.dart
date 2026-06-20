import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

/// Severity of an item, with underline style and weight for the score.
enum Severity {
  error('Error', 7, TextDecorationStyle.solid),
  warning('Warning', 4, TextDecorationStyle.wavy),
  suggestion('Suggestion', 2, TextDecorationStyle.dotted);

  const Severity(this.label, this.penalty, this.underlineStyle);

  final String label;
  final int penalty;
  final TextDecorationStyle underlineStyle;
}

/// Category of an item, with underline/label color.
enum SuggestionCategory {
  grammar('Grammar', Color(0xFFC1473B)),
  variety('Synonyms', Color(0xFF8A4FD1)),
  advice('Advice', Color(0xFF2F76C0));

  const SuggestionCategory(this.label, this.color);

  final String label;
  final Color color;
}

/// Editor modes. The granular ones (with [category]) produce discrete
/// accept/reject items; the block ones (category null) produce text.
enum EditorMode {
  grammar('Grammar and syntax', SuggestionCategory.grammar),
  synonyms('Synonyms and repetitions', SuggestionCategory.variety),
  advice('Advice', SuggestionCategory.advice),
  summary('Summary', null),
  freeform('Free prompt', null),
  translate('Translate', null);

  const EditorMode(this.label, this.category);

  final String label;
  final SuggestionCategory? category;

  /// True if the mode works on discrete items (underlines, accept/reject).
  bool get isGranular => category != null;
}

/// State of a user's decision on an item.
enum SuggestionStatus { open, accepted, rejected }

/// A discrete correction/advice item (the unit on which you accept/reject).
/// The positions are NOT here: they are re-localized in the text (see
/// `SuggestionLocalizer`), because the model's offsets are unreliable.
class Suggestion extends Equatable {
  const Suggestion({
    required this.id,
    required this.category,
    required this.severity,
    required this.original,
    required this.replacement,
    required this.explanation,
    this.status = SuggestionStatus.open,
  });

  final String id;
  final SuggestionCategory category;
  final Severity severity;

  /// Original string to locate in the text.
  final String original;

  /// Proposed replacement text (may coincide with [original] for advice that
  /// is not a pointwise correction).
  final String replacement;

  final String explanation;
  final SuggestionStatus status;

  bool get hasReplacement => replacement.isNotEmpty && replacement != original;

  Suggestion copyWith({SuggestionStatus? status}) {
    return Suggestion(
      id: id,
      category: category,
      severity: severity,
      original: original,
      replacement: replacement,
      explanation: explanation,
      status: status ?? this.status,
    );
  }

  @override
  List<Object?> get props => [
    id,
    category,
    severity,
    original,
    replacement,
    explanation,
    status,
  ];
}

/// An item anchored to a span [start, end) of the current text.
class LocatedSuggestion extends Equatable {
  const LocatedSuggestion({
    required this.suggestion,
    required this.start,
    required this.end,
  });

  final Suggestion suggestion;
  final int start;
  final int end;

  @override
  List<Object?> get props => [suggestion, start, end];
}
