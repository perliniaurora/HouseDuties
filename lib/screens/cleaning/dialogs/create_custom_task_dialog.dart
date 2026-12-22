import 'package:flutter/material.dart';

class CustomCleaningTaskInput {
  final String roomName;
  final String taskName;
  final bool createRoom;

  const CustomCleaningTaskInput({
    required this.roomName,
    required this.taskName,
    required this.createRoom,
  });
}

class CreateCustomTaskDialog extends StatefulWidget {
  final List<String> rooms;

  const CreateCustomTaskDialog({super.key, required this.rooms});

  @override
  State<CreateCustomTaskDialog> createState() => _CreateCustomTaskDialogState();
}

class _CreateCustomTaskDialogState extends State<CreateCustomTaskDialog> {
  final _form = GlobalKey<FormState>();
  final _roomController = TextEditingController();
  final _taskController = TextEditingController();
  late int _selection;

  @override
  void initState() {
    super.initState();
    _selection = widget.rooms.isEmpty ? -1 : 0;
  }

  @override
  void dispose() {
    _roomController.dispose();
    _taskController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final newRoom = _selection == -1;
    Navigator.of(context).pop(
      CustomCleaningTaskInput(
        roomName: newRoom
            ? _roomController.text.trim()
            : widget.rooms[_selection],
        taskName: _taskController.text.trim(),
        createRoom: newRoom,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      backgroundColor: theme.cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      scrollable: true,
      title: const Text('Create custom task'),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.rooms.isNotEmpty) ...[
              DropdownButtonFormField<int>(
                initialValue: _selection,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Room'),
                items: [
                  for (var index = 0; index < widget.rooms.length; index++)
                    DropdownMenuItem(
                      value: index,
                      child: Text(
                        widget.rooms[index],
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  const DropdownMenuItem(
                    value: -1,
                    child: Text('Create a new room'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _selection = value);
                },
              ),
              const SizedBox(height: 12),
            ],
            if (_selection == -1) ...[
              TextFormField(
                controller: _roomController,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Room name',
                  hintText: 'e.g. Bedroom',
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a room name.'
                    : null,
              ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _taskController,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Task name',
                hintText: 'e.g. Vacuum the floor',
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter a task name.'
                  : null,
              onFieldSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Add task')),
      ],
    );
  }
}
