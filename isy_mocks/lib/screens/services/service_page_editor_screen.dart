import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/service_controller.dart';
import '../../data/service_templates.dart';
import '../../models/mini_store.dart';
import '../../models/service_page.dart';
import 'service_page_screen.dart';
import 'service_widgets.dart';

/// Crea o personaliza una página de servicios.
/// - Edición: pasar [pageId].
/// - Creación: pasar [createForProfileId] (+ [createForName]); ofrece plantillas.
class ServicePageEditorScreen extends StatefulWidget {
  final String? pageId;
  final String? createForProfileId;
  final String? createForName;

  const ServicePageEditorScreen({
    super.key,
    this.pageId,
    this.createForProfileId,
    this.createForName,
  });

  @override
  State<ServicePageEditorScreen> createState() =>
      _ServicePageEditorScreenState();
}

class _ServicePageEditorScreenState extends State<ServicePageEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _tagline;
  late final TextEditingController _description;
  late final TextEditingController _schedule;
  late final TextEditingController _zone;
  late final TextEditingController _customCategory;

  late String _category;
  late int _accent;
  late bool _available;
  late Set<ServiceMode> _modes;
  late Set<PaymentMethod> _payments;
  String _templateId = 'blank';

  bool get isEditing => widget.pageId != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.pageId != null
        ? context.read<ServiceController>().pageById(widget.pageId!)
        : null;

    _name = TextEditingController(
        text: existing?.name ?? widget.createForName ?? '');
    _tagline = TextEditingController(text: existing?.tagline ?? '');
    _description = TextEditingController(text: existing?.description ?? '');
    _schedule = TextEditingController(text: existing?.schedule ?? '');
    _zone = TextEditingController(text: existing?.zone ?? '');

    final cat = existing?.category ?? 'Otro';
    final known = kServiceCategories.contains(cat);
    _category = known ? cat : 'Otro';
    _customCategory = TextEditingController(text: known ? '' : cat);

    _accent = existing?.accentColor ?? kAccentPalette[4];
    _available = existing?.isAvailable ?? true;
    _modes = {...?existing?.modes};
    if (_modes.isEmpty) _modes = {ServiceMode.inPerson};
    _payments = {...?existing?.payments};
    if (_payments.isEmpty) _payments = {PaymentMethod.cash};
  }

  @override
  void dispose() {
    _name.dispose();
    _tagline.dispose();
    _description.dispose();
    _schedule.dispose();
    _zone.dispose();
    _customCategory.dispose();
    super.dispose();
  }

  String get _resolvedCategory {
    if (_category == 'Otro') {
      final c = _customCategory.text.trim();
      return c.isEmpty ? 'Otro' : c;
    }
    return _category;
  }

  void _applyTemplate(ServiceTemplate t) {
    setState(() {
      _templateId = t.id;
      _category = t.category;
      _accent = t.accentColor;
      _modes = {...t.modes};
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final controller = context.read<ServiceController>();

    if (isEditing) {
      final existing = controller.pageById(widget.pageId!);
      if (existing == null) return;
      controller.updatePage(existing.copyWith(
        name: _name.text.trim(),
        tagline: _tagline.text.trim(),
        description: _description.text.trim(),
        category: _resolvedCategory,
        accentColor: _accent,
        isAvailable: _available,
        schedule: _schedule.text.trim(),
        zone: _zone.text.trim(),
        modes: _modes,
        payments: _payments,
      ));
      Navigator.pop(context);
      return;
    }

    final pageId = controller.newId('sp');
    final page = ServicePage(
      id: pageId,
      providerProfileId: widget.createForProfileId ?? 'p_unknown',
      name: _name.text.trim(),
      tagline: _tagline.text.trim(),
      description: _description.text.trim(),
      category: _resolvedCategory,
      coverSeed: DateTime.now().millisecond,
      accentColor: _accent,
      isAvailable: _available,
      schedule: _schedule.text.trim(),
      zone: _zone.text.trim(),
      modes: _modes,
      payments: _payments,
    );
    final drafts = draftsFromTemplate(templateById(_templateId), pageId);
    controller.createPage(page, offerings: drafts);
    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ServicePageScreen(pageId: page.id),
      ),
    );
    if (drafts.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Agregamos ${drafts.length} servicio${drafts.length == 1 ? '' : 's'} de ejemplo en borrador. Edítalos y publícalos.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final template = templateById(_templateId);
    final accent = Color(_accent);

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Personalizar página' : 'Crear página de servicios'),
        actions: [
          IconButton(
            tooltip: 'Guardar',
            onPressed: _save,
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
              if (!isEditing) ...[
                const SectionLabel('Empieza con una plantilla'),
                Text(
                  'Trae servicios y formularios de ejemplo listos para editar. '
                  'Si tu giro no está, elige "En blanco".',
                  style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final t in kServiceTemplates)
                      _TemplateTile(
                        template: t,
                        selected: t.id == _templateId,
                        onTap: () => _applyTemplate(t),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(template.icon, color: scheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          template.sampleCount == 0
                              ? '${template.summary} No se agregan servicios de ejemplo.'
                              : '${template.summary} Se agregarán ${template.sampleCount} servicio${template.sampleCount == 1 ? '' : 's'} de ejemplo (borrador).',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
              ],
              const SectionLabel('Identidad'),
              _CoverPreview(
                accent: accent,
                onPick: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Selección de imagen (demo)')),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(
                  labelText: 'Nombre del servicio o negocio',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Ingresa un nombre' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _tagline,
                decoration: const InputDecoration(
                  labelText: 'Eslogan (opcional)',
                  hintText: 'Tu documento, listo hoy',
                  prefixIcon: Icon(Icons.format_quote),
                ),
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
              const SizedBox(height: 20),
              const SectionLabel('Giro'),
              DropdownButtonFormField<String>(
                initialValue: _category,
                isExpanded: true,
                decoration:
                    const InputDecoration(prefixIcon: Icon(Icons.category_outlined)),
                items: [
                  for (final c in kServiceCategories)
                    DropdownMenuItem(value: c, child: Text(c)),
                ],
                onChanged: (v) => setState(() => _category = v ?? 'Otro'),
              ),
              if (_category == 'Otro') ...[
                const SizedBox(height: 10),
                TextFormField(
                  controller: _customCategory,
                  decoration:
                      const InputDecoration(labelText: 'Especifica tu giro'),
                ),
              ],
              const SizedBox(height: 20),
              const SectionLabel('Color de acento'),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final c in kAccentPalette)
                    Semantics(
                      button: true,
                      selected: _accent == c,
                      label: 'Color de acento',
                      child: GestureDetector(
                        onTap: () => setState(() => _accent = c),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: Color(c),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _accent == c
                                  ? scheme.onSurface
                                  : Colors.transparent,
                              width: 3,
                            ),
                          ),
                          child: _accent == c
                              ? const Icon(Icons.check,
                                  color: Colors.white, size: 20)
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _available,
                onChanged: (v) => setState(() => _available = v),
                title: const Text('Disponible'),
                subtitle: Text(_available
                    ? 'Los clientes pueden solicitar tus servicios'
                    : 'Se mostrará "No disponible" y no recibirás solicitudes'),
              ),
              const SizedBox(height: 10),
              const SectionLabel('Modalidades'),
              Wrap(
                spacing: 8,
                children: [
                  for (final m in ServiceMode.values)
                    FilterChip(
                      label: Text(m.label),
                      avatar: Icon(m.icon, size: 18),
                      selected: _modes.contains(m),
                      onSelected: (on) => setState(() {
                        if (on) {
                          _modes.add(m);
                        } else if (_modes.length > 1) {
                          _modes.remove(m);
                        }
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _schedule,
                decoration: const InputDecoration(
                  labelText: 'Horario (opcional)',
                  hintText: 'Lun–Sáb · 8:00–19:00',
                  prefixIcon: Icon(Icons.schedule),
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _zone,
                decoration: const InputDecoration(
                  labelText: 'Zona / cobertura (opcional)',
                  hintText: 'Centro · atendemos a 5 km',
                  prefixIcon: Icon(Icons.place_outlined),
                ),
              ),
              const SizedBox(height: 20),
              const SectionLabel('Pagos'),
              Wrap(
                spacing: 8,
                children: [
                  for (final p in PaymentMethod.values)
                    FilterChip(
                      label: Text(p.label),
                      avatar: Icon(p.icon, size: 18),
                      selected: _payments.contains(p),
                      onSelected: (on) => setState(() {
                        on ? _payments.add(p) : _payments.remove(p);
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 28),
              FilledButton(
                onPressed: _save,
                child: Text(isEditing ? 'Guardar cambios' : 'Crear página'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TemplateTile extends StatelessWidget {
  final ServiceTemplate template;
  final bool selected;
  final VoidCallback onTap;
  const _TemplateTile(
      {required this.template, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = Color(template.accentColor);
    return Semantics(
      button: true,
      selected: selected,
      label: 'Plantilla ${template.name}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 104,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: selected
                ? color.withValues(alpha: 0.14)
                : scheme.surfaceContainerHighest.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? color : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            children: [
              Icon(template.icon, color: color, size: 28),
              const SizedBox(height: 6),
              Text(template.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 12.5)),
            ],
          ),
        ),
      ),
    );
  }
}

class _CoverPreview extends StatelessWidget {
  final Color accent;
  final VoidCallback onPick;
  const _CoverPreview({required this.accent, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 150,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          GestureDetector(
            onTap: onPick,
            child: Container(
              height: 120,
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [accent, darkenColor(accent)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_photo_alternate_outlined,
                        color: Colors.white, size: 30),
                    SizedBox(height: 6),
                    Text('Foto de portada',
                        style: TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            bottom: 0,
            child: GestureDetector(
              onTap: onPick,
              child: Container(
                height: 72,
                width: 72,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: scheme.surface, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(Icons.handyman, color: Colors.white, size: 32),
                    Positioned(
                      right: 6,
                      bottom: 6,
                      child: Icon(Icons.photo_camera,
                          color: Colors.white, size: 16),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
