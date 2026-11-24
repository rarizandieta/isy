import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/feed_controller.dart';
import '../../data/service_controller.dart';
import '../../models/profile.dart';
import '../../models/service_page.dart';
import '../../models/store_product.dart';
import 'service_request_screen.dart';
import 'service_widgets.dart';

/// Crea o edita un servicio del catálogo, incluido su formulario de solicitud.
class ServiceOfferingEditorScreen extends StatefulWidget {
  final String pageId;
  final ServiceOffering? existing;

  const ServiceOfferingEditorScreen({
    super.key,
    required this.pageId,
    this.existing,
  });

  @override
  State<ServiceOfferingEditorScreen> createState() =>
      _ServiceOfferingEditorScreenState();
}

class _ServiceOfferingEditorScreenState
    extends State<ServiceOfferingEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _price;

  late ServiceFlow _flow;
  late PricingModel _pricing;
  late String _unit;
  int? _duration;
  late List<RequestField> _fields;
  late bool _featured;
  late bool _published;

  static const _durations = [15, 30, 45, 60, 90, 120, 180, 240];

  bool get isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? '');
    _description = TextEditingController(text: e?.description ?? '');
    _price = TextEditingController(
        text: e?.price != null ? e!.price!.toStringAsFixed(2) : '');
    _flow = e?.flow ?? ServiceFlow.quote;
    _pricing = e?.pricing ?? PricingModel.quote;
    _unit = e?.unit ?? 'servicio';
    _duration = e?.durationMinutes;
    _fields = [...?e?.fields];
    _featured = e?.isFeatured ?? false;
    _published = e?.isPublished ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    super.dispose();
  }

  double? _parse(String s) =>
      s.trim().isEmpty ? null : double.tryParse(s.trim().replaceAll(',', '.'));

  ServiceOffering _build(ProductStatus status) {
    final controller = context.read<ServiceController>();
    return ServiceOffering(
      id: widget.existing?.id ?? controller.newId('so'),
      pageId: widget.pageId,
      name: _name.text.trim().isEmpty ? 'Nuevo servicio' : _name.text.trim(),
      description: _description.text.trim(),
      flow: _flow,
      pricing: _pricing,
      price: _pricing.needsPrice ? _parse(_price.text) : null,
      unit: _unit,
      durationMinutes: _flow == ServiceFlow.booking ? _duration : null,
      fields: _fields,
      status: status,
      isFeatured: _featured,
      imageSeed:
          widget.existing?.imageSeed ?? (_name.text.hashCode.abs() % 90 + 1),
    );
  }

  void _persist(ProductStatus status) {
    if (!_formKey.currentState!.validate()) return;
    final controller = context.read<ServiceController>();
    final offering = _build(status);

    if (isEditing) {
      controller.updateOffering(offering);
    } else {
      controller.addOffering(offering);
    }

    // Al quedar publicado (y no estarlo antes), se anuncia en el Feed.
    final wasPublished = widget.existing?.isPublished ?? false;
    if (status == ProductStatus.published && !wasPublished) {
      final page = controller.pageById(widget.pageId);
      if (page != null) {
        context.read<FeedController>().createPost(
              store: Profile(
                id: page.providerProfileId,
                type: ProfileType.service,
                displayName: page.name,
                isOwnedByUser: true,
              ),
              title: offering.name,
              body: offering.description,
              price: offering.price,
            );
      }
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(status == ProductStatus.draft
            ? 'Borrador guardado'
            : (isEditing ? 'Servicio actualizado' : 'Servicio publicado')),
      ),
    );
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar servicio'),
        content: const Text(
            '¿Quitar este servicio de tu página? Las solicitudes ya recibidas se conservan.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok == true && mounted) {
      context.read<ServiceController>().deleteOffering(widget.existing!.id);
      Navigator.pop(context);
    }
  }

  void _preview() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ServiceRequestScreen(
          pageId: widget.pageId,
          previewOffering: _build(ProductStatus.draft),
        ),
      ),
    );
  }

  // --- Constructor de formulario ---
  Future<void> _addField() async {
    final type = await showModalBottomSheet<FieldType>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('¿Qué quieres preguntar?',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            ),
            for (final t in FieldType.values)
              ListTile(
                leading: Icon(t.icon),
                title: Text(t.label),
                onTap: () => Navigator.pop(ctx, t),
              ),
          ],
        ),
      ),
    );
    if (type == null || !mounted) return;
    final field = await _editField(RequestField(
      id: 'f_${DateTime.now().microsecondsSinceEpoch}',
      label: '',
      type: type,
    ));
    if (field != null) _upsertField(field);
  }

  Future<RequestField?> _editField(RequestField field) {
    return showModalBottomSheet<RequestField>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FieldEditorSheet(field: field),
    );
  }

  void _upsertField(RequestField field) {
    setState(() {
      // Solo un campo puede ser cantidad.
      if (field.isQuantity) {
        _fields = [
          for (final f in _fields)
            f.id != field.id && f.isQuantity ? f.copyWith(isQuantity: false) : f,
        ];
      }
      final i = _fields.indexWhere((f) => f.id == field.id);
      if (i >= 0) {
        _fields[i] = field;
      } else {
        _fields = [..._fields, field];
      }
    });
  }

  void _reorder(int oldIndex, int newIndex) {
    setState(() {
      final item = _fields.removeAt(oldIndex);
      _fields.insert(newIndex, item);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final units = {...kServiceUnits, _unit}.toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Editar servicio' : 'Nuevo servicio'),
        actions: [
          IconButton(
            tooltip: 'Vista previa del formulario',
            onPressed: _preview,
            icon: const Icon(Icons.visibility_outlined),
          ),
          if (isEditing)
            IconButton(
              tooltip: 'Eliminar',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
            ),
          IconButton(
            tooltip: 'Guardar',
            onPressed: () => _persist(
                _published ? ProductStatus.published : ProductStatus.draft),
            icon: const Icon(Icons.check),
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(
                  labelText: 'Nombre del servicio',
                  prefixIcon: Icon(Icons.label_outline),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Ingresa un nombre' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _description,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Descripción (opcional)',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 22),
              const SectionLabel('¿Cómo se contrata?'),
              SegmentedButton<ServiceFlow>(
                showSelectedIcon: false,
                segments: [
                  for (final f in ServiceFlow.values)
                    ButtonSegment(
                      value: f,
                      icon: Icon(f.icon, size: 18),
                      label: Text(switch (f) {
                        ServiceFlow.booking => 'Cita',
                        ServiceFlow.quote => 'Cotización',
                        ServiceFlow.order => 'Pedido',
                      }),
                    ),
                ],
                selected: {_flow},
                onSelectionChanged: (s) => setState(() => _flow = s.first),
              ),
              const SizedBox(height: 8),
              Text(_flow.hint,
                  style: TextStyle(
                      fontSize: 12.5, color: scheme.onSurfaceVariant)),
              const SizedBox(height: 22),
              const SectionLabel('Precio'),
              DropdownButtonFormField<PricingModel>(
                initialValue: _pricing,
                isExpanded: true,
                decoration:
                    const InputDecoration(prefixIcon: Icon(Icons.sell_outlined)),
                items: [
                  for (final p in PricingModel.values)
                    DropdownMenuItem(value: p, child: Text(p.label)),
                ],
                onChanged: (v) =>
                    setState(() => _pricing = v ?? PricingModel.quote),
              ),
              if (_pricing.needsPrice) ...[
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _price,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Precio',
                          prefixText: '\$ ',
                        ),
                        validator: (v) {
                          final n = _parse(v ?? '');
                          if (n == null || n <= 0) return 'Precio inválido';
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _unit,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Unidad'),
                        items: [
                          for (final u in units)
                            DropdownMenuItem(value: u, child: Text('por $u')),
                        ],
                        onChanged: (v) =>
                            setState(() => _unit = v ?? 'servicio'),
                      ),
                    ),
                  ],
                ),
              ],
              if (_flow == ServiceFlow.booking) ...[
                const SizedBox(height: 14),
                DropdownButtonFormField<int?>(
                  initialValue: _duration,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Duración estimada',
                    prefixIcon: Icon(Icons.timer_outlined),
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                        value: null, child: Text('Sin especificar')),
                    for (final d in _durations)
                      DropdownMenuItem<int?>(
                          value: d,
                          child: Text(d < 60
                              ? '$d min'
                              : (d % 60 == 0
                                  ? '${d ~/ 60} h'
                                  : '${d ~/ 60} h ${d % 60} min'))),
                  ],
                  onChanged: (v) => setState(() => _duration = v),
                ),
              ],
              const SizedBox(height: 24),
              Row(
                children: [
                  const SectionLabel('Formulario del cliente',
                      padding: EdgeInsets.zero),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: _addField,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Agregar campo'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Define qué necesitas saber del cliente (archivos, fotos, fechas, '
                'opciones…). Siempre se incluye un campo de notas. Arrastra para ordenar.',
                style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              if (_fields.isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border.all(color: scheme.outlineVariant),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.dynamic_form_outlined,
                          color: scheme.onSurfaceVariant),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                            'Sin campos personalizados. El cliente solo verá el campo de notas.'),
                      ),
                    ],
                  ),
                )
              else
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: _fields.length,
                  onReorderItem: _reorder,
                  itemBuilder: (context, i) {
                    final f = _fields[i];
                    return Card(
                      key: ValueKey(f.id),
                      elevation: 0,
                      color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: ReorderableDragStartListener(
                          index: i,
                          child: const Icon(Icons.drag_indicator),
                        ),
                        title: Text(f.label),
                        subtitle: Wrap(
                          spacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Icon(f.type.icon, size: 14),
                            Text(f.type.label,
                                style: const TextStyle(fontSize: 12)),
                            if (f.required)
                              Text('· Obligatorio',
                                  style: TextStyle(
                                      fontSize: 12, color: scheme.error)),
                            if (f.isQuantity)
                              Text('· Cantidad',
                                  style: TextStyle(
                                      fontSize: 12, color: scheme.primary)),
                            if (f.options.any((o) => o.extra > 0))
                              Text('· Con costo extra',
                                  style: TextStyle(
                                      fontSize: 12, color: scheme.primary)),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Editar campo',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () async {
                                final updated = await _editField(f);
                                if (updated != null) _upsertField(updated);
                              },
                            ),
                            IconButton(
                              tooltip: 'Eliminar campo',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () =>
                                  setState(() => _fields.removeAt(i)),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _preview,
                icon: const Icon(Icons.visibility_outlined),
                label: const Text('Ver cómo lo verá el cliente'),
              ),
              const SizedBox(height: 18),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _featured,
                onChanged: (v) => setState(() => _featured = v),
                title: const Text('Destacar en mi página'),
                secondary: const Icon(Icons.star_outline),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _published,
                onChanged: (v) => setState(() => _published = v),
                title: const Text('Publicar'),
                subtitle: const Text(
                    'Aparecerá en tu página y se anunciará en el Feed'),
                secondary: const Icon(Icons.campaign_outlined),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => _persist(
                    _published ? ProductStatus.published : ProductStatus.draft),
                child: Text(_published ? 'Publicar' : 'Guardar'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => _persist(ProductStatus.draft),
                child: const Text('Guardar borrador'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hoja para crear / editar un campo del formulario.
class _FieldEditorSheet extends StatefulWidget {
  final RequestField field;
  const _FieldEditorSheet({required this.field});

  @override
  State<_FieldEditorSheet> createState() => _FieldEditorSheetState();
}

class _OptionRow {
  final TextEditingController label;
  final TextEditingController extra;
  _OptionRow(String l, double e)
      : label = TextEditingController(text: l),
        extra = TextEditingController(text: e > 0 ? e.toStringAsFixed(2) : '');

  void dispose() {
    label.dispose();
    extra.dispose();
  }
}

class _FieldEditorSheetState extends State<_FieldEditorSheet> {
  late final TextEditingController _label;
  late final TextEditingController _hint;
  late bool _required;
  late bool _isQuantity;
  late final List<_OptionRow> _options;
  String? _error;

  FieldType get type => widget.field.type;

  @override
  void initState() {
    super.initState();
    _label = TextEditingController(text: widget.field.label);
    _hint = TextEditingController(text: widget.field.hint);
    _required = widget.field.required;
    _isQuantity = widget.field.isQuantity;
    _options = [
      for (final o in widget.field.options) _OptionRow(o.label, o.extra),
    ];
    if (type.hasOptions && _options.isEmpty) {
      _options.addAll([_OptionRow('', 0), _OptionRow('', 0)]);
    }
  }

  @override
  void dispose() {
    _label.dispose();
    _hint.dispose();
    for (final o in _options) {
      o.dispose();
    }
    super.dispose();
  }

  void _save() {
    final label = _label.text.trim();
    if (label.isEmpty) {
      setState(() => _error = 'Escribe la pregunta que verá el cliente');
      return;
    }
    final options = <FieldOption>[];
    if (type.hasOptions) {
      for (final o in _options) {
        final l = o.label.text.trim();
        if (l.isEmpty) continue;
        final extra =
            double.tryParse(o.extra.text.trim().replaceAll(',', '.')) ?? 0;
        options.add(FieldOption(l, extra < 0 ? 0 : extra));
      }
      if (options.length < 2) {
        setState(() => _error = 'Agrega al menos 2 opciones');
        return;
      }
    }
    Navigator.pop(
      context,
      widget.field.copyWith(
        label: label,
        hint: _hint.text.trim(),
        required: _required,
        options: options,
        isQuantity: type == FieldType.number && _isQuantity,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(type.icon, color: scheme.primary),
                  const SizedBox(width: 8),
                  Text(type.label,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _label,
                autofocus: widget.field.label.isEmpty,
                decoration: InputDecoration(
                  labelText: 'Pregunta',
                  hintText: switch (type) {
                    FieldType.file => 'Archivos a imprimir',
                    FieldType.photo => 'Fotos del problema',
                    FieldType.address => 'Dirección del servicio',
                    FieldType.number => 'Cantidad',
                    _ => 'Ej. ¿Qué necesitas?',
                  },
                  errorText: _error,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _hint,
                decoration: const InputDecoration(
                  labelText: 'Texto de ayuda (opcional)',
                ),
              ),
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _required,
                onChanged: (v) => setState(() => _required = v),
                title: const Text('Obligatorio'),
              ),
              if (type == FieldType.number)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _isQuantity,
                  onChanged: (v) => setState(() => _isQuantity = v),
                  title: const Text('Usar como cantidad'),
                  subtitle: const Text(
                      'Multiplica el precio (ej. número de copias). Solo un campo por servicio.'),
                ),
              if (type.hasOptions) ...[
                const SizedBox(height: 8),
                const SectionLabel('Opciones'),
                Text(
                  'El costo extra se suma al precio por unidad cuando el cliente elige la opción.',
                  style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < _options.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller: _options[i].label,
                            decoration: InputDecoration(
                              labelText: 'Opción ${i + 1}',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _options[i].extra,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Extra',
                              prefixText: '+\$ ',
                              isDense: true,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Quitar opción',
                          icon: const Icon(Icons.close),
                          onPressed: _options.length <= 2
                              ? null
                              : () => setState(() {
                                    _options.removeAt(i).dispose();
                                  }),
                        ),
                      ],
                    ),
                  ),
                TextButton.icon(
                  onPressed: () => setState(() => _options.add(_OptionRow('', 0))),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Agregar opción'),
                ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _save,
                  child: const Text('Guardar campo'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
