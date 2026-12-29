import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/service_repository.dart';
import '../../data/repositories/store_repository.dart';
import '../../domain/models/service_models.dart';
import '../shared/coverage_picker.dart';
import '../shared/identity_images.dart';
import 'service_page_editor_view_model.dart';
import 'service_page_view.dart';
import 'services_ui.dart';

/// Crea o personaliza una página de servicios (réplica del mock
/// `ServicePageEditorScreen`).
/// - Edición: pasar [page]; hace `pop` con la página guardada o 'deleted'.
/// - Creación: al guardar, abre la página creada.
class ServicePageEditorView extends StatelessWidget {
  const ServicePageEditorView({super.key, this.page, this.suggestedName});
  final ServicePage? page;
  final String? suggestedName;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => ServicePageEditorViewModel(
        ctx.read<ServiceRepository>(),
        ctx.read<StoreRepository>(),
        existing: page,
        suggestedName: suggestedName,
      ),
      child: const _EditorScreen(),
    );
  }
}

const String _otherCategory = 'Otro';
const List<String> _fallbackCategories = [_otherCategory];

class _EditorScreen extends StatefulWidget {
  const _EditorScreen();

  @override
  State<_EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<_EditorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _tagline = TextEditingController();
  final _description = TextEditingController();
  final _schedule = TextEditingController();
  final _customCategory = TextEditingController();

  String _category = _otherCategory;
  // Bytes de la imagen elegida (cache para no decodificar el base64 en cada build).
  Uint8List? _logoBytes;
  Uint8List? _coverBytes;
  bool _initialized = false;

