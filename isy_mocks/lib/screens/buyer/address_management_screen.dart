import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/buyer_controller.dart';
import '../../models/buyer_address.dart';
import 'address_form_screen.dart';

/// Pantalla para administrar las direcciones de entrega guardadas.
class AddressManagementScreen extends StatelessWidget {
  final bool selectMode;

  const AddressManagementScreen({super.key, this.selectMode = false});

  @override
  Widget build(BuildContext context) {
    final buyer = context.watch<BuyerController>();
    final scheme = Theme.of(context).colorScheme;
    final addresses = buyer.addresses;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis Direcciones'),
      ),
      body: addresses.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.location_off_outlined, size: 72, color: Colors.grey.shade400),
                    const SizedBox(height: 16),
                    const Text(
                      'No tienes direcciones guardadas',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Agrega tu casa, oficina u otra dirección para recibir tus pedidos rápidamente.',
                      style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => const AddressFormScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add_location_alt_outlined),
                      label: const Text('Agregar dirección'),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
              itemCount: addresses.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (ctx, i) {
                final addr = addresses[i];
                final isSelected = buyer.activeAddress?.id == addr.id;

                return Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: isSelected ? scheme.primary : Colors.grey.shade200,
                      width: isSelected ? 1.5 : 1.0,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      buyer.selectActiveAddress(addr);
                      if (selectMode) {
                        Navigator.pop(context, addr);
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: isSelected
                                    ? scheme.primaryContainer
                                    : Colors.grey.shade100,
                                child: Icon(
                                  addr.addressType.icon,
                                  color: isSelected ? scheme.primary : Colors.grey.shade700,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                addr.label,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (addr.isDefault) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.green.shade50,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Predeterminada',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.green.shade700,
                                    ),
                                  ),
                                ),
                              ],
                              const Spacer(),
                              if (isSelected)
                                Icon(Icons.check_circle, color: scheme.primary, size: 20),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            addr.fullAddress,
                            style: const TextStyle(fontSize: 13.5, height: 1.3),
                          ),
                          if (addr.reference != null && addr.reference!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Ref: ${addr.reference}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                          const SizedBox(height: 4),
                          Text(
                            'Contacto: ${addr.contactName} (${addr.phone})',
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                          ),
                          const Divider(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (!addr.isDefault)
                                TextButton(
                                  onPressed: () => buyer.setDefaultAddress(addr.id),
                                  child: const Text('Hacer predeterminada'),
                                ),
                              IconButton(
                                tooltip: 'Editar',
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) => AddressFormScreen(address: addr),
                                    ),
                                  );
                                },
                              ),
                              IconButton(
                                tooltip: 'Eliminar',
                                icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                                onPressed: () => buyer.deleteAddress(addr.id),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const AddressFormScreen(),
            ),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('Nueva dirección'),
      ),
    );
  }
}
