import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'kitchen.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(kitchenProvider).value;
    final kitchen = state?.kitchen;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (kitchen != null) ...[
          if (state!.offline) const _Notice('You are offline. Showing the last saved details.'),
          _KitchenCard(kitchen),
        ] else if (state == null)
          const Padding(
            padding: EdgeInsets.all(48),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (state.offline)
          const _Notice('Could not reach the kitchen. Trying again…')
        else
          const _Notice('Test version. This app is not connected to a kitchen yet.'),
      ],
    );
  }
}

class _KitchenCard extends StatelessWidget {
  const _KitchenCard(this.kitchen);

  final Kitchen kitchen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final open = kitchen.isOpen;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Text(kitchen.name, style: theme.textTheme.headlineMedium),
            if (kitchen.tagline.isNotEmpty) Text(kitchen.tagline, style: theme.textTheme.bodyLarge),
            Chip(
              avatar: Icon(open ? Icons.check_circle : Icons.schedule),
              label: Text(open ? 'Open now' : 'Closed now'),
              backgroundColor: open ? colors.primaryContainer : colors.surfaceContainerHighest,
            ),
            if (!open && kitchen.closedMessage.isNotEmpty) Text(kitchen.closedMessage),
          ],
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Card(
      child: ListTile(leading: const Icon(Icons.info_outline), title: Text(message)),
    ),
  );
}
