import 'package:flutter/material.dart';
import '../../state/ui_state.dart';

class StateView<T> extends StatelessWidget {
  final UiState<T> state;
  final Widget Function(T data) builder;
  final VoidCallback onRetry;
  final bool Function(T data)? isEmpty;
  final String emptyText;

  const StateView({
    super.key,
    required this.state,
    required this.builder,
    required this.onRetry,
    this.isEmpty,
    this.emptyText = 'Belum ada data.',
  });

  String _formatJam(DateTime? dt) {
    if (dt == null) return '-';
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    return switch (state) {
      Idle() || Loading(previous: null) => const Center(
          child: CircularProgressIndicator(),
        ),
      Loading(:final previous?) => Stack(
          children: [
            builder(previous),
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(),
            ),
          ],
        ),
      Failure(:final message, previous: null) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.red),
                const SizedBox(height: 12),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: onRetry,
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          ),
        ),
      Failure(:final message, :final previous?) => Column(
          children: [
            MaterialBanner(
              content: Text(message),
              actions: [
                TextButton(
                  onPressed: onRetry,
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
            Expanded(child: builder(previous)),
          ],
        ),
      Success(:final data, :final fromCache, :final savedAt) => Column(
          children: [
            if (fromCache)
              MaterialBanner(
                backgroundColor: Colors.amber.shade100,
                leading: const Icon(Icons.cloud_off, color: Colors.orange),
                content: Text(
                  'Mode offline: menampilkan data tersimpan pukul ${_formatJam(savedAt)}',
                ),
                actions: [
                  TextButton(
                    onPressed: onRetry,
                    child: const Text('Muat ulang'),
                  ),
                ],
              ),
            Expanded(
              child: (isEmpty?.call(data) ?? false)
                  ? Center(child: Text(emptyText))
                  : builder(data),
            ),
          ],
        ),
    };
  }
}