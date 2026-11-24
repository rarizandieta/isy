import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/formatting.dart';
import '../../data/chat_controller.dart';
import '../../data/service_controller.dart';
import '../../data/session_controller.dart';
import '../../models/service_page.dart';
import '../chat/chat_screen.dart';
import 'service_widgets.dart';

/// Detalle de una solicitud: respuestas, archivos, línea de tiempo y acciones
/// según el rol (proveedor o cliente) y el estado.
class ServiceRequestDetailScreen extends StatelessWidget {
  final String requestId;

  const ServiceRequestDetailScreen({super.key, required this.requestId});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ServiceController>();
    final session = context.watch<SessionController>();
    final r = controller.requestById(requestId);

    if (r == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Esta solicitud ya no existe.')),
      );
    }

    final page = controller.pageById(r.pageId);
    final isProvider = page != null &&
        session.profiles.any((p) => p.id == page.providerProfileId);
    final scheme = Theme.of(context).colorScheme;
    final canSimulate = r.clientIsMe &&
        !r.status.isClosed &&
        r.status != RequestStatus.quoted;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Solicitud'),
        actions: [
          if (canSimulate)
            PopupMenuButton<String>(
              tooltip: 'Más opciones',
              onSelected: (_) => controller.simulateProviderStep(r.id),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'simulate',
                  child: Text('Simular respuesta del proveedor (demo)'),
                ),
              ],
            ),
        ],
      ),
      bottomNavigationBar: _ActionsBar(
        request: r,
        page: page,
        isProvider: isProvider,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(r.offeringName,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800)),
              ),
              RequestStatusChip(status: r.status),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            isProvider
                ? 'Cliente: ${r.clientName} · ${timeAgo(r.createdAt)}'
                : '${r.pageName} · ${timeAgo(r.createdAt)}',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          _SummaryCard(request: r, accent: page?.accent ?? scheme.primary),
          const SizedBox(height: 20),
          const SectionLabel('Respuestas del formulario'),
          if (r.answers.isEmpty && r.note.isEmpty)
            Text('El cliente no agregó información adicional.',
                style: TextStyle(color: scheme.onSurfaceVariant)),
          for (final a in r.answers) _AnswerTile(answer: a),
          if (r.note.isNotEmpty)
            _AnswerTile(
              answer: RequestAnswer(
                  label: 'Notas', type: FieldType.longText, value: r.note),
            ),
          const SizedBox(height: 20),
          const SectionLabel('Línea de tiempo'),
          _Timeline(events: r.history),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final ServiceRequest request;
  final Color accent;
  const _SummaryCard({required this.request, required this.accent});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final r = request;
    String? when;
    if (r.scheduledAt != null) {
      final d = r.scheduledAt!;
      final hh = TimeOfDay(hour: d.hour, minute: d.minute).format(context);
      when =
          '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} · $hh';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InfoRow(icon: r.flow.icon, text: r.flow.label),
          if (r.mode != null) InfoRow(icon: r.mode!.icon, text: r.mode!.label),
          if (when != null) InfoRow(icon: Icons.event_outlined, text: when),
          if (r.fileCount > 0)
            InfoRow(
                icon: Icons.attach_file,
                text: '${r.fileCount} archivo${r.fileCount == 1 ? '' : 's'} adjunto${r.fileCount == 1 ? '' : 's'}'),
          const Divider(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(r.quote != null ? 'Cotización' : 'Estimado',
                  style: TextStyle(color: scheme.onSurfaceVariant)),
              Text(
                r.total == null
                    ? 'Pendiente de cotizar'
                    : priceLabel(r.total),
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w800, color: accent),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AnswerTile extends StatelessWidget {
  final RequestAnswer answer;
  const _AnswerTile({required this.answer});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(answer.type.icon, size: 15, color: scheme.onSurfaceVariant),
              const SizedBox(width: 6),
              Text(answer.label,
                  style: TextStyle(
                      fontSize: 12.5, color: scheme.onSurfaceVariant)),
            ],
          ),
          const SizedBox(height: 4),
          if (answer.files.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in answer.files)
                  FileChip(name: f, isPhoto: answer.type == FieldType.photo),
              ],
            )
          else
            Text(answer.value, style: const TextStyle(fontSize: 15)),
        ],
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  final List<StatusEvent> events;
  const _Timeline({required this.events});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        for (var i = 0; i < events.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 28,
                  child: Column(
                    children: [
                      Icon(events[i].status.icon,
                          size: 20, color: events[i].status.color),
                      if (i < events.length - 1)
                        Expanded(
                          child: Container(
                            width: 2,
                            margin: const EdgeInsets.symmetric(vertical: 2),
                            color: scheme.outlineVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(events[i].status.label,
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(timeAgo(events[i].at),
                            style: TextStyle(
                                fontSize: 12, color: scheme.onSurfaceVariant)),
                        if (events[i].note != null && events[i].note!.isNotEmpty)
                          Text(events[i].note!,
                              style: const TextStyle(fontSize: 13)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ActionsBar extends StatelessWidget {
  final ServiceRequest request;
  final ServicePage? page;
  final bool isProvider;
  const _ActionsBar(
      {required this.request, required this.page, required this.isProvider});

  @override
  Widget build(BuildContext context) {
    final controller = context.read<ServiceController>();
    final scheme = Theme.of(context).colorScheme;
    final r = request;
    final accent = page?.accent ?? scheme.primary;

    final buttons = <Widget>[];
    String? info;

    if (isProvider) {
      switch (r.status) {
        case RequestStatus.pending:
          if (r.flow == ServiceFlow.quote) {
            buttons.add(FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: accent),
              onPressed: () async {
                final amount = await _askAmount(context, r.estimate);
                if (amount != null) {
                  controller.setStatus(r.id, RequestStatus.quoted,
                      quote: amount, note: 'Cotización enviada');
                }
              },
              icon: const Icon(Icons.request_quote_outlined),
              label: const Text('Enviar cotización'),
            ));
          } else {
            buttons.add(FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: accent),
              onPressed: () => controller.setStatus(
                  r.id, RequestStatus.accepted,
                  note: 'Solicitud aceptada'),
              icon: const Icon(Icons.check),
              label: Text(r.flow == ServiceFlow.booking
                  ? 'Confirmar cita'
                  : 'Aceptar pedido'),
            ));
          }
          buttons.add(OutlinedButton.icon(
            onPressed: () async {
              final reason = await _askReason(context);
              if (reason != null) {
                controller.setStatus(r.id, RequestStatus.rejected,
                    note: reason.isEmpty ? null : reason);
              }
            },
            icon: const Icon(Icons.block),
            label: const Text('Rechazar'),
          ));
        case RequestStatus.quoted:
          info = 'Esperando que el cliente acepte tu cotización.';
        case RequestStatus.accepted:
          buttons.add(FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: accent),
            onPressed: () => controller.setStatus(r.id, RequestStatus.inProgress),
            icon: const Icon(Icons.play_arrow),
            label: const Text('Iniciar trabajo'),
          ));
        case RequestStatus.inProgress:
          buttons.add(FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: accent),
            onPressed: () => controller.setStatus(r.id, RequestStatus.ready,
                note: 'Todo listo'),
            icon: const Icon(Icons.inventory_2_outlined),
            label: const Text('Marcar como lista'),
          ));
        case RequestStatus.ready:
          buttons.add(FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: accent),
            onPressed: () =>
                controller.setStatus(r.id, RequestStatus.completed),
            icon: const Icon(Icons.check_circle_outline),
            label: const Text('Marcar como completada'),
          ));
        case RequestStatus.completed:
        case RequestStatus.rejected:
        case RequestStatus.cancelled:
          info = 'Esta solicitud está cerrada.';
      }
    } else if (r.clientIsMe) {
      if (r.status == RequestStatus.quoted) {
        buttons.add(FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: accent),
          onPressed: () => controller.setStatus(r.id, RequestStatus.accepted,
              note: 'Cotización aceptada'),
          icon: const Icon(Icons.thumb_up_alt_outlined),
          label: Text('Aceptar cotización · ${priceLabel(r.quote)}'),
        ));
      }
      if (!r.status.isClosed) {
        buttons.add(OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: scheme.error),
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Cancelar solicitud'),
                content: const Text('¿Seguro que quieres cancelar esta solicitud?'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Volver')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Cancelar solicitud')),
                ],
              ),
            );
            if (ok == true) {
              controller.setStatus(r.id, RequestStatus.cancelled,
                  note: 'Cancelada por el cliente');
            }
          },
          icon: const Icon(Icons.cancel_outlined),
          label: const Text('Cancelar solicitud'),
        ));
      } else {
        info = 'Esta solicitud está cerrada.';
      }
      if (page != null) {
        buttons.add(TextButton.icon(
          onPressed: () {
            final conv = context
                .read<ChatController>()
                .ensureConversationWithStore(providerProfileOf(page!));
            Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ChatScreen(conversationId: conv.id),
              ),
            );
          },
          icon: const Icon(Icons.chat_bubble_outline),
          label: const Text('Contactar al proveedor'),
        ));
      }
    }

    if (buttons.isEmpty && info == null) return const SizedBox.shrink();

    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(top: BorderSide(color: scheme.outlineVariant)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (info != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(info,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant)),
              ),
            for (var i = 0; i < buttons.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              buttons[i],
            ],
          ],
        ),
      ),
    );
  }

  Future<double?> _askAmount(BuildContext context, double? suggested) {
    final c = TextEditingController(
        text: suggested != null ? suggested.toStringAsFixed(2) : '');
    return showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enviar cotización'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Precio total',
            prefixText: '\$ ',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final n = double.tryParse(c.text.trim().replaceAll(',', '.'));
              if (n != null && n > 0) Navigator.pop(ctx, n);
            },
            child: const Text('Enviar'),
          ),
        ],
      ),
    );
  }

  Future<String?> _askReason(BuildContext context) {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rechazar solicitud'),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Motivo (opcional)',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Volver')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: const Text('Rechazar'),
          ),
        ],
      ),
    );
  }
}
