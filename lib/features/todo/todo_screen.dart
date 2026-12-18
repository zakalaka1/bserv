import 'package:flutter/material.dart';

import '../../data/todo/todo_repository.dart';
import '../../l10n/app_localizations.dart';

/// Admin-only to-do list reachable from the overflow menu.
///
/// The editor at the top adds a new item, or saves changes to the item whose
/// text was tapped. Items are listed newest first; the checkbox persists on
/// tap, the cross removes the item, and tapping the pane background cancels an
/// edit in progress.
class TodoScreen extends StatefulWidget {
  const TodoScreen({
    super.key,
    required this.repository,
    required this.isLeftHanded,
  });

  final TodoRepository repository;
  final bool isLeftHanded;

  @override
  State<TodoScreen> createState() => _TodoScreenState();
}

class _TodoScreenState extends State<TodoScreen> {
  final _controller = TextEditingController();
  final _busyIds = <String>{};
  // Cached so typing or an in-flight save never resubscribes to Firestore.
  late final Stream<List<TodoItem>> _todos = widget.repository.watchTodos();
  bool _isSaving = false;
  String? _editingId;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _startEdit(TodoItem item) {
    setState(() {
      _editingId = item.id;
      _controller.text = item.text;
      _controller.selection = TextSelection.collapsed(offset: item.text.length);
    });
  }

  void _cancelEdit() {
    if (_editingId == null) return;
    setState(() {
      _editingId = null;
      _controller.clear();
    });
  }

  Future<void> _save() async {
    final localizations = AppLocalizations.of(context)!;
    final text = _controller.text.trim();
    if (text.isEmpty || _isSaving) return;

    final editingId = _editingId;
    setState(() => _isSaving = true);
    try {
      if (editingId == null) {
        await widget.repository.addTodo(text);
      } else {
        await widget.repository.updateTodoText(editingId, text);
      }
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _editingId = null;
        _controller.clear();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showMessage(localizations.todoSaveFailed);
    }
  }

  Future<void> _toggleDone(TodoItem item, bool done) async {
    if (_busyIds.contains(item.id)) return;
    final localizations = AppLocalizations.of(context)!;
    setState(() => _busyIds.add(item.id));
    try {
      await widget.repository.setTodoDone(item.id, done);
    } catch (_) {
      if (mounted) _showMessage(localizations.todoToggleFailed);
    } finally {
      if (mounted) setState(() => _busyIds.remove(item.id));
    }
  }

  Future<void> _remove(TodoItem item) async {
    if (_busyIds.contains(item.id)) return;
    final localizations = AppLocalizations.of(context)!;
    setState(() => _busyIds.add(item.id));
    try {
      await widget.repository.removeTodo(item.id);
      if (mounted && _editingId == item.id) {
        setState(() {
          _editingId = null;
          _controller.clear();
        });
      }
    } catch (_) {
      if (mounted) _showMessage(localizations.todoRemoveFailed);
    } finally {
      if (mounted) setState(() => _busyIds.remove(item.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      // Tapping the pane background drops focus and cancels a pending edit.
      onTap: () {
        FocusScope.of(context).unfocus();
        _cancelEdit();
      },
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildEditor(localizations),
                const SizedBox(height: 12),
                _buildList(localizations),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEditor(AppLocalizations localizations) {
    final colorScheme = Theme.of(context).colorScheme;

    final textField = Expanded(
      child: TextField(
        key: const ValueKey('todo-editor'),
        controller: _controller,
        enabled: !_isSaving,
        maxLength: 100,
        maxLines: 1,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _save(),
        decoration: InputDecoration(
          labelText: localizations.todo,
          hintText: localizations.todoHint,
          border: const OutlineInputBorder(),
          counterText: '',
        ),
      ),
    );

    final saveButton = ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => IconButton.filled(
        key: const ValueKey('todo-save'),
        onPressed: _controller.text.trim().isNotEmpty && !_isSaving
            ? _save
            : null,
        tooltip: localizations.save,
        icon: _isSaving
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.save_outlined),
      ),
    );

    return Card(
      color: colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: widget.isLeftHanded
              ? [saveButton, const SizedBox(width: 8), textField]
              : [textField, const SizedBox(width: 8), saveButton],
        ),
      ),
    );
  }

  Widget _buildList(AppLocalizations localizations) {
    return StreamBuilder<List<TodoItem>>(
      stream: _todos,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              localizations.todoLoadFailed,
              textAlign: TextAlign.center,
            ),
          );
        }

        final items = snapshot.data ?? const <TodoItem>[];
        if (items.isEmpty) {
          return const SizedBox.shrink();
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [for (final item in items) _buildItem(localizations, item)],
        );
      },
    );
  }

  Widget _buildItem(AppLocalizations localizations, TodoItem item) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isBusy = _busyIds.contains(item.id);
    final isEditing = _editingId == item.id;

    final checkbox = Checkbox(
      key: ValueKey('todo-check-${item.id}'),
      value: item.done,
      onChanged: isBusy ? null : (value) => _toggleDone(item, value ?? false),
    );

    final text = Expanded(
      child: InkWell(
        key: ValueKey('todo-text-${item.id}'),
        onTap: () => _startEdit(item),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            item.text,
            style: theme.textTheme.bodyLarge?.copyWith(
              decoration: item.done ? TextDecoration.lineThrough : null,
              color: item.done ? colorScheme.onSurfaceVariant : null,
            ),
          ),
        ),
      ),
    );

    final removeButton = IconButton(
      key: ValueKey('todo-remove-${item.id}'),
      onPressed: isBusy ? null : () => _remove(item),
      tooltip: localizations.todoRemoveTooltip,
      icon: const Icon(Icons.close),
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: isEditing
          ? colorScheme.primaryContainer
          : colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          // The dominant hand gets the checkbox, so it lines up with the
          // Save button above; the cross sits on the far edge.
          children: widget.isLeftHanded
              ? [checkbox, text, removeButton]
              : [removeButton, text, checkbox],
        ),
      ),
    );
  }
}
