import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/formatting.dart';
import '../../data/service_controller.dart';
import '../../models/service_page.dart';
import '../../widgets/empty_state.dart';
import 'service_request_detail_screen.dart';
import 'service_widgets.dart';

enum _Filter { pending, active, closed }

extension on _Filter {
  String get label => switch (this) {
        _Filter.pending => 'Nuevas',
        _Filter.active => 'En curso',
        _Filter.closed => 'Cerradas',
      };

  bool matches(RequestStatus s) => switch (this) {
        _Filter.pending => s == RequestStatus.pending,
        _Filter.active => !s.isClosed && s != RequestStatus.pending,
        _Filter.closed => s.isClosed,
      };
}

/// Bandeja de solicitudes.
/// - Con [pageId]: solicitudes recibidas por esa página (proveedor).
/// - Sin [pageId]: mis solicitudes como cliente.
class ServiceRequestsScreen extends StatefulWidget {
  final String? pageId;

  const ServiceRequestsScreen({super.key, this.pageId});

  @override
  State<ServiceRequestsScreen> createState() => _ServiceRequestsScreenState();
}

class _ServiceRequestsScreenState extends State<ServiceRequestsScreen> {
  _Filter? _filter;

  bool get asProvider => widget.pageId != null;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ServiceController>();
    final all = asProvider
        ? controller.requestsForPage(widget.pageId!)
        : controller.myRequests();

    // Filtro inicial inteligente: lo que requiere atención primero.
    final filter = _filter ??
        (_Filter.values.firstWhere(
          (f) => all.any((r) => f.matches(r.status)),
          orElse: () => _Filter.pending,
        ));
    final list = all.where((r) => filter.matches(r.status)).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(asProvider ? 'Solicitudes recibidas' : 'Mis solicitudes'),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              children: [
                for (final f in _Filter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                          '${f.label} (${all.where((r) => f.matches(r.status)).length})'),
                      selected: filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? EmptyState(
                    icon: Icons.inbox_outlined,
                    title: 'Nada por aquí',
                    message: asProvider
                        ? 'Cuando alguien solicite uno de tus servicios, aparecerá en esta bandeja.'
                        : 'Cuando pidas un servicio, podrás seguirlo desde aquí.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: list.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, indent: 72),
                    itemBuilder: (context, i) => _RequestTile(
                      request: list[i],
                      asProvider: asProvider,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _RequestTile extends StatelessWidget {
  final ServiceRequest request;
  final bool asProvider;
  const _RequestTile({required this.request, required this.asProvider});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final r = request;
    final total = r.total;
    final counterpart = asProvider ? r.clientName : r.pageName;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: CircleAvatar(
        backgroundColor: r.status.color.withValues(alpha: 0.15),
        child: Icon(r.status.icon, color: r.status.color),
      ),
      title: Text(r.offeringName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$counterpart · ${timeAgo(r.createdAt)}'),
          const SizedBox(height: 4),
          Row(
            children: [
              if (r.fileCount > 0) ...[
                Icon(Icons.attach_file, size: 14, color: scheme.onSurfaceVariant),
                Text('${r.fileCount}',
                    style: TextStyle(
                        fontSize: 12, color: scheme.onSurfaceVariant)),
                const SizedBox(width: 10),
              ],
              if (total != null)
                Text(
                  r.quote != null ? 'Cotizado ${priceLabel(total)}' : 'Est. ${priceLabel(total)}',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: scheme.primary),
                ),
            ],
          ),
        ],
      ),
      trailing: RequestStatusChip(status: r.status, dense: true),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ServiceRequestDetailScreen(requestId: r.id),
        ),
      ),
    );
  }
}
