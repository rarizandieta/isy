import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/errors/error_mapper.dart';
import '../../core/result.dart';
import '../../data/repositories/shopping_repository.dart';
import '../../domain/models/shopping_models.dart';
import 'address_form_view.dart';
import 'shopping_ui.dart';

/// "Mis Direcciones" (réplica del mock `AddressesScreen`). Con [selectMode] el
/// toque en una tarjeta devuelve la dirección (la usa el checkout).
class AddressesView extends StatefulWidget {
  const AddressesView({super.key, this.selectMode = false});
  final bool selectMode;

  @override
  State<AddressesView> createState() => _AddressesViewState();
}

class _AddressesViewState extends State<AddressesView> {
  List<BuyerAddress> _items = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await context.read<ShoppingRepository>().listAddresses();
    if (!mounted) return;
    setState(() {
      _loading = false;
      switch (result) {
        case Ok(:final value):
          _items = value;
          _error = null;
        case Err(:final failure):
          _error = messageFor(failure);
      }
    });
  }

  Future<void> _openForm([BuyerAddress? address]) async {
    final saved = await Navigator.push<BuyerAddress?>(
      context,
      MaterialPageRoute(builder: (_) => AddressFormView(address: address)),
    );
    if (saved == null || !mounted) return;
    // Desde el checkout, una dirección nueva queda elegida de una vez.
    if (widget.selectMode && address == null) {
      Navigator.pop(context, saved);
      return;
    }
    showSnack(context, address == null ? 'Dirección agregada' : 'Dirección actualizada');
    await _load();
  }

  Future<void> _setDefault(BuyerAddress a) async {
    final result = await context.read<ShoppingRepository>().setDefaultAddress(a.id);
    if (!mounted) return;
    switch (result) {
      case Ok():
        showSnack(context, '"${a.label}" es ahora tu dirección predeterminada');
        await _load();
      case Err(:final failure):
        showSnack(context, messageFor(failure));
    }
  }

  Future<void> _delete(BuyerAddress a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar dirección'),
        content: Text('¿Eliminar "${a.label}"? Los pedidos ya hechos conservan su dirección.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final result = await context.read<ShoppingRepository>().deleteAddress(a.id);
    if (!mounted) return;
    switch (result) {
      case Ok():
        showSnack(context, 'Dirección eliminada');
        await _load();
      case Err(:final failure):
        showSnack(context, messageFor(failure));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.selectMode ? 'Elige una dirección' : 'Mis Direcciones')),
      floatingActionButton: _items.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add_location_alt_outlined),
              label: const Text('Nueva dirección'),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? BigEmptyState(
                  icon: Icons.location_off_outlined,
                  title: _error == null ? 'No tienes direcciones guardadas' : 'No se pudieron cargar',
                  message: _error ??
                      'Agrega tu casa, oficina u otra dirección para recibir tus pedidos rápidamente.',
                  actionLabel: _error == null ? 'Agregar dirección' : 'Reintentar',
                  actionIcon: _error == null ? Icons.add_location_alt_outlined : Icons.refresh,
                  onAction: _error == null
                      ? () => _openForm()
                      : () {
                          setState(() => _loading = true);
                          _load();
                        },
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) => _AddressCard(
                      address: _items[i],
                      onTap: widget.selectMode ? () => Navigator.pop(context, _items[i]) : null,
                      onEdit: () => _openForm(_items[i]),
                      onDelete: () => _delete(_items[i]),
                      onMakeDefault: () => _setDefault(_items[i]),
                    ),
                  ),
                ),
    );
  }
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({
    required this.address,
    required this.onEdit,
    required this.onDelete,
    required this.onMakeDefault,
    this.onTap,
  });

  final BuyerAddress address;
  final VoidCallback? onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onMakeDefault;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final a = address;
    final muted = TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant);
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: a.isDefault ? kMoneyGreen.withValues(alpha: 0.5) : scheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: scheme.primaryContainer.withValues(alpha: 0.45),
                    child: Icon(a.addressType.icon, color: scheme.primary, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(a.label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                            if (a.isDefault) const DefaultPill(),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(a.fullAddress, style: const TextStyle(fontSize: 13.5)),
                        if (a.reference != null) Text('Ref: ${a.reference}', style: muted),
                        if (a.hasLocation) Text('Ubicación marcada en el mapa', style: muted),
                        Text('Contacto: ${a.contactName}${a.phone == null ? '' : ' · ${a.phone}'}', style: muted),
                      ],
                    ),
                  ),
                  if (onTap != null) Icon(Icons.chevron_right, color: scheme.primary),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  if (!a.isDefault)
                    TextButton.icon(
                      onPressed: onMakeDefault,
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: const Text('Hacer predeterminada'),
                    ),
                  const Spacer(),
                  IconButton(tooltip: 'Editar', onPressed: onEdit, icon: const Icon(Icons.edit_outlined)),
                  IconButton(
                    tooltip: 'Eliminar',
                    onPressed: onDelete,
                    icon: Icon(Icons.delete_outline, color: scheme.error),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
