import 'package:bserv/data/todo/todo_repository.dart';
import 'package:flutter_test/flutter_test.dart';

TodoItem _item(String id, DateTime createdAt) =>
    TodoItem(id: id, text: id, done: false, createdAt: createdAt);

void main() {
  group('todosNewestFirst', () {
    test('orders newest first with a stable id tie-break', () {
      final items = [
        _item('b', DateTime(2026, 1, 1)),
        _item('a', DateTime(2026, 1, 3)),
        _item('c', DateTime(2026, 1, 2)),
        _item('d', DateTime(2026, 1, 3)),
      ];

      expect(todosNewestFirst(items).map((item) => item.id), [
        'd',
        'a',
        'c',
        'b',
      ]);
    });

    test('returns an empty list unchanged', () {
      expect(todosNewestFirst(const []), isEmpty);
    });

    test('leaves a single item in place', () {
      final only = _item('only', DateTime(2026, 1, 1));
      expect(todosNewestFirst([only]).single.id, 'only');
    });
  });
}
