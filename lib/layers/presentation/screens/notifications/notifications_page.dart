import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lume/core/di/di.dart';
import 'package:lume/layers/presentation/screens/notifications/notifications_bloc.dart';
import 'package:lume/layers/presentation/screens/notifications/notifications_body.dart';
import 'package:lume/layers/presentation/screens/notifications/notifications_event.dart';
import 'package:lume/layers/presentation/screens/notifications/notifications_state.dart';
import 'package:lume/layers/presentation/shared/auth_snack_bar.dart';

@RoutePage()
class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          getIt<NotificationsBloc>()..add(const NotificationsStarted()),
      child: const _NotificationsView(),
    );
  }
}

class _NotificationsView extends StatefulWidget {
  const _NotificationsView();

  @override
  State<_NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends State<_NotificationsView>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Picks up a permission changed in the OS settings.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<NotificationsBloc>().add(const NotificationsRefreshed());
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<NotificationsBloc, NotificationsState>(
      listenWhen: (previous, current) =>
          previous.errorMessage != current.errorMessage,
      listener: (context, state) {
        final message = state.errorMessage;
        if (message != null) showAuthSnackBar(context, message);
      },
      child: BlocBuilder<NotificationsBloc, NotificationsState>(
        builder: (context, state) {
          return NotificationsBody(
            state: state,
            onBack: () => context.router.maybePop(),
            onCuriosityToggled: (enabled) {
              context.read<NotificationsBloc>().add(
                NotificationsCuriosityToggled(enabled: enabled),
              );
            },
            onOpenSettingsPressed: () {
              context.read<NotificationsBloc>().add(
                const NotificationsOpenSettingsPressed(),
              );
            },
          );
        },
      ),
    );
  }
}
