import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// One item on the admin's to-do list.
class TodoItem {
  const TodoItem({
    required this.id,
    required this.text,
    required this.done,
    required this.createdAt,
  });

  final String id;
  final String text;
  final bool done;
  final DateTime createdAt;

  factory TodoItem.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    return TodoItem(
      id: document.id,
      text: data['text'] as String? ?? '',
      done: data['done'] as bool? ?? false,
      createdAt:
          (data['createdAt'] as Timestamp?)?.toDate() ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

/// Orders to-dos newest first, which is how the To-do screen lists them.
///
/// Equal `createdAt` values fall back to the document id so the order stays
/// deterministic. Edits and checkbox toggles never touch `createdAt`, so a
/// saved change keeps its place in the list.
List<TodoItem> todosNewestFirst(Iterable<TodoItem> items) {
  final list = items.toList();
  list.sort((a, b) {
    final byDate = b.createdAt.compareTo(a.createdAt);
    if (byDate != 0) return byDate;
    return b.id.compareTo(a.id);
  });
  return list;
}

/// Admin-only to-do list stored one document per item.
abstract interface class TodoRepository {
  /// The items, newest first, live from Firestore.
  Stream<List<TodoItem>> watchTodos();

  /// Adds a new, unchecked item.
  Future<void> addTodo(String text);

  /// Checks or unchecks [id] without touching anything else.
  Future<void> setTodoDone(String id, bool done);

  /// Replaces the text of [id], keeping its place in the list.
  Future<void> updateTodoText(String id, String text);

  /// Deletes [id].
  Future<void> removeTodo(String id);
}

class FirebaseTodoRepository implements TodoRepository {
  FirebaseTodoRepository(this._firestore, this._auth);

  static const _collection = 'todos';
  static const _maxTextLength = 100;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  @override
  Stream<List<TodoItem>> watchTodos() {
    return _firestore
        .collection(_collection)
        .snapshots()
        .map(
          (snapshot) =>
              todosNewestFirst(snapshot.docs.map(TodoItem.fromDocument)),
        );
  }

  @override
  Future<void> addTodo(String text) async {
    final user = _requireSignedIn();
    final trimmed = _validatedText(text);
    await _firestore.collection(_collection).add({
      'text': trimmed,
      'done': false,
      'createdAt': FieldValue.serverTimestamp(),
      'createdBy': user.uid,
    });
  }

  @override
  Future<void> setTodoDone(String id, bool done) async {
    _requireSignedIn();
    await _firestore.collection(_collection).doc(id).update({'done': done});
  }

  @override
  Future<void> updateTodoText(String id, String text) async {
    _requireSignedIn();
    final trimmed = _validatedText(text);
    await _firestore.collection(_collection).doc(id).update({'text': trimmed});
  }

  @override
  Future<void> removeTodo(String id) async {
    _requireSignedIn();
    await _firestore.collection(_collection).doc(id).delete();
  }

  String _validatedText(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(text, 'text', 'Expected a non-empty item.');
    }
    if (trimmed.length > _maxTextLength) {
      throw ArgumentError.value(
        text,
        'text',
        'To-do text exceeds $_maxTextLength characters.',
      );
    }
    return trimmed;
  }

  User _requireSignedIn() {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('A signed-in user is required to manage to-dos.');
    }
    return user;
  }
}
