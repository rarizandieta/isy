import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/service_repository.dart';
import '../../domain/models/service_models.dart';
import '../store/store_ui.dart' show formatPrice;
import 'service_request_detail_view.dart';
import 'service_requests_view_model.dart';
import 'services_ui.dart';

/// Bandeja de solicitudes: recibidas (proveedor) o enviadas por el usuario.
class ServiceRequestsView extends StatelessWidget {
  const ServiceRequestsView.received({super.key, this.pageId}) : received = true;
  const ServiceRequestsView.mine({super.key})
      : received = false,
        pageId = null;

  final bool received;
  final int? pageId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => ServiceRequestsViewModel(
        ctx.read<ServiceRepository>(),
        received: received,
        pageId: pageId,
      ),
      child: const _Screen(),
    );
  }
}

class _Screen extends StatelessWidget {
  const _Screen();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ServiceRequestsViewModel>();
    final items = vm.itemsOf(vm.group);

    return Scaffold(
      appBar: AppBar(title: Text(vm.received ? 'Solicitudes recibidas' : 'Mis solicitudes')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SegmentedButton<RequestGroup>(
              showSelectedIcon: false,
              segments: [
                for (final g in RequestGroup.values)
                  ButtonSegment(value: g, label: Text('${g.label} (${vm.counts.of(g)})')),
              ],
              selected: {vm.group},
              onSelectionChanged: (s) => vm.select(s.first),
            ),
          ),
          Expanded(
            child: vm.loading
                ? const Center(child: CircularProgressIndicator())
                : vm.error != null
                    ? StateMessage(
                        icon: Icons.error_outline,
                        message: vm.error!,
                        actionLabel: 'Reintentar',
                        onAction: vm.reload,
                      )
                    : RefreshIndicator(
                        onRefresh: vm.reload,
                        child: items.isEmpty
                            ? ListView(
                                children: [
                                  SizedBox(
                                    height: 300,
                                    child: StateMessage(
                                      icon: Icons.inbox_outlined,
                                      message: 'No hay solicitudes ${vm.group.label.toLowerCase()}.',
                                    ),
                                  ),
                                ],
                              )
                            : ListView.builder(
                                itemCount: items.length,
                                itemBuilder: (_, i) => _RequestTile(item: items[i], received: vm.received),
                              ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _RequestTile extends StatelessWidget {
  const _RequestTile({required this.item, required this.received});
  final ServiceRequestItem item;
  final bool received;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = statusColor(item.status);
    final parts = <String>[
      received ? (item.clientName ?? 'Cliente') : item.pageName,
      if (item.scheduledAt != null) formatDateTime(item.scheduledAt!),
      if (item.total != null) formatPrice(item.total!),
      if (item.fileCount > 0) '${item.fileCount} archivo${item.fileCount == 1 ? '' : 's'}',
    ];
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.14),
          child: Icon(flowIcon(item.flow), color: color),
        ),
        title: Text(item.offeringName, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(parts.join(' · '), style: TextStyle(color: scheme.onSurfaceVariant)),
        trailing: RequestStatusChip(status: item.status, dense: true),
        onTap: () async {
          final vm = context.read<ServiceRequestsViewModel>();
          await Navigator.push<void>(
            context,
            MaterialPageRoute(builder: (_) => ServiceRequestDetailView(requestId: item.id)),
          );
          await vm.reload();
        },
      ),
    );
  }
}
