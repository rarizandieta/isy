import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/formatting.dart';
import '../../data/service_controller.dart';
import '../../data/session_controller.dart';
import '../../models/service_page.dart';
import 'service_request_detail_screen.dart';
import 'service_widgets.dart';

const _sampleFiles = [
  'documento.pdf · 1.2 MB',
  'presentacion.pptx · 3.4 MB',
  'tarea_matematicas.docx · 220 KB',
  'reporte_final.pdf · 5.8 MB',
  'hoja_de_calculo.xlsx · 640 KB',
];

const _samplePhotos = [
  'foto_1.jpg · 2.1 MB',
  'foto_2.jpg · 1.8 MB',
  'IMG_2043.png · 3.0 MB',
  'captura.jpg · 900 KB',
];

/// Formulario dinámico que llena el cliente para solicitar un servicio.
/// Con [previewOffering] funciona como vista previa (no envía nada).
class ServiceRequestScreen extends StatefulWidget {
  final String pageId;
  final String? offeringId;
  final ServiceOffering? previewOffering;

  const ServiceRequestScreen({
    super.key,
    required this.pageId,
    this.offeringId,
    this.previewOffering,
  });

  @override
  State<ServiceRequestScreen> createState() => _ServiceRequestScreenState();
}

class _ServiceRequestScreenState extends State<ServiceRequestScreen> {
  ServiceOffering? _offering;
  ServicePage? _page;

  final Map<String, TextEditingController> _text = {};
  final Map<String, String> _choice = {};
  final Map<String, Set<String>> _multi = {};
  final Map<String, bool> _toggle = {};
  final Map<String, List<String>> _files = {};
  final Map<String, DateTime> _date = {};
  final Map<String, TimeOfDay> _time = {};
  final TextEditingController _note = TextEditingController();

  ServiceMode? _mode;
  DateTime? _scheduledDate;
  TimeOfDay? _scheduledTime;
  bool _showErrors = false;

  bool get isPreview => widget.previewOffering != null;

