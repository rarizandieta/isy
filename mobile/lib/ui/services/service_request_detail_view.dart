import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/service_repository.dart';
import '../../domain/models/service_models.dart';
import '../store/store_ui.dart' show formatPrice;
import 'service_request_detail_view_model.dart';
import 'services_ui.dart';

/// Detalle de una solicitud: resumen, respuestas (con adjuntos descargables),
/// línea de tiempo y las acciones que el backend permite en este momento.
class ServiceRequestDetailView extends StatelessWidget {
  const ServiceRequestDetailView({super.key, required this.requestId});
  final int requestId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => ServiceRequestDetailViewModel(ctx.read<ServiceRepository>(), requestId),
      child: const _Screen(),
    );
  }
}

class _Screen extends StatelessWidget {
  const _Screen();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ServiceRequestDetailViewModel>();
    final d = vm.detail;

    if (d == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Solicitud')),
        body: vm.loading
            ? const Center(child: CircularProgressIndicator())
            : StateMessage(
                icon: Icons.error_outline,
                message: vm.error ?? 'No se pudo cargar la solicitud.',
                actionLabel: 'Reintentar',
                onAction: vm.load,
              ),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text('Solicitud #${d.id}')),
      body: RefreshIndicator(
        onRefresh: vm.load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(d.offeringName,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                ),
                RequestStatusChip(status: d.status),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              d.isProvider ? 'Cliente: ${d.clientName ?? 'Sin nombre'}' : d.pageName,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            InfoRow(icon: flowIcon(d.flow), text: d.flow.label),
            if (d.mode != null) InfoRow(icon: modeIcon(d.mode!), text: d.mode!.label),
            if (d.scheduledAt != null) InfoRow(icon: Icons.event_outlined, text: formatDateTime(d.scheduledAt!)),
            if (d.createdAt != null)
              InfoRow(icon: Icons.history, text: 'Enviada el ${formatDateTime(d.createdAt!)}'),
            const SizedBox(height: 8),
            _PriceCard(d: d),
            if ((d.note ?? '').isNotEmpty) ...[
              const SizedBox(height: 16),
              const SectionLabel('Nota'),
              Text(d.note!),
            ],
            if (d.answers.isNotEmpty) ...[
              const SizedBox(height: 16),
              const SectionLabel('Respuestas'),
              for (final a in d.answers) _AnswerTile(answer: a),
            ],
            const SizedBox(height: 16),
            const SectionLabel('Historial'),
            for (var i = 0; i < d.history.length; i++)
              _TimelineRow(event: d.history[i], last: i == d.history.length - 1),
            if (d.allowedActions.isNotEmpty) ...[
              const SizedBox(height: 20),
              _Actions(detail: d, acting: vm.acting),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _PriceCard extends StatelessWidget {
  const _PriceCard({required this.d});
  final ServiceRequestDetail d;

  @override
  Widget build(BuildContext context) {
    final lines = <(String, String)>[
      if (d.estimate != null) ('Estimado', formatPrice(d.estimate!)),
      if (d.quote != null) ('Cotización', formatPrice(d.quote!)),
      if (d.total != null) ('Total', formatPrice(d.total!)),
    ];
    if (lines.isEmpty) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.hourglass_empty),
          title: Text(d.flow == ServiceFlow.quote ? 'Esperando cotización' : 'Precio por confirmar'),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            for (final (label, value) in lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(label),
                    Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AnswerTile extends StatelessWidget {
  const _AnswerTile({required this.answer});
  final RequestAnswer answer;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final value = switch (answer.type) {
      FieldType.toggle => answer.value == 'true' ? 'Sí' : 'No',
      _ => answer.value ?? '',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(answer.label, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5)),
          if (value.isNotEmpty) Text(value),
          if (answer.files.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final f in answer.files)
                    FileChip(
                      name: f.fileName,
                      subtitle: formatBytes(f.sizeBytes),
                      isImage: f.isImage,
                      onTap: () => _open(context, f),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Los adjuntos requieren Bearer: se descargan por la API. Imágenes -> vista
  /// previa; el resto -> guardar en el dispositivo.
  Future<void> _open(BuildContext context, FileInfo f) async {
    final vm = context.read<ServiceRequestDetailViewModel>();
    showSnack(context, 'Descargando ${f.fileName}…');
    final res = await vm.download(f);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final bytes = res.bytes;
    if (bytes == null) {
      showSnack(context, res.error ?? 'No se pudo descargar el archivo.');
      return;
    }
    if (f.isImage && !f.mimeType.contains('heic') && !f.mimeType.contains('heif')) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: InteractiveViewer(
                  child: Image.memory(
                    bytes,
                    errorBuilder: (_, _, _) => const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('No se pudo mostrar la imagen.'),
                    ),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: () => _save(ctx, f, bytes), child: const Text('Guardar')),
                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
                ],
              ),
            ],
          ),
        ),
      );
    } else {
      await _save(context, f, bytes);
    }
  }

  Future<void> _save(BuildContext context, FileInfo f, Uint8List bytes) async {
    try {
      final uri = await FilePicker.saveFile(fileName: f.fileName, bytes: bytes, mimeType: f.mimeType);
      if (context.mounted && uri != null) showSnack(context, 'Archivo guardado.');
    } catch (_) {
      if (context.mounted) showSnack(context, 'No se pudo guardar el archivo.');
    }
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.event, required this.last});
  final RequestEvent event;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final color = statusColor(event.status);
    final scheme = Theme.of(context).colorScheme;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Icon(statusIcon(event.status), size: 18, color: color),
                if (!last) Expanded(child: Container(width: 2, color: scheme.outlineVariant)),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12, left: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(event.status.label, style: TextStyle(fontWeight: FontWeight.w600, color: color)),
                  if (event.at != null)
                    Text(formatDateTime(event.at!), style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                  if ((event.note ?? '').isNotEmpty) Text(event.note!),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.detail, required this.acting});
  final ServiceRequestDetail detail;
  final bool acting;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final a in detail.allowedActions)
          if (a == RequestAction.reject || a == RequestAction.cancel)
            OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: scheme.error),
              onPressed: acting ? null : () => _run(context, a),
              child: Text(a.label),
            )
          else
            FilledButton(
              onPressed: acting ? null : () => _run(context, a),
              child: Text(a.label),
            ),
      ],
    );
  }

  Future<void> _run(BuildContext context, RequestAction action) async {
    final vm = context.read<ServiceRequestDetailViewModel>();
    double? amount;
    String? note;

    if (action == RequestAction.quote) {
      final res = await _askAmount(context);
      if (res == null) return;
      amount = res.$1;
      note = res.$2;
    } else if (action == RequestAction.reject || action == RequestAction.cancel) {
      final res = await _askNote(context, action);
      if (res == null) return;
      note = res.isEmpty ? null : res;
    }

    final err = await vm.act(action, amount: amount, note: note);
    if (context.mounted && err != null) showSnack(context, err);
  }

  Future<(double, String?)?> _askAmount(BuildContext context) {
    final amount = TextEditingController(text: detail.estimate?.toStringAsFixed(2) ?? '');
    final note = TextEditingController();
    return showDialog<(double, String?)>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enviar cotización'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amount,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
              decoration: const InputDecoration(labelText: 'Monto (Q)', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: note,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Nota (opcional)', border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(amount.text);
              if (v == null || v <= 0) {
                showSnack(ctx, 'Indica un monto mayor a 0.');
                return;
              }
              Navigator.pop(ctx, (v, note.text.trim().isEmpty ? null : note.text.trim()));
            },
            child: const Text('Enviar'),
          ),
        ],
      ),
    );
  }

  Future<String?> _askNote(BuildContext context, RequestAction action) {
    final note = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${action.label} solicitud'),
        content: TextField(
          controller: note,
          maxLines: 2,
          decoration: const InputDecoration(labelText: 'Motivo (opcional)', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.pop(ctx, note.text.trim()), child: Text(action.label)),
        ],
      ),
    );
  }
}
