import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/service_repository.dart';
import '../../domain/models/service_models.dart';
import '../store/store_ui.dart' show formatPrice;
import 'service_request_detail_view.dart';
import 'service_request_form_view_model.dart';
import 'services_ui.dart';

/// Formulario dinámico con el que el cliente solicita un servicio (cita,
/// cotización o pedido). Con [preview] se muestra tal cual lo vería el cliente,
/// sin poder enviarlo (lo usa el editor de servicios).
class ServiceRequestFormView extends StatelessWidget {
  const ServiceRequestFormView({super.key, required this.page, required this.offering, this.preview = false});
  final ServicePage page;
  final ServiceOffering offering;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => ServiceRequestFormViewModel(ctx.read<ServiceRepository>(), page, offering),
      child: _FormScreen(preview: preview),
    );
  }
}

const List<String> _documentExtensions = [
  'pdf', 'png', 'jpg', 'jpeg', 'webp', 'heic', 'heif', 'txt', 'csv', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx',
  'odt', 'ods',
];

class _FormScreen extends StatelessWidget {
  const _FormScreen({required this.preview});
  final bool preview;

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ServiceRequestFormViewModel>();
    final o = vm.offering;
    final accent = parseHex(vm.page.accentColor);
    final scheme = Theme.of(context).colorScheme;
    final estimate = vm.estimate;

    return Scaffold(
      appBar: AppBar(title: Text(preview ? 'Vista previa' : o.name, overflow: TextOverflow.ellipsis)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (preview)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.tertiaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                children: [
                  Icon(Icons.visibility_outlined, size: 18),
                  SizedBox(width: 8),
                  Expanded(child: Text('Así verá el cliente este formulario. No se puede enviar desde aquí.')),
                ],
              ),
            ),
          Text(o.name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            [vm.page.name, o.priceLabel(formatPrice), if (o.durationMinutes != null) '${o.durationMinutes} min']
                .where((s) => s.isNotEmpty)
                .join(' · '),
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          if ((o.description ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(o.description!),
          ],
          const SizedBox(height: 16),
          if (vm.page.modes.length > 1) ...[
            const SectionLabel('¿Cómo lo prefieres?'),
            Wrap(
              spacing: 8,
              children: [
                for (final m in vm.page.modes)
                  ChoiceChip(
                    avatar: Icon(modeIcon(m), size: 18),
                    label: Text(m.label),
                    selected: vm.mode == m,
                    selectedColor: accent.withValues(alpha: 0.2),
                    onSelected: (_) => vm.setMode(m),
                  ),
              ],
            ),
            const SizedBox(height: 16),
          ],
          if (vm.isBooking) ...[
            const SectionLabel('Fecha y hora *'),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today_outlined, size: 18),
                    label: Text(vm.date == null ? 'Elegir fecha' : formatDate(vm.date!)),
                    onPressed: () => _pickDate(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.schedule, size: 18),
                    label: Text(vm.time == null ? 'Elegir hora' : '${two(vm.time!.hour)}:${two(vm.time!.minute)}'),
                    onPressed: () => _pickTime(context),
                  ),
                ),
              ],
            ),
            if ((vm.page.schedule ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Horario de atención: ${vm.page.schedule}',
                    style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5)),
              ),
            const SizedBox(height: 16),
          ],
          TextField(
            maxLength: 80,
            decoration: const InputDecoration(
              labelText: 'Tu nombre (opcional)',
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => vm.clientName = v,
          ),
          const SizedBox(height: 4),
          for (var i = 0; i < o.fields.length; i++) ...[
            _FieldInput(key: ValueKey('field-$i-${o.fields[i].label}'), index: i, field: o.fields[i], accent: accent),
            const SizedBox(height: 14),
          ],
          TextField(
            maxLines: 3,
            maxLength: 1000,
            decoration: const InputDecoration(
              labelText: 'Nota para el proveedor (opcional)',
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => vm.note = v,
          ),
          const SizedBox(height: 8),
          if (estimate != null)
            Card(
              color: accent.withValues(alpha: 0.10),
              child: ListTile(
                leading: Icon(Icons.calculate_outlined, color: accent),
                title: Text('Estimado: ${formatPrice(estimate)}'),
                subtitle: const Text('Referencial. El proveedor confirma el total final.'),
              ),
            )
          else if (o.pricing == PricingModel.quote)
            Card(
              color: accent.withValues(alpha: 0.10),
              child: ListTile(
                leading: Icon(Icons.request_quote_outlined, color: accent),
                title: const Text('El proveedor te enviará una cotización'),
              ),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: accent),
            onPressed: (preview || vm.sending) ? null : () => _submit(context),
            icon: vm.sending
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send),
            label: Text(switch (o.flow) {
              ServiceFlow.booking => 'Solicitar cita',
              ServiceFlow.quote => 'Pedir cotización',
              ServiceFlow.order => 'Enviar pedido',
            }),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Future<void> _pickDate(BuildContext context) async {
    final vm = context.read<ServiceRequestFormViewModel>();
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: vm.date ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (d != null) vm.setDate(d);
  }

  Future<void> _pickTime(BuildContext context) async {
    final vm = context.read<ServiceRequestFormViewModel>();
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: vm.time?.hour ?? 9, minute: vm.time?.minute ?? 0),
    );
    if (t != null) vm.setTime(t.hour, t.minute);
  }

  Future<void> _submit(BuildContext context) async {
    final vm = context.read<ServiceRequestFormViewModel>();
    final navigator = Navigator.of(context);
    final res = await vm.submit();
    if (!context.mounted) return;
    if (res.error != null) {
      showSnack(context, res.error!);
      return;
    }
    navigator.pushReplacement(
      MaterialPageRoute(builder: (_) => ServiceRequestDetailView(requestId: res.request!.id)),
    );
  }
}