  @override
  void initState() {
    super.initState();
    final controller = context.read<ServiceController>();
    _page = controller.pageById(widget.pageId);
    _offering = widget.previewOffering ??
        (widget.offeringId != null
            ? controller.offeringById(widget.offeringId!)
            : null);

    final o = _offering;
    if (o != null) {
      for (final f in o.fields) {
        switch (f.type) {
          case FieldType.text:
          case FieldType.longText:
          case FieldType.address:
            _text[f.id] = TextEditingController();
          case FieldType.number:
            _text[f.id] = TextEditingController(text: f.isQuantity ? '1' : '');
          case FieldType.choice:
          case FieldType.multiChoice:
          case FieldType.toggle:
          case FieldType.date:
          case FieldType.time:
          case FieldType.file:
          case FieldType.photo:
            break;
        }
      }
    }
    final modes = _page?.modes.toList() ?? const <ServiceMode>[];
    if (modes.isNotEmpty) _mode = modes.first;
  }

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    _note.dispose();
    super.dispose();
  }

  // --- Cálculo del estimado ---
  int get _quantity {
    final q = _offering?.quantityField;
    if (q == null) return 1;
    final n = int.tryParse(_text[q.id]?.text.trim() ?? '') ?? 1;
    return n < 1 ? 1 : n;
  }

  double get _extrasPerUnit {
    var sum = 0.0;
    for (final f in _offering?.fields ?? const <RequestField>[]) {
      if (f.type == FieldType.choice) {
        final c = _choice[f.id];
        if (c != null) sum += f.extraFor(c);
      } else if (f.type == FieldType.multiChoice) {
        for (final c in _multi[f.id] ?? const <String>{}) {
          sum += f.extraFor(c);
        }
      }
    }
    return sum;
  }

  double? get _estimate => _offering?.estimate(
        quantity: _quantity,
        extrasPerUnit: _extrasPerUnit,
      );

  // --- Validación ---
  bool _isMissing(RequestField f) {
    if (!f.required) return false;
    switch (f.type) {
      case FieldType.text:
      case FieldType.longText:
      case FieldType.address:
        return (_text[f.id]?.text.trim() ?? '').isEmpty;
      case FieldType.number:
        final t = _text[f.id]?.text.trim() ?? '';
        final n = double.tryParse(t.replaceAll(',', '.'));
        return n == null || n <= 0;
      case FieldType.choice:
        return !_choice.containsKey(f.id);
      case FieldType.multiChoice:
        return (_multi[f.id] ?? const <String>{}).isEmpty;
      case FieldType.toggle:
        return false;
      case FieldType.date:
        return !_date.containsKey(f.id);
      case FieldType.time:
        return !_time.containsKey(f.id);
      case FieldType.file:
      case FieldType.photo:
        return (_files[f.id] ?? const <String>[]).isEmpty;
    }
  }

  bool get _bookingMissing =>
      _offering?.flow == ServiceFlow.booking &&
      (_scheduledDate == null || _scheduledTime == null);

  void _submit() {
    final o = _offering;
    final page = _page;
    if (o == null || page == null) return;

    if (isPreview) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Vista previa: aquí se enviaría la solicitud.')),
      );
      return;
    }

    final missing = o.fields.any(_isMissing) || _bookingMissing;
    if (missing) {
      setState(() => _showErrors = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Completa los campos obligatorios.')),
      );
      return;
    }

    final answers = <RequestAnswer>[];
    for (final f in o.fields) {
      switch (f.type) {
        case FieldType.text:
        case FieldType.longText:
        case FieldType.address:
        case FieldType.number:
          final v = _text[f.id]?.text.trim() ?? '';
          if (v.isNotEmpty) {
            answers.add(RequestAnswer(label: f.label, type: f.type, value: v));
          }
        case FieldType.choice:
          final v = _choice[f.id];
          if (v != null) {
            answers.add(RequestAnswer(label: f.label, type: f.type, value: v));
          }
        case FieldType.multiChoice:
          final v = _multi[f.id] ?? const <String>{};
          if (v.isNotEmpty) {
            answers.add(RequestAnswer(
                label: f.label, type: f.type, value: v.join(', ')));
          }
        case FieldType.toggle:
          answers.add(RequestAnswer(
              label: f.label,
              type: f.type,
              value: (_toggle[f.id] ?? false) ? 'Sí' : 'No'));
        case FieldType.date:
          final d = _date[f.id];
          if (d != null) {
            answers.add(
                RequestAnswer(label: f.label, type: f.type, value: _fmtDate(d)));
          }
        case FieldType.time:
          final t = _time[f.id];
          if (t != null) {
            answers.add(RequestAnswer(
                label: f.label, type: f.type, value: t.format(context)));
          }
        case FieldType.file:
        case FieldType.photo:
          final files = _files[f.id] ?? const <String>[];
          if (files.isNotEmpty) {
            answers.add(RequestAnswer(
                label: f.label, type: f.type, files: List.of(files)));
          }
      }
    }

    DateTime? scheduledAt;
    if (_scheduledDate != null && _scheduledTime != null) {
      final d = _scheduledDate!;
      final t = _scheduledTime!;
      scheduledAt = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    }

    final user = context.read<SessionController>().user;
    final request = context.read<ServiceController>().submitRequest(
          page: page,
          offering: o,
          clientName: user?.name ?? 'Cliente',
          answers: answers,
          mode: _mode,
          scheduledAt: scheduledAt,
          note: _note.text.trim(),
          estimate: _estimate,
        );

    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ServiceRequestDetailScreen(requestId: request.id),
      ),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Solicitud enviada')),
    );
  }

  String _fmtDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Future<DateTime?> _pickDate() => showDatePicker(
        context: context,
        initialDate: DateTime.now().add(const Duration(days: 1)),
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 365)),
      );

  void _addFile(RequestField f) {
    final pool = f.type == FieldType.photo ? _samplePhotos : _sampleFiles;
    final list = _files.putIfAbsent(f.id, () => []);
    final next = pool.firstWhere((s) => !list.contains(s), orElse: () => '');
    if (next.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ya agregaste todos los archivos de la demo')),
      );
      return;
    }
    setState(() => list.add(next));
  }

  @override
  Widget build(BuildContext context) {
    final o = _offering;
    final page = _page;
    final session = context.watch<SessionController>();

    if (o == null || page == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Este servicio ya no existe.')),
      );
    }

    final isOwner = session.profiles.any((p) => p.id == page.providerProfileId);
    if (isOwner && !isPreview) {
      return Scaffold(
        appBar: AppBar(title: Text(o.name)),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Text(
                'Este es uno de tus servicios. Cambia a otro perfil para solicitarlo.',
                textAlign: TextAlign.center),
          ),
        ),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final estimate = _estimate;

    return Scaffold(
      appBar: AppBar(
        title: Text(isPreview ? 'Vista previa' : o.name),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
          decoration: BoxDecoration(
            color: scheme.surface,
            border: Border(top: BorderSide(color: scheme.outlineVariant)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      o.pricing == PricingModel.quote
                          ? 'Precio'
                          : (o.pricing == PricingModel.from
                              ? 'Estimado (desde)'
                              : 'Estimado'),
                      style: TextStyle(
                          fontSize: 12, color: scheme.onSurfaceVariant),
                    ),
                    Text(
                      estimate == null
                          ? 'Se cotiza'
                          : (estimate == 0 ? 'Gratis' : priceLabel(estimate)),
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: page.accent),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: page.accent,
                  minimumSize: const Size(0, 50),
                ),
                onPressed: _submit,
                icon: Icon(o.flow.icon),
                label: Text(isPreview ? 'Enviar (demo)' : o.flow.cta),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (isPreview)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.tertiaryContainer.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.visibility_outlined),
                    SizedBox(width: 10),
                    Expanded(
                        child: Text(
                            'Así verá el cliente este formulario. Nada se envía desde aquí.')),
                  ],
                ),
              ),
            Text(o.name,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(o.priceText,
                    style: TextStyle(
                        color: page.accent, fontWeight: FontWeight.w700)),
                SoftTag(icon: o.flow.icon, label: o.flow.label, color: page.accent),
                if (o.durationText != null)
                  SoftTag(
                      icon: Icons.timer_outlined,
                      label: o.durationText!,
                      color: scheme.secondary),
              ],
            ),
            const SizedBox(height: 20),
            if (page.modes.length > 1) ...[
              _FieldLabel(label: '¿Cómo lo prefieres?', required: true),
              Wrap(
                spacing: 8,
                children: [
                  for (final m in page.modes)
                    ChoiceChip(
                      label: Text(m.clientLabel),
                      avatar: Icon(m.icon, size: 18),
                      selected: _mode == m,
                      onSelected: (_) => setState(() => _mode = m),
                    ),
                ],
              ),
              const SizedBox(height: 18),
            ],
            if (o.flow == ServiceFlow.booking) ...[
              _FieldLabel(
                label: 'Fecha y hora preferidas',
                required: true,
                error: _showErrors && _bookingMissing
                    ? 'Elige fecha y hora'
                    : null,
              ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final d = await _pickDate();
                        if (d != null) setState(() => _scheduledDate = d);
                      },
                      icon: const Icon(Icons.calendar_today_outlined, size: 18),
                      label: Text(_scheduledDate == null
                          ? 'Elegir fecha'
                          : _fmtDate(_scheduledDate!)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final t = await showTimePicker(
                            context: context,
                            initialTime: const TimeOfDay(hour: 10, minute: 0));
                        if (t != null) setState(() => _scheduledTime = t);
                      },
                      icon: const Icon(Icons.schedule, size: 18),
                      label: Text(_scheduledTime == null
                          ? 'Elegir hora'
                          : _scheduledTime!.format(context)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
            ],
            for (final f in o.fields) ...[
              _buildField(f, page),
              const SizedBox(height: 18),
            ],
            _FieldLabel(label: 'Notas para el proveedor'),
            TextField(
              controller: _note,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Algo más que debamos saber (opcional)',
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildField(RequestField f, ServicePage page) {
    final error = _showErrors && _isMissing(f)
        ? (f.type.isAttachment ? 'Adjunta al menos un archivo' : 'Campo obligatorio')
        : null;
    final label = _FieldLabel(
        label: f.label, required: f.required, hint: f.hint, error: error);

    switch (f.type) {
      case FieldType.text:
      case FieldType.address:
      case FieldType.longText:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            label,
            TextField(
              controller: _text[f.id],
              maxLines: f.type == FieldType.longText ? 3 : 1,
              decoration: InputDecoration(
                prefixIcon:
                    f.type == FieldType.address ? const Icon(Icons.place_outlined) : null,
                suffixIcon: f.type == FieldType.address
                    ? IconButton(
                        tooltip: 'Usar mi ubicación',
                        icon: const Icon(Icons.my_location),
                        onPressed: () => setState(() {
                          _text[f.id]!.text = 'Mi ubicación actual (demo)';
                        }),
                      )
                    : null,
              ),
            ),
          ],
        );
      case FieldType.number:
        final c = _text[f.id]!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            label,
            Row(
              children: [
                if (f.isQuantity)
                  IconButton.filledTonal(
                    tooltip: 'Menos',
                    onPressed: () => setState(() {
                      final n = (int.tryParse(c.text) ?? 1) - 1;
                      c.text = (n < 1 ? 1 : n).toString();
                    }),
                    icon: const Icon(Icons.remove),
                  ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: f.isQuantity ? 10 : 0),
                    child: TextField(
                      controller: c,
                      textAlign: f.isQuantity ? TextAlign.center : TextAlign.start,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ),
                if (f.isQuantity)
                  IconButton.filledTonal(
                    tooltip: 'Más',
                    onPressed: () => setState(() {
                      c.text = ((int.tryParse(c.text) ?? 0) + 1).toString();
                    }),
                    icon: const Icon(Icons.add),
                  ),
              ],
            ),
          ],
        );
      case FieldType.choice:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            label,
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final opt in f.options)
                  ChoiceChip(
                    label: Text(opt.extra > 0
                        ? '${opt.label} +${priceLabel(opt.extra)}'
                        : opt.label),
                    selected: _choice[f.id] == opt.label,
                    onSelected: (_) =>
                        setState(() => _choice[f.id] = opt.label),
                  ),
              ],
            ),
          ],
        );
      case FieldType.multiChoice:
        final selected = _multi.putIfAbsent(f.id, () => {});
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            label,
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final opt in f.options)
                  FilterChip(
                    label: Text(opt.extra > 0
                        ? '${opt.label} +${priceLabel(opt.extra)}'
                        : opt.label),
                    selected: selected.contains(opt.label),
                    onSelected: (on) => setState(() {
                      on ? selected.add(opt.label) : selected.remove(opt.label);
                    }),
                  ),
              ],
            ),
          ],
        );
      case FieldType.toggle:
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _toggle[f.id] ?? false,
          onChanged: (v) => setState(() => _toggle[f.id] = v),
          title: Text(f.label),
          subtitle: f.hint.isEmpty ? null : Text(f.hint),
        );
      case FieldType.date:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            label,
            OutlinedButton.icon(
              onPressed: () async {
                final d = await _pickDate();
                if (d != null) setState(() => _date[f.id] = d);
              },
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(_date[f.id] == null
                  ? 'Elegir fecha'
                  : _fmtDate(_date[f.id]!)),
            ),
          ],
        );
      case FieldType.time:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            label,
            OutlinedButton.icon(
              onPressed: () async {
                final t = await showTimePicker(
                    context: context,
                    initialTime: const TimeOfDay(hour: 10, minute: 0));
                if (t != null) setState(() => _time[f.id] = t);
              },
              icon: const Icon(Icons.schedule, size: 18),
              label: Text(_time[f.id] == null
                  ? 'Elegir hora'
                  : _time[f.id]!.format(context)),
            ),
          ],
        );
      case FieldType.file:
      case FieldType.photo:
        final files = _files[f.id] ?? const <String>[];
        final isPhoto = f.type == FieldType.photo;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            label,
            OutlinedButton.icon(
              onPressed: () => _addFile(f),
              icon: Icon(isPhoto ? Icons.add_a_photo_outlined : Icons.attach_file),
              label: Text(isPhoto ? 'Agregar fotos' : 'Adjuntar archivos'),
            ),
            if (files.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final name in files)
                    FileChip(
                      name: name,
                      isPhoto: isPhoto,
                      onRemove: () => setState(() => files.remove(name)),
                    ),
                ],
              ),
            ],
          ],
        );
    }
  }
}

class _FieldLabel extends StatelessWidget {
  final String label;
  final bool required;
  final String? hint;
  final String? error;
  const _FieldLabel(
      {required this.label, this.required = false, this.hint, this.error});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              text: label,
              style: const TextStyle(fontWeight: FontWeight.w600),
              children: [
                if (required)
                  TextSpan(text: ' *', style: TextStyle(color: scheme.error)),
              ],
            ),
          ),
          if (hint != null && hint!.isNotEmpty)
            Text(hint!,
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
          if (error != null)
            Text(error!, style: TextStyle(fontSize: 12, color: scheme.error)),
        ],
      ),
    );
  }
}
