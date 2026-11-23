import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/buyer_controller.dart';
import '../../models/buyer_address.dart';
import '../../models/cart.dart';
import '../../models/order.dart';
import 'address_management_screen.dart';
import 'order_success_screen.dart';

/// Pantalla de Checkout y Confirmación de Pedido.
class CheckoutScreen extends StatefulWidget {
  final Cart cart;

  const CheckoutScreen({super.key, required this.cart});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  FulfillmentType _fulfillment = FulfillmentType.delivery;
  BuyerPaymentMethod _paymentMethod = BuyerPaymentMethod.cash;
  final TextEditingController _notesCtrl = TextEditingController();
  final TextEditingController _transferRefCtrl = TextEditingController();
  bool _proofAttached = false;
  BuyerAddress? _selectedAddress;

  @override
  void initState() {
    super.initState();
    final buyer = context.read<BuyerController>();
    _selectedAddress = buyer.activeAddress;
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    _transferRefCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final buyer = context.watch<BuyerController>();
    final scheme = Theme.of(context).colorScheme;
    final cart = widget.cart;

    final currentAddress = _selectedAddress ?? buyer.activeAddress;
    final deliveryFee = _fulfillment.defaultFee;
    final subtotal = cart.subtotal;
    final total = subtotal + deliveryFee;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Confirmar Pedido'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Tienda
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: scheme.primaryContainer,
                    child: Icon(Icons.storefront_rounded, color: scheme.primary, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cart.storeName,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        Text(
                          '${cart.items.length} ${cart.items.length == 1 ? 'producto' : 'productos'}',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Sección 1: Dirección de entrega
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Dirección de entrega',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                TextButton(
                  onPressed: () async {
                    final res = await Navigator.push<BuyerAddress?>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AddressManagementScreen(selectMode: true),
                      ),
                    );
                    if (res != null) {
                      setState(() => _selectedAddress = res);
                    }
                  },
                  child: const Text('Cambiar'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: Colors.grey.shade200),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: currentAddress != null
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(currentAddress.addressType.icon, color: scheme.primary, size: 22),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      currentAddress.label,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                    if (currentAddress.isDefault) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.green.shade50,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          'Predeterminada',
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.green.shade700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  currentAddress.fullAddress,
                                  style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Contacto: ${currentAddress.contactName} (${currentAddress.phone})',
                                  style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded, color: Colors.orange),
                          const SizedBox(width: 10),
                          const Expanded(child: Text('Selecciona una dirección de entrega')),
                          TextButton(
                            onPressed: () async {
                              final res = await Navigator.push<BuyerAddress?>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const AddressManagementScreen(selectMode: true),
                                ),
                              );
                              if (res != null) {
                                setState(() => _selectedAddress = res);
                              }
                            },
                            child: const Text('Seleccionar'),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 20),

            // Sección 2: Modalidad de entrega
            const Text(
              'Modalidad de entrega',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: Colors.grey.shade200),
              ),
              child: Column(
                children: FulfillmentType.values.map((f) {
                  final isSelected = _fulfillment == f;
                  final feeText = f == FulfillmentType.pickup
                      ? 'Gratis'
                      : 'Q ${f.defaultFee.toStringAsFixed(2)}';

                  return RadioListTile<FulfillmentType>(
                    value: f,
                    groupValue: _fulfillment,
                    onChanged: (val) => setState(() => _fulfillment = val!),
                    secondary: Icon(f.icon, color: isSelected ? scheme.primary : null),
                    title: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(f.label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        Text(
                          feeText,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: f == FulfillmentType.pickup ? Colors.green.shade700 : scheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                    subtitle: Text(f.description, style: const TextStyle(fontSize: 12)),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 20),

            // Sección 3: Método de pago
            const Text(
              'Método de pago',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: Colors.grey.shade200),
              ),
              child: Column(
                children: [
                  ...BuyerPaymentMethod.values.map((m) {
                    final isSelected = _paymentMethod == m;
                    return RadioListTile<BuyerPaymentMethod>(
                      value: m,
                      groupValue: _paymentMethod,
                      onChanged: (val) => setState(() => _paymentMethod = val!),
                      secondary: Icon(m.icon, color: isSelected ? scheme.primary : null),
                      title: Text(m.label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      subtitle: Text(m.subtitle, style: const TextStyle(fontSize: 12)),
                    );
                  }),
                  if (_paymentMethod == BuyerPaymentMethod.transfer) ...[
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.info_outline, size: 18, color: Colors.blue.shade700),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Cuenta Monetaria BAM: 30-109283-1\nA nombre de: ${cart.storeName}',
                                    style: TextStyle(fontSize: 11.5, color: Colors.blue.shade900),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _transferRefCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Número de boleta o referencia',
                              border: OutlineInputBorder(),
                              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () {
                              setState(() => _proofAttached = !_proofAttached);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    _proofAttached
                                        ? 'Comprobante simulado adjuntado exitosamente'
                                        : 'Comprobante removido',
                                  ),
                                  duration: const Duration(seconds: 1),
                                ),
                              );
                            },
                            icon: Icon(_proofAttached ? Icons.check_circle : Icons.upload_file, size: 18),
                            label: Text(_proofAttached ? 'Comprobante adjunto ✓' : 'Adjuntar foto de boleta'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Sección 4: Instrucciones o Notas
            const Text(
              'Notas o instrucciones para el pedido',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'Ej. Timbrar fuerte al llegar, dejar en recepción...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 20),

            // Sección 5: Resumen de Totales
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: Colors.grey.shade200),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Subtotal productos'),
                        Text('Q ${subtotal.toStringAsFixed(2)}'),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Costo de envío (${_fulfillment.label})'),
                        Text(
                          deliveryFee == 0 ? 'Gratis' : 'Q ${deliveryFee.toStringAsFixed(2)}',
                          style: TextStyle(
                            color: deliveryFee == 0 ? Colors.green.shade700 : null,
                            fontWeight: deliveryFee == 0 ? FontWeight.bold : null,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total a pagar',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Q ${total.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF2E7D32),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 90),
          ],
        ),
      ),
      bottomSheet: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        decoration: BoxDecoration(
          color: scheme.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: SafeArea(
          child: SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              onPressed: () {
                final order = buyer.createOrder(
                  cart: cart,
                  fulfillmentType: _fulfillment,
                  paymentMethod: _paymentMethod,
                  deliveryAddress: currentAddress,
                  notes: _notesCtrl.text.trim().isNotEmpty ? _notesCtrl.text.trim() : null,
                  transactionReference: _transferRefCtrl.text.trim().isNotEmpty
                      ? _transferRefCtrl.text.trim()
                      : null,
                );

                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => OrderSuccessScreen(order: order),
                  ),
                );
              },
              child: Text(
                'Confirmar Pedido · Q ${total.toStringAsFixed(2)}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