  @override
  void dispose() {
    for (final c in [_name, _tagline, _description, _schedule, _customCategory]) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> _categories(ServicePageEditorViewModel vm) {
    final list = vm.catalog?.categories ?? _fallbackCategories;
    return list.contains(_otherCategory) ? list : [...list, _otherCategory];
  }

  bool _catalogApplied = false;

  /// Copia el borrador a los campos (al abrir y al llegar el catálogo de giros).
  void _sync(ServicePageEditorViewModel vm) {
    final first = !_initialized;
    final catalogArrived = !_catalogApplied && vm.catalog != null;
    if (!first && !catalogArrived) return;
    _initialized = true;
    if (vm.catalog != null) _catalogApplied = true;
    final d = vm.draft;
    if (first) {
      _name.text = d.name;
      _tagline.text = d.tagline;
      _description.text = d.description;
      _schedule.text = d.schedule;
    }
    // Giro: uno de la lista o "Otro" + texto propio.
    final known = d.category.isNotEmpty && _categories(vm).contains(d.category);
    _category = known ? d.category : _otherCategory;
    _customCategory.text = known || d.category == _otherCategory ? '' : d.category;
  }
  String get _resolvedCategory {
    if (_category == _otherCategory) {
      final c = _customCategory.text.trim();
      return c.isEmpty ? _otherCategory : c;
    }
    return _category;
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ServicePageEditorViewModel>();
    _sync(vm);
    final categories = _categories(vm);
    final d = vm.draft;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(vm.isEditing ? 'Personalizar página' : 'Crear página de servicios'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SectionLabel('Identidad'),
              IdentityPickers(
                logoIcon: Icons.handyman,
                coverExistingUrl: vm.existing?.coverUrl,
                coverPickedBytes: _coverBytes,
                coverRemoved: d.setCoverImage && d.coverImageBase64 == null,
                logoExistingUrl: vm.existing?.logoUrl,
                logoPickedBytes: _logoBytes,
                logoRemoved: d.setLogoImage && d.logoImageBase64 == null,
                onPickCover: () => _pick(d, isCover: true),
                onPickLogo: () => _pick(d, isCover: false),
                onRemoveCover: () => setState(() {
                  d.coverImageBase64 = null;
                  d.setCoverImage = true;
                  _coverBytes = null;
                }),
                onRemoveLogo: () => setState(() {
                  d.logoImageBase64 = null;
                  d.setLogoImage = true;
                  _logoBytes = null;
                }),
              ),              const SizedBox(height: 20),
              TextFormField(
                controller: _name,
                inputFormatters: [LengthLimitingTextInputFormatter(80)],
                decoration: const InputDecoration(
                  labelText: 'Nombre del servicio o negocio',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                onChanged: (v) => d.name = v,
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Ingresa un nombre' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _tagline,
                inputFormatters: [LengthLimitingTextInputFormatter(120)],
                decoration: const InputDecoration(
                  labelText: 'Eslogan (opcional)',
                  hintText: 'Tu documento, listo hoy',
                  prefixIcon: Icon(Icons.format_quote),
                ),
                onChanged: (v) => d.tagline = v,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _description,
                maxLines: 3,
                inputFormatters: [LengthLimitingTextInputFormatter(4000)],
                decoration: const InputDecoration(
                  labelText: 'Descripción (opcional)',
                  alignLabelWithHint: true,
                ),
                onChanged: (v) => d.description = v,
              ),
              const SizedBox(height: 20),
              const SectionLabel('Giro'),
              DropdownButtonFormField<String>(
                key: ValueKey('giro-${categories.length}'),
                initialValue: categories.contains(_category) ? _category : _otherCategory,
                isExpanded: true,
                decoration: const InputDecoration(prefixIcon: Icon(Icons.category_outlined)),
                items: [for (final c in categories) DropdownMenuItem(value: c, child: Text(c))],
                onChanged: (v) {
                  setState(() => _category = v ?? _otherCategory);
                  d.category = _resolvedCategory;
                },
              ),
              if (_category == _otherCategory) ...[
                const SizedBox(height: 10),
                TextFormField(
                  controller: _customCategory,
                  inputFormatters: [LengthLimitingTextInputFormatter(60)],
                  decoration: const InputDecoration(labelText: 'Especifica tu giro'),
                  onChanged: (_) => d.category = _resolvedCategory,
                ),
              ],
              const SizedBox(height: 20),
              const SectionLabel('Color de acento'),
              _AccentPicker(
                selected: d.accentColor.toUpperCase(),
                onSelected: (hex) {
                  d.accentColor = hex;
                  vm.touch();
                },
              ),              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: d.isAvailable,
                onChanged: (v) {
                  d.isAvailable = v;
                  vm.touch();
                },
                title: const Text('Disponible'),
                subtitle: Text(
                  d.isAvailable
                      ? 'Los clientes pueden solicitar tus servicios'
                      : 'Se mostrará "No disponible" y no recibirás solicitudes',
                ),
              ),
              const SizedBox(height: 10),
              const SectionLabel('Modalidades'),
              Wrap(
                spacing: 8,
                children: [
                  for (final m in ServiceMode.values)
                    FilterChip(
                      label: Text(m.label),
                      selected: d.modes.contains(m),
                      onSelected: (_) => vm.toggleMode(m),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _schedule,
                inputFormatters: [LengthLimitingTextInputFormatter(120)],
                decoration: const InputDecoration(
                  labelText: 'Horario (opcional)',
                  hintText: 'Lun–Sáb · 8:00–19:00',
                  prefixIcon: Icon(Icons.schedule),
                ),
                onChanged: (v) => d.schedule = v,
              ),
              // La cobertura solo se pide si atiende a domicilio (se desplaza hacia el cliente).
              if (d.atClient) ...[
                const SizedBox(height: 20),
                const SectionLabel('Zona de cobertura'),
                CoveragePicker(
                  zones: vm.coverageZones,
                  selectedZoneIds: d.coverageZoneIds,
                  selectedSectorIds: d.coverageSectorIds,
                  onToggleZone: vm.toggleCoverageZone,
                  onToggleSector: vm.toggleCoverageSector,
                ),
              ],
              const SizedBox(height: 20),
              const SectionLabel('Pagos'),
              Wrap(
                spacing: 8,
                children: [
                  for (final p in PaymentMethod.values)
                    FilterChip(
                      label: Text(p.label),
                      selected: d.paymentMethods.contains(p),
                      onSelected: (_) => vm.togglePayment(p),
                    ),
                ],
              ),
              const SizedBox(height: 28),
              FilledButton(
                onPressed: vm.saving ? null : () => _save(context),
                child: vm.saving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(vm.isEditing ? 'Guardar cambios' : 'Crear página'),
              ),
              if (vm.isEditing) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: scheme.error),
                  onPressed: () => _delete(context),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Eliminar página'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Elige la imagen (cámara/galería) y la deja en el borrador como data URI.
  Future<void> _pick(PageDraft d, {required bool isCover}) async {
    final dataUri = await pickIdentityImage(context, isCover: isCover);
    if (dataUri == null || !mounted) return;
    setState(() {
      if (isCover) {
        d.coverImageBase64 = dataUri;
        d.setCoverImage = true;
        _coverBytes = bytesFromDataUri(dataUri);
      } else {
        d.logoImageBase64 = dataUri;
        d.setLogoImage = true;
        _logoBytes = bytesFromDataUri(dataUri);
      }
    });
  }

  Future<void> _save(BuildContext context) async {
    if (!_formKey.currentState!.validate()) return;
    final vm = context.read<ServicePageEditorViewModel>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    vm.draft.category = _resolvedCategory;

    final res = await vm.save();
    if (!context.mounted) return;
    if (res.error != null) {
      showSnack(context, res.error!);
      return;
    }
    final page = res.page!;
    messenger.showSnackBar(
      SnackBar(content: Text(vm.isEditing ? 'Página de servicios actualizada' : 'Página de servicios creada')),
    );
    if (vm.isEditing) {
      navigator.pop(page);
      return;
    }
    // Como en el mock: tras crear, se abre la página recién creada.
    navigator.pushReplacement(MaterialPageRoute<void>(builder: (_) => ServicePageView(pageId: page.id)));
  }
  Future<void> _delete(BuildContext context) async {
    final vm = context.read<ServicePageEditorViewModel>();
    final navigator = Navigator.of(context);
    final ok = await confirm(
      context,
      title: 'Eliminar página',
      message: 'Se eliminará la página y sus servicios. Esta acción no se puede deshacer.',
      confirmLabel: 'Eliminar',
    );
    if (!ok) return;
    final err = await vm.delete();
    if (!context.mounted) return;
    if (err != null) {
      showSnack(context, err);
      return;
    }
    navigator.pop('deleted');
  }
}

/// Selector de color de acento en una sola fila (igual que en el editor de Mini
/// Tienda): el diámetro se ajusta al ancho disponible.
class _AccentPicker extends StatelessWidget {
  const _AccentPicker({required this.selected, required this.onSelected});

  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    const gap = 8.0;
    final count = kAccentPalette.length;
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth - gap * (count - 1);
        final diameter = (available / count).clamp(28.0, 44.0).toDouble();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final hex in kAccentPalette)
              Semantics(
                button: true,
                selected: selected == hex,
                label: 'Color de acento',
                child: GestureDetector(
                  onTap: () => onSelected(hex),
                  child: Container(
                    width: diameter,
                    height: diameter,
                    decoration: BoxDecoration(
                      color: parseHex(hex),
                      shape: BoxShape.circle,
                      border: Border.all(color: selected == hex ? onSurface : Colors.transparent, width: 3),
                    ),
                    child: selected == hex ? Icon(Icons.check, color: Colors.white, size: diameter * 0.52) : null,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}