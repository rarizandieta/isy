import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/buyer_controller.dart';
import '../../models/buyer_address.dart';

/// Formulario para Crear o Editar una Dirección de Entrega.
class AddressFormScreen extends StatefulWidget {
  final BuyerAddress? address;

  const AddressFormScreen({super.key, this.address});

  @override
  State<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends State<AddressFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _labelCtrl;
  late TextEditingController _contactCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _line1Ctrl;
  late TextEditingController _line2Ctrl;
  late TextEditingController _referenceCtrl;
  late TextEditingController _zoneCtrl;
  late TextEditingController _cityCtrl;

  AddressType _type = AddressType.home;
  double _lat = 14.5985;
  double _lng = -90.5122;
  bool _isDefault = false;

  @override
  void initState() {
    super.initState();
    final a = widget.address;
    _labelCtrl = TextEditingController(text: a?.label ?? '');
    _contactCtrl = TextEditingController(text: a?.contactName ?? 'Juan Pérez');
    _phoneCtrl = TextEditingController(text: a?.phone ?? '+502 5555-1234');
    _line1Ctrl = TextEditingController(text: a?.addressLine1 ?? '');
    _line2Ctrl = TextEditingController(text: a?.addressLine2 ?? '');
    _referenceCtrl = TextEditingController(text: a?.reference ?? '');
    _zoneCtrl = TextEditingController(text: a?.zone ?? 'Zona 10');
    _cityCtrl = TextEditingController(text: a?.city ?? 'Guatemala');
    if (a != null) {
      _type = a.addressType;
      _lat = a.latitude;
      _lng = a.longitude;
      _isDefault = a.isDefault;
    }
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _contactCtrl.dispose();
    _phoneCtrl.dispose();
    _line1Ctrl.dispose();
    _line2Ctrl.dispose();
    _referenceCtrl.dispose();
    _zoneCtrl.dispose();
    _cityCtrl.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final buyer = context.read<BuyerController>();
    final isEditing = widget.address != null;

    final newAddress = BuyerAddress(
      id: widget.address?.id ?? 'addr_${DateTime.now().millisecondsSinceEpoch}',
      userId: 'u_juan',
      label: _labelCtrl.text.trim().isEmpty ? _type.label : _labelCtrl.text.trim(),
      addressType: _type,
      contactName: _contactCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      country: 'Guatemala',
      state: 'Guatemala',
      city: _cityCtrl.text.trim(),
      zone: _zoneCtrl.text.trim(),
      addressLine1: _line1Ctrl.text.trim(),
      addressLine2: _line2Ctrl.text.trim().isNotEmpty ? _line2Ctrl.text.trim() : null,
      reference: _referenceCtrl.text.trim().isNotEmpty ? _referenceCtrl.text.trim() : null,
      latitude: _lat,
      longitude: _lng,
      isDefault: _isDefault,
      createdAt: widget.address?.createdAt ?? DateTime.now(),
    );

    if (isEditing) {
      buyer.updateAddress(newAddress);
    } else {
      buyer.addAddress(newAddress);
    }

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.address == null ? 'Nueva Dirección' : 'Editar Dirección'),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Tipo de dirección
              const Text('Tipo de dirección', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Row(
                children: AddressType.values.map((t) {
                  final isSelected = _type == t;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      avatar: Icon(t.icon, size: 16),
                      label: Text(t.label),
                      selected: isSelected,
                      onSelected: (_) => setState(() {
                        _type = t;
                        if (_labelCtrl.text.isEmpty) {
                          _labelCtrl.text = t.label;
                        }
                      }),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              // Etiqueta personalizada
              TextFormField(
                controller: _labelCtrl,
                decoration: const InputDecoration(
                  labelText: 'Etiqueta de la dirección',
                  hintText: 'Ej. Casa, Mi Apto, Oficina Zona 10',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.bookmark_outline),
                ),
              ),
              const SizedBox(height: 16),

              // Placeholder de Mapa y ubicación GPS
              Container(
                height: 140,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.blueGrey.shade50,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.blueGrey.shade200),
                ),
                child: Stack(
                  children: [
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.location_pin, size: 40, color: scheme.primary),
                          const SizedBox(height: 4),
                          Text(
                            'Lat: ${_lat.toStringAsFixed(4)}, Lng: ${_lng.toStringAsFixed(4)}',
                            style: TextStyle(fontSize: 12, color: Colors.blueGrey.shade700),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          textStyle: const TextStyle(fontSize: 11),
                        ),
                        onPressed: () {
                          setState(() {
                            _lat = 14.5985 + (DateTime.now().millisecond % 50) / 10000;
                            _lng = -90.5122 - (DateTime.now().millisecond % 50) / 10000;
                          });
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Ubicación GPS actual sincronizada'),
                              duration: Duration(seconds: 1),
                            ),
                          );
                        },
                        icon: const Icon(Icons.my_location, size: 14),
                        label: const Text('Usar ubicación actual'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Línea 1
              TextFormField(
                controller: _line1Ctrl,
                decoration: const InputDecoration(
                  labelText: 'Dirección (Línea 1) *',
                  hintText: 'Ej. 14 Calle 3-45',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.home_outlined),
                ),
                validator: (val) => val == null || val.trim().isEmpty
                    ? 'Por favor ingresa la dirección'
                    : null,
              ),
              const SizedBox(height: 14),

              // Línea 2
              TextFormField(
                controller: _line2Ctrl,
                decoration: const InputDecoration(
                  labelText: 'Línea 2 (Opcional)',
                  hintText: 'Ej. Apto 502, Torre A, Oficina 3',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.apartment_outlined),
                ),
              ),
              const SizedBox(height: 14),

              // Zona y Ciudad
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _zoneCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Zona *',
                        hintText: 'Ej. Zona 10',
                        border: OutlineInputBorder(),
                      ),
                      validator: (val) => val == null || val.trim().isEmpty ? 'Requerido' : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _cityCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Ciudad *',
                        border: OutlineInputBorder(),
                      ),
                      validator: (val) => val == null || val.trim().isEmpty ? 'Requerido' : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Referencia
              TextFormField(
                controller: _referenceCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Punto de referencia',
                  hintText: 'Ej. Portón blanco frente al parque central',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.near_me_outlined),
                ),
              ),
              const SizedBox(height: 14),

              // Contacto y Teléfono
              TextFormField(
                controller: _contactCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nombre de contacto *',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (val) => val == null || val.trim().isEmpty ? 'Requerido' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Teléfono de contacto *',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                validator: (val) => val == null || val.trim().isEmpty ? 'Requerido' : null,
              ),
              const SizedBox(height: 12),

              // Switch predeterminada
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Marcar como dirección predeterminada'),
                subtitle: const Text('Se usará automáticamente en tus nuevas órdenes'),
                value: _isDefault,
                onChanged: (val) => setState(() => _isDefault = val),
              ),
              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: _save,
                  child: Text(
                    widget.address == null ? 'Guardar Dirección' : 'Actualizar Dirección',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
