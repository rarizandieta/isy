import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:provider/provider.dart';

import '../../core/errors/error_mapper.dart';
import '../../core/result.dart';
import '../../data/repositories/shopping_repository.dart';
import '../../domain/models/shopping_models.dart';
import '../maps/location_picker_view.dart';
import 'shopping_ui.dart';

/// Crear / editar una dirección (réplica del mock `AddressFormScreen`).
/// Devuelve la [BuyerAddress] guardada al cerrar.
class AddressFormView extends StatefulWidget {
  const AddressFormView({super.key, this.address});
  final BuyerAddress? address;

  @override
  State<AddressFormView> createState() => _AddressFormViewState();
}

class _AddressFormViewState extends State<AddressFormView> {
  final _formKey = GlobalKey<FormState>();
  late final AddressDraft _draft =
      widget.address == null ? AddressDraft() : AddressDraft.fromAddress(widget.address!);
  bool _saving = false;

  bool get _editing => widget.address != null;

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();
    if (_draft.label.trim().isEmpty) _draft.label = _draft.addressType.label;
    setState(() => _saving = true);
    final repo = context.read<ShoppingRepository>();
    final result = _editing ? await repo.updateAddress(widget.address!.id, _draft) : await repo.createAddress(_draft);
    if (!mounted) return;
    setState(() => _saving = false);
    switch (result) {
      case Ok(:final value):
        Navigator.pop(context, value);
      case Err(:final failure):
        showSnack(context, messageFor(failure));
    }
  }

  Future<void> _pickLocation() async {
    final point = await Navigator.push<LatLng>(
      context,
      MaterialPageRoute(
        builder: (_) => LocationPickerView(
          initial: _draft.hasLocation ? LatLng(_draft.latitude!, _draft.longitude!) : null,
        ),
      ),
    );
    if (point == null || !mounted) return;
    setState(() {
      _draft.latitude = point.latitude;
      _draft.longitude = point.longitude;
    });
  }

  void _clearLocation() => setState(() {
        _draft.latitude = null;
        _draft.longitude = null;
      });

  String? _required(String? v, String message) => (v == null || v.trim().isEmpty) ? message : null;

  Widget _field({
    required String label,
    required String initial,
    required void Function(String) onSaved,
    String? Function(String?)? validator,
    IconData? icon,
    TextInputType? keyboard,
    List<TextInputFormatter>? formatters,
    int maxLength = 120,
    TextCapitalization caps = TextCapitalization.sentences,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        initialValue: initial,
        keyboardType: keyboard,
        inputFormatters: formatters,
        textCapitalization: caps,
        maxLength: maxLength,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: icon == null ? null : Icon(icon),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          counterText: '',
        ),
        validator: validator,
        onSaved: (v) => onSaved(v ?? ''),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Editar Dirección' : 'Nueva Dirección')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SectionTitle('Tipo de dirección'),
            Wrap(
              spacing: 8,
              children: [
                for (final t in AddressType.values)
                  ChoiceChip(
                    avatar: Icon(t.icon, size: 18),
                    label: Text(t.label),
                    selected: _draft.addressType == t,
                    onSelected: (_) => setState(() => _draft.addressType = t),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            _locationCard(),
            const SizedBox(height: 18),
            ..._fields(),
            _defaultSwitch(),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(_editing ? 'Guardar cambios' : 'Guardar dirección'),
        ),
      ),
    );
  }

  List<Widget> _fields() {
    final d = _draft;
    return [
      _field(
        label: 'Etiqueta de la dirección',
        initial: d.label,
        icon: Icons.label_outline,
        maxLength: 80,
        onSaved: (v) => d.label = v,
      ),
      _field(
        label: 'Dirección (Línea 1) *',
        initial: d.addressLine1,
        icon: Icons.signpost_outlined,
        maxLength: 250,
        validator: (v) => _required(v, 'Por favor ingresa la dirección'),
        onSaved: (v) => d.addressLine1 = v,
      ),
      _field(
        label: 'Línea 2 (Opcional)',
        initial: d.addressLine2,
        icon: Icons.apartment_outlined,
        maxLength: 250,
        onSaved: (v) => d.addressLine2 = v,
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _field(
              label: 'Zona *',
              initial: d.zone,
              validator: (v) => _required(v, 'Requerido'),
              onSaved: (v) => d.zone = v,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _field(
              label: 'Ciudad *',
              initial: d.city,
              maxLength: 80,
              caps: TextCapitalization.words,
              validator: (v) => _required(v, 'Requerido'),
              onSaved: (v) => d.city = v,
            ),
          ),
        ],
      ),
      _field(
        label: 'Punto de referencia',
        initial: d.reference,
        icon: Icons.place_outlined,
        maxLength: 250,
        onSaved: (v) => d.reference = v,
      ),
      _field(
        label: 'Nombre de contacto *',
        initial: d.contactName,
        icon: Icons.person_outline,
        caps: TextCapitalization.words,
        validator: (v) => _required(v, 'Requerido'),
        onSaved: (v) => d.contactName = v,
      ),
      _field(
        label: 'Teléfono de contacto *',
        initial: d.phone,
        icon: Icons.phone_outlined,
        keyboard: TextInputType.phone,
        maxLength: 30,
        formatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+()\- ]'))],
        validator: (v) {
          final req = _required(v, 'Requerido');
          if (req != null) return req;
          final digits = v!.replaceAll(RegExp(r'\D'), '').length;
          return digits < 6 ? 'Ingresa un teléfono válido' : null;
        },
        onSaved: (v) => d.phone = v,
      ),
    ];
  }

  Widget _locationCard() {
    final d = _draft;
    return OutlinedCard(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: ListTile(
        onTap: _pickLocation,
        leading: Icon(
          d.hasLocation ? Icons.location_on : Icons.add_location_alt_outlined,
          color: d.hasLocation ? kMoneyGreen : Theme.of(context).colorScheme.primary,
        ),
        title: Text(
          d.hasLocation ? 'Ubicación marcada' : 'Marcar en el mapa (opcional)',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          d.hasLocation
              ? '${d.latitude!.toStringAsFixed(5)}, ${d.longitude!.toStringAsFixed(5)} · Toca para cambiarla'
              : 'Ayuda a que tu pedido llegue al lugar exacto',
        ),
        trailing: d.hasLocation
            ? IconButton(tooltip: 'Quitar ubicación', onPressed: _clearLocation, icon: const Icon(Icons.close))
            : const Icon(Icons.chevron_right),
      ),
    );
  }

  Widget _defaultSwitch() {
    // Una dirección que ya es la predeterminada se cambia eligiendo otra.
    final locked = _editing && widget.address!.isDefault;
    return OutlinedCard(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: SwitchListTile(
        value: _draft.isDefault,
        onChanged: locked ? null : (v) => setState(() => _draft.isDefault = v),
        title: const Text('Marcar como dirección predeterminada', style: TextStyle(fontWeight: FontWeight.w600)),
        subtitle: const Text('Se usará automáticamente en tus nuevas órdenes'),
      ),
    );
  }
}
