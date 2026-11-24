import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/service_repository.dart';
import '../../domain/models/service_models.dart';
import 'service_offering_editor_view_model.dart';
import 'service_request_form_view.dart';
import 'services_ui.dart';

/// Crear/editar un servicio de la página: datos, precio, flujo y formulario
/// configurable que verá el cliente. Hace `pop` con el [ServiceOffering].
class ServiceOfferingEditorView extends StatelessWidget {
  const ServiceOfferingEditorView({super.key, required this.page, this.offering});
  final ServicePage page;
  final ServiceOffering? offering;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => ServiceOfferingEditorViewModel(
        ctx.read<ServiceRepository>(),
        page.id,
        existing: offering,
      ),
      child: _EditorScreen(page: page),
    );
  }
}

class _EditorScreen extends StatefulWidget {
  const _EditorScreen({required this.page});
  final ServicePage page;

  @override
  State<_EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<_EditorScreen> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _price;
  late final TextEditingController _duration;
  late final TextEditingController _unit;

  @override
  void initState() {
    super.initState();
    final d = context.read<ServiceOfferingEditorViewModel>().draft;
    _name = TextEditingController(text: d.name);
    _description = TextEditingController(text: d.description);
    _price = TextEditingController(text: d.price == null ? '' : _num(d.price!));
    _duration = TextEditingController(text: d.durationMinutes?.toString() ?? '');
    _unit = TextEditingController(text: d.unit);
  }

  @override
  void dispose() {
    for (final c in [_name, _description, _price, _duration, _unit]) {
      c.dispose();
    }
    super.dispose();
  }