/// Un campo del formulario según su tipo.
class _FieldInput extends StatefulWidget {
  const _FieldInput({super.key, required this.index, required this.field, required this.accent});
  final int index;
  final RequestField field;
  final Color accent;

  @override
  State<_FieldInput> createState() => _FieldInputState();
}

class _FieldInputState extends State<_FieldInput> {
  late final TextEditingController _controller = TextEditingController(
    text: context.read<ServiceRequestFormViewModel>().text[widget.index] ?? '',
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _label => widget.field.isRequired ? '${widget.field.label} *' : widget.field.label;

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ServiceRequestFormViewModel>();
    final f = widget.field;
    final i = widget.index;
    final scheme = Theme.of(context).colorScheme;

    switch (f.type) {
      case FieldType.text:
      case FieldType.longText:
      case FieldType.address:
      case FieldType.number:
        return TextField(
          controller: _controller,
          maxLines: f.type == FieldType.longText ? 4 : 1,
          keyboardType: switch (f.type) {
            FieldType.number => const TextInputType.numberWithOptions(decimal: true),
            FieldType.longText => TextInputType.multiline,
            _ => TextInputType.text,
          },
          decoration: InputDecoration(
            labelText: _label,
            helperText: f.hint,
            prefixIcon: f.type == FieldType.address ? const Icon(Icons.place_outlined) : null,
            border: const OutlineInputBorder(),
          ),
          onChanged: (v) => vm.setText(i, v),
        );

      case FieldType.choice:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionLabel(_label, padding: const EdgeInsets.only(bottom: 4)),
            if ((f.hint ?? '').isNotEmpty) Text(f.hint!, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5)),
            RadioGroup<String>(
              groupValue: vm.text[i],
              onChanged: (v) => vm.setText(i, v ?? ''),
              child: Column(
                children: [
                  for (final o in f.options)
                    RadioListTile<String>(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: o.label,
                      title: Text(o.label),
                      secondary: o.extra > 0 ? Text('+${formatPrice(o.extra)}') : null,
                    ),
                ],
              ),
            ),
          ],
        );

      case FieldType.multiChoice:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionLabel(_label, padding: const EdgeInsets.only(bottom: 4)),
            if ((f.hint ?? '').isNotEmpty) Text(f.hint!, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5)),
            for (final o in f.options)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: vm.multi[i]?.contains(o.label) ?? false,
                onChanged: (_) => vm.toggleMulti(i, o.label),
                title: Text(o.label),
                secondary: o.extra > 0 ? Text('+${formatPrice(o.extra)}') : null,
              ),
          ],
        );

      case FieldType.toggle:
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(f.label),
          subtitle: (f.hint ?? '').isEmpty ? null : Text(f.hint!),
          value: vm.toggles[i] ?? false,
          onChanged: (v) => vm.setToggle(i, v),
        );

      case FieldType.date:
        return OutlinedButton.icon(
          icon: const Icon(Icons.calendar_today_outlined, size: 18),
          label: Text(vm.text[i] == null || vm.text[i]!.isEmpty ? _label : vm.text[i]!),
          onPressed: () async {
            final now = DateTime.now();
            final d = await showDatePicker(
              context: context,
              initialDate: now,
              firstDate: DateTime(now.year - 1),
              lastDate: DateTime(now.year + 2),
            );
            if (d != null) vm.setText(i, vm.dateWire(d));
          },
        );

      case FieldType.time:
        return OutlinedButton.icon(
          icon: const Icon(Icons.schedule, size: 18),
          label: Text(vm.text[i] == null || vm.text[i]!.isEmpty ? _label : vm.text[i]!),
          onPressed: () async {
            final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 9, minute: 0));
            if (t != null) vm.setText(i, vm.timeWire(t.hour, t.minute));
          },
        );

      case FieldType.file:
      case FieldType.photo:
        final list = vm.files[i] ?? const <PickedAttachment>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionLabel(_label, padding: const EdgeInsets.only(bottom: 4)),
            if ((f.hint ?? '').isNotEmpty) Text(f.hint!, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var k = 0; k < list.length; k++)
                  FileChip(
                    name: list[k].fileName,
                    subtitle: formatBytes(list[k].bytes.length),
                    isImage: f.type == FieldType.photo,
                    onRemove: () => vm.removeFile(i, k),
                  ),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: Icon(f.type == FieldType.photo ? Icons.add_a_photo_outlined : Icons.attach_file),
                label: Text(f.type == FieldType.photo ? 'Agregar foto' : 'Adjuntar archivo'),
                onPressed: () => f.type == FieldType.photo ? _pickPhoto(context) : _pickDocument(context),
              ),
            ),
          ],
        );
    }
  }

  Future<void> _pickDocument(BuildContext context) async {
    final vm = context.read<ServiceRequestFormViewModel>();
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: _documentExtensions,
      );
      if (picked.isEmpty) return;
      final items = <PickedAttachment>[];
      for (final f in picked) {
        items.add(PickedAttachment(fileName: f.name, bytes: await f.readAsBytes()));
      }
      final err = vm.addFiles(widget.index, items);
      if (err != null && context.mounted) showSnack(context, err);
    } catch (_) {
      if (context.mounted) showSnack(context, 'No se pudo leer el archivo.');
    }
  }

  Future<void> _pickPhoto(BuildContext context) async {
    final vm = context.read<ServiceRequestFormViewModel>();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Tomar foto'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Elegir de la galería'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    try {
      final picker = ImagePicker();
      final files = source == ImageSource.camera
          ? [?await picker.pickImage(source: source)]
          : await picker.pickMultiImage();
      if (files.isEmpty) return;
      final items = <PickedAttachment>[];
      for (final x in files) {
        final name = x.name.contains('.') ? x.name : '${x.name}.jpg';
        items.add(PickedAttachment(fileName: name, bytes: await x.readAsBytes()));
      }
      final err = vm.addFiles(widget.index, items);
      if (err != null && context.mounted) showSnack(context, err);
    } catch (_) {
      if (context.mounted) showSnack(context, 'No se pudo obtener la foto.');
    }
  }
}
