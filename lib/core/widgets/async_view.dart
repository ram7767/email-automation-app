import 'package:email_automation/core/theme/tokens.dart';
import 'package:email_automation/core/widgets/app_empty_state.dart';
import 'package:email_automation/core/widgets/app_error_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    required this.value,
    required this.data,
    this.emptyWhen,
    this.empty,
    this.loading,
    this.error,
    this.onRetry,
    super.key,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final bool Function(T data)? emptyWhen;
  final Widget Function()? empty;
  final Widget Function()? loading;
  final Widget Function(Object error, StackTrace? stack)? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: AppMotion.mid,
      child: value.when(
        loading: () => loading?.call() ?? const _DefaultLoading(),
        error: (e, st) =>
            error?.call(e, st) ??
            AppErrorState(message: e.toString(), onRetry: onRetry),
        data: (d) {
          if (emptyWhen != null && emptyWhen!(d)) {
            return empty?.call() ??
                const AppEmptyState(
                  title: 'Nothing here yet',
                  message: 'Add your first item to get started.',
                );
          }
          return data(d);
        },
      ),
    );
  }
}

class _DefaultLoading extends StatelessWidget {
  const _DefaultLoading();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpace.x4),
      itemCount: 4,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpace.x3),
      itemBuilder: (_, __) => const _SkeletonRow(),
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Container(
      height: 64,
      decoration: BoxDecoration(
        color: c,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
    );
  }
}
