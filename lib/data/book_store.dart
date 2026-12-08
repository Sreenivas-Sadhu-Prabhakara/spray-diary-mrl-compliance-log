import 'package:flutter/foundation.dart';

import '../domain/model.dart';
import 'book_repository.dart';

/// Holds the diary the app is showing and writes every change straight to the
/// device. All arithmetic and every rule live in `lib/domain`; this class
/// only hands out ids and decides when to save.
class BookStore extends ChangeNotifier {
  BookStore(this._repository, [Book initial = Book.empty]) : _book = initial;

  final BookRepository _repository;
  Book _book;
  Book get book => _book;

  bool get isPersistent => _repository.isPersistent;

  /// Set when the last write could not be stored.
  String? _saveError;
  String? get saveError => _saveError;

  int _sequence = 0;

  String newId(String prefix) {
    _sequence++;
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    return '$prefix-$stamp-$_sequence';
  }

  /// Applies [change]; returns the refusal message, or null when it was done.
  Future<String?> apply(Book Function(Book) change) async {
    final Book next;
    try {
      next = change(_book);
    } on DiaryException catch (e) {
      return e.message;
    }
    _book = next;
    notifyListeners();
    final ok = await _repository.save(next);
    final error = ok ? null : 'This device would not store the last change.';
    if (error != _saveError) {
      _saveError = error;
      notifyListeners();
    }
    return null;
  }

  Future<void> deleteEverything() async {
    await _repository.clear();
    _book = Book.empty;
    notifyListeners();
  }
}
