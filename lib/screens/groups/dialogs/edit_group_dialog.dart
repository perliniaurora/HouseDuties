import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';

class EditGroupDialog extends StatefulWidget {
  final String initialName;
  final String initialLocation;
  final InputDecoration Function({
    required String labelText,
    String? hintText,
  }) fieldDecoration;

  const EditGroupDialog({
    super.key,
    required this.initialName,
    required this.initialLocation,
    required this.fieldDecoration,
  });

  @override
  State<EditGroupDialog> createState() => _EditGroupDialogState();
}

class _EditGroupDialogState extends State<EditGroupDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _locationCtrl;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialName);
    _locationCtrl = TextEditingController(text: widget.initialLocation);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      title: const Text(
        'Edit group',
        style: TextStyle(color: AppTheme.inkDark),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameCtrl,
              autofocus: true,
              textInputAction: TextInputAction.next,
              decoration: widget.fieldDecoration(
                labelText: 'Group name',
                hintText: 'e.g. Milan Apartment',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _locationCtrl,
              textInputAction: TextInputAction.done,
              decoration: widget.fieldDecoration(
                labelText: 'Location',
                hintText: 'e.g. Milan',
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Enter a location'
                  : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.sageAccent,
          ),
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.of(context).pop((
              name: _nameCtrl.text.trim(),
              location: _locationCtrl.text.trim(),
            ));
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
