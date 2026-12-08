import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../models/watchlist.dart';
import '../../../state/watchlist_controller.dart';

Future<void> showCreateWatchlistDialog(
  BuildContext context,
  WatchlistController controller,
) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _WatchlistNameDialog(
      title: 'Create Watchlist',
      confirmLabel: 'Create',
      validate: (name) => controller.validateName(name),
      onSubmit: (name) => controller.createWatchlist(name),
    ),
  );
}

Future<void> showRenameWatchlistDialog(
  BuildContext context,
  WatchlistController controller,
  Watchlist watchlist,
) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _WatchlistNameDialog(
      title: 'Rename Watchlist',
      confirmLabel: 'Save',
      initialName: watchlist.name,
      validate: (name) => controller.validateName(
        name,
        excludingId: watchlist.id,
      ),
      onSubmit: (name) => controller.renameWatchlist(watchlist.id, name),
    ),
  );
}

Future<void> showDeleteWatchlistDialog(
  BuildContext context,
  WatchlistController controller,
  Watchlist watchlist,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      return AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Delete Watchlist'),
        content: Text(
          'Delete "${watchlist.name}"? '
          '${watchlist.symbols.isEmpty ? 'This watchlist is empty.' : 'It contains ${watchlist.symbols.length} stock(s).'}',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.loss),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      );
    },
  );
  if (confirmed == true) {
    controller.deleteWatchlist(watchlist.id);
  }
}

class _WatchlistNameDialog extends StatefulWidget {
  const _WatchlistNameDialog({
    required this.title,
    required this.confirmLabel,
    required this.validate,
    required this.onSubmit,
    this.initialName = '',
  });

  final String title;
  final String confirmLabel;
  final String? Function(String) validate;
  final void Function(String) onSubmit;
  final String initialName;

  @override
  State<_WatchlistNameDialog> createState() => _WatchlistNameDialogState();
}

class _WatchlistNameDialogState extends State<_WatchlistNameDialog> {
  late final TextEditingController _textController;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _textController.text;
    final error = widget.validate(text);
    if (error != null) {
      setState(() => _errorText = error);
      return;
    }
    widget.onSubmit(text);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(widget.title),
      content: TextField(
        controller: _textController,
        autofocus: true,
        maxLength: 24,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        onChanged: (_) {
          if (_errorText != null) {
            setState(() => _errorText = null);
          }
        },
        decoration: InputDecoration(
          labelText: 'Watchlist name',
          hintText: 'e.g. IT Leaders',
          errorText: _errorText,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