  static String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ServiceOfferingEditorViewModel>();
    final d = vm.draft;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(vm.isEditing ? 'Editar servicio' : 'Nuevo servicio'),
        actions: [
          TextButton.icon(
            onPressed: () => _preview(context),
            icon: const Icon(Icons.visibility_outlined),
            label: const Text('Vista previa'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            maxLength: 100,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Nombre del servicio *', border: OutlineInputBorder()),
            onChanged: (v) => d.name = v,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _description,
            maxLines: 3,
            maxLength: 4000,
            decoration: const InputDecoration(labelText: 'Descripción', border: OutlineInputBorder()),
            onChanged: (v) => d.description = v,
          ),
          const SizedBox(height: 16),
          const SectionLabel('¿Cómo lo solicita el cliente?'),
          SegmentedButton<ServiceFlow>(
            showSelectedIcon: false,
            segments: [
              for (final f in ServiceFlow.values)
                ButtonSegment(value: f, label: Text(f.label), icon: Icon(flowIcon(f))),
            ],
            selected: {d.flow},
            onSelectionChanged: (s) => vm.setFlow(s.first),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(flowHint(d.flow), style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5)),
          ),
          const SizedBox(height: 20),
          const SectionLabel('Precio'),
          DropdownButtonFormField<PricingModel>(
            initialValue: d.pricing,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            items: [
              for (final p in PricingModel.values) DropdownMenuItem(value: p, child: Text(p.label)),
            ],
            onChanged: (p) {
              if (p != null) vm.setPricing(p);
            },
          ),
          if (d.pricing.needsPrice) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _price,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
                    decoration: const InputDecoration(
                      labelText: 'Precio (Q) *',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => d.price = double.tryParse(v),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Autocomplete<String>(
                    initialValue: TextEditingValue(text: d.unit),
                    optionsBuilder: (v) => vm.units.where((u) => u.toLowerCase().contains(v.text.toLowerCase())),
                    onSelected: (v) => d.unit = v,
                    fieldViewBuilder: (ctx, controller, focus, _) => TextField(
                      controller: controller,
                      focusNode: focus,
                      maxLength: 24,
                      decoration: const InputDecoration(labelText: 'Unidad', border: OutlineInputBorder()),
                      onChanged: (v) => d.unit = v,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _duration,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Duración (minutos)',
              helperText: 'Opcional',
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => d.durationMinutes = int.tryParse(v),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(child: SectionLabel('Formulario de solicitud', padding: EdgeInsets.zero)),
              TextButton.icon(
                onPressed: () => _editField(context, null, null),
                icon: const Icon(Icons.add),
                label: const Text('Campo'),
              ),
            ],
          ),
          if (d.fields.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Sin preguntas. El cliente solo podrá dejar una nota. Agrega campos para pedir '
                'datos, fotos o archivos.',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            )
          else
            ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: true,
              onReorderItem: vm.moveField,
              children: [
                for (var i = 0; i < d.fields.length; i++)
                  Card(
                    key: ObjectKey(d.fields[i]),
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: ListTile(
                      leading: Icon(fieldTypeIcon(d.fields[i].type)),
                      title: Text(d.fields[i].label.isEmpty ? '(sin etiqueta)' : d.fields[i].label),
                      subtitle: Text([
                        d.fields[i].type.label,
                        if (d.fields[i].isRequired) 'obligatorio',
                        if (d.fields[i].isQuantity) 'cantidad',
                      ].join(' · ')),
                      onTap: () => _editField(context, i, d.fields[i]),
                      trailing: Padding(
                        padding: const EdgeInsets.only(right: 28),
                        child: IconButton(
                          tooltip: 'Quitar campo',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => vm.removeField(i),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Destacar en mi página'),
            value: d.isFeatured,
            onChanged: (v) {
              d.isFeatured = v;
              vm.touch();
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Publicado'),
            subtitle: const Text('Visible para los clientes y en el feed de servicios'),
            value: d.publish,
            onChanged: (v) {
              d.publish = v;
              vm.touch();
            },
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: vm.saving ? null : () => _save(context),
            icon: vm.saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.check),
            label: Text(vm.isEditing ? 'Guardar cambios' : 'Crear servicio'),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  void _preview(BuildContext context) {
    final vm = context.read<ServiceOfferingEditorViewModel>();
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => ServiceRequestFormView(page: widget.page, offering: vm.previewOffering(), preview: true),
      ),
    );
  }

  Future<void> _editField(BuildContext context, int? index, RequestField? field) async {
    final vm = context.read<ServiceOfferingEditorViewModel>();
    final result = await showModalBottomSheet<RequestField>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FieldSheet(initial: field?.copy()),
    );
    if (result == null) return;
    index == null ? vm.addField(result) : vm.replaceField(index, result);
  }

  Future<void> _save(BuildContext context) async {
    final vm = context.read<ServiceOfferingEditorViewModel>();
    final navigator = Navigator.of(context);
    final res = await vm.save();
    if (!context.mounted) return;
    if (res.error != null) {
      showSnack(context, res.error!);
      return;
    }
    navigator.pop(res.offering);
  }
}

/// Hoja para crear/editar un campo del formulario.
class _FieldSheet extends StatefulWidget {
  const _FieldSheet({this.initial});
  final RequestField? initial;

  @override
  State<_FieldSheet> createState() => _FieldSheetState();
}

class _FieldSheetState extends State<_FieldSheet> {
  late final RequestField _f = widget.initial ?? RequestField(label: '');
  late final TextEditingController _label = TextEditingController(text: _f.label);
  late final TextEditingController _hint = TextEditingController(text: _f.hint ?? '');
  final List<TextEditingController> _optLabels = [];
  final List<TextEditingController> _optExtras = [];

  @override
  void initState() {
    super.initState();
    for (final o in _f.options) {
      _addOptionControllers(o);
    }
    if (_f.type.hasOptions && _optLabels.length < 2) {
      while (_optLabels.length < 2) {
        _addOptionControllers(FieldOption(label: ''));
      }
    }
  }

  void _addOptionControllers(FieldOption o) {
    _optLabels.add(TextEditingController(text: o.label));
    _optExtras.add(TextEditingController(text: o.extra > 0 ? o.extra.toString() : ''));
  }

  @override
  void dispose() {
    _label.dispose();
    _hint.dispose();
    for (final c in [..._optLabels, ..._optExtras]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (_label.text.trim().isEmpty) {
      showSnack(context, 'Escribe la etiqueta del campo.');
      return;
    }
    _f.label = _label.text.trim();
    _f.hint = _hint.text.trim().isEmpty ? null : _hint.text.trim();
    if (_f.type.hasOptions) {
      _f.options = [
        for (var i = 0; i < _optLabels.length; i++)
          if (_optLabels[i].text.trim().isNotEmpty)
            FieldOption(label: _optLabels[i].text.trim(), extra: double.tryParse(_optExtras[i].text) ?? 0),
      ];
      if (_f.options.length < 2) {
        showSnack(context, 'Agrega al menos 2 opciones.');
        return;
      }
    } else {
      _f.options = [];
    }
    if (_f.type != FieldType.number) _f.isQuantity = false;
    Navigator.pop(context, _f);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.initial == null ? 'Nuevo campo' : 'Editar campo',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            TextField(
              controller: _label,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Etiqueta *', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<FieldType>(
              initialValue: _f.type,
              decoration: const InputDecoration(labelText: 'Tipo', border: OutlineInputBorder()),
              items: [
                for (final t in FieldType.values)
                  DropdownMenuItem(
                    value: t,
                    child: Row(children: [Icon(fieldTypeIcon(t), size: 18), const SizedBox(width: 8), Text(t.label)]),
                  ),
              ],
              onChanged: (t) {
                if (t == null) return;
                setState(() {
                  _f.type = t;
                  if (t.hasOptions && _optLabels.length < 2) {
                    while (_optLabels.length < 2) {
                      _addOptionControllers(FieldOption(label: ''));
                    }
                  }
                });
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _hint,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Ayuda (opcional)', border: OutlineInputBorder()),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Obligatorio'),
              value: _f.isRequired,
              onChanged: (v) => setState(() => _f.isRequired = v),
            ),
            if (_f.type == FieldType.number)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Es la cantidad'),
                subtitle: const Text('Multiplica el estimado (p. ej. nº de copias)'),
                value: _f.isQuantity,
                onChanged: (v) => setState(() => _f.isQuantity = v),
              ),
            if (_f.type.hasOptions) ...[
              const SectionLabel('Opciones (con costo extra opcional, Q)'),
              for (var i = 0; i < _optLabels.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _optLabels[i],
                          maxLength: 60,
                          decoration: InputDecoration(
                            labelText: 'Opción ${i + 1}',
                            counterText: '',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _optExtras[i],
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: '+ Q', border: OutlineInputBorder()),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Quitar opción',
                        icon: const Icon(Icons.close),
                        onPressed: _optLabels.length <= 2
                            ? null
                            : () => setState(() {
                                  _optLabels.removeAt(i).dispose();
                                  _optExtras.removeAt(i).dispose();
                                }),
                      ),
                    ],
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() => _addOptionControllers(FieldOption(label: ''))),
                  icon: const Icon(Icons.add),
                  label: const Text('Agregar opción'),
                ),
              ),
            ],
            const SizedBox(height: 8),
            FilledButton(onPressed: _submit, child: const Text('Listo')),
          ],
        ),
      ),
    );
  }
}
