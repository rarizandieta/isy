import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/shopping_repository.dart';
import '../../data/repositories/store_repository.dart';
import '../../domain/models/shopping_models.dart';
import 'addresses_view.dart';
import 'checkout_view_model.dart';
import 'order_success_view.dart';
import 'shopping_state.dart';
import 'shopping_ui.dart';

/// Checkout de un carrito (réplica del mock `CheckoutScreen`): tienda, dirección,
/// modalidad de entrega, método de pago, notas, resumen y "Confirmar Pedido".
/// Solo se ofrecen las entregas y pagos que la tienda tiene configurados.
class CheckoutView extends StatelessWidget {
  const CheckoutView({super.key, required this.cartId});
  final int cartId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => CheckoutViewModel(ctx.read<ShoppingRepository>(), ctx.read<StoreRepository>(), cartId),
      child: const _CheckoutScreen(),
    );
  }
}

class _CheckoutScreen extends StatelessWidget {
  const _CheckoutScreen();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<CheckoutViewModel>();
    final cart = vm.cart;
    if (vm.loading && cart == null) {
      return Scaffold(appBar: AppBar(title: const Text('Confirmar Pedido')), body: const Center(child: CircularProgressIndicator()));
    }
    if (cart == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Confirmar Pedido')),
        body: BigEmptyState(
          icon: Icons.error_outline,
          title: 'No se pudo abrir el carrito',
          message: vm.error ?? 'El carrito ya no existe.',
          actionLabel: 'Reintentar',
          onAction: vm.load,
        ),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Confirmar Pedido')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _StoreBox(cart: cart),
          if (!vm.storeOpen) ...[
            const SizedBox(height: 12),
            _Warning(text: 'La tienda está cerrada en este momento y no recibe pedidos.', color: scheme.error),
          ],
          if (vm.error != null) ...[
            const SizedBox(height: 12),
            _Warning(text: vm.error!, color: scheme.error),
          ],
          const SizedBox(height: 20),
          const SectionTitle('Modalidad de entrega'),
          _FulfillmentOptions(vm: vm),
          if (vm.needsAddress) ...[
            const SizedBox(height: 20),
            SectionTitle(
              'Dirección de entrega',
              trailing: TextButton(
                onPressed: () => _pickAddress(context),
                child: Text(vm.address == null ? 'Seleccionar' : 'Cambiar'),
              ),
            ),
            _AddressBox(address: vm.address, onPick: () => _pickAddress(context)),
          ],
          const SizedBox(height: 20),
          const SectionTitle('Método de pago'),
          _PaymentOptions(vm: vm, storeName: cart.storeName),
          const SizedBox(height: 20),
          const SectionTitle('Notas o instrucciones para el pedido'),
          TextField(
            maxLines: 2,
            maxLength: 500,
            decoration: const InputDecoration(hintText: 'Ej. Timbrar fuerte al llegar, dejar en recepción...'),
            onChanged: (v) => vm.notes = v,
          ),
          const SizedBox(height: 12),
          _Totals(vm: vm),
          const SizedBox(height: 24),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton(
          onPressed: vm.submitting ? null : () => _submit(context),
          child: vm.submitting
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
              : Text(
                  'Confirmar Pedido · ${formatQ(vm.total)}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
        ),
      ),
    );
  }

  Future<void> _pickAddress(BuildContext context) async {
    final vm = context.read<CheckoutViewModel>();
    final picked = await Navigator.push<BuyerAddress?>(
      context,
      MaterialPageRoute(builder: (_) => const AddressesView(selectMode: true)),
    );
    if (picked != null) vm.setAddress(picked);
  }

  Future<void> _submit(BuildContext context) async {
    final vm = context.read<CheckoutViewModel>();
    final shopping = context.read<ShoppingState>();
    final navigator = Navigator.of(context);
    final res = await vm.submit();
    if (!context.mounted) return;
    if (res.error != null) {
      showSnack(context, res.error!);
      await shopping.refresh();
      return;
    }
    shopping.onCheckedOut(vm.cartId);
    navigator.pushReplacement(MaterialPageRoute<void>(builder: (_) => OrderSuccessView(order: res.order!)));
  }
}

class _Warning extends StatelessWidget {
  const _Warning({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(color: color))),
        ],
      ),
    );
  }
}

class _StoreBox extends StatelessWidget {
  const _StoreBox({required this.cart});
  final Cart cart;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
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
                Text(cart.storeName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                Text(
                  '${cart.itemsCount} ${cart.itemsCount == 1 ? 'producto' : 'productos'}',
                  style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AddressBox extends StatelessWidget {
  const _AddressBox({required this.address, required this.onPick});
  final BuyerAddress? address;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final a = address;
    if (a == null) {
      return OutlinedCard(
        child: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.orange),
            const SizedBox(width: 10),
            const Expanded(child: Text('Selecciona una dirección de entrega')),
            TextButton(onPressed: onPick, child: const Text('Seleccionar')),
          ],
        ),
      );
    }
    return OutlinedCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(a.addressType.icon, color: scheme.primary, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(child: Text(a.label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                    if (a.isDefault) ...[const SizedBox(width: 6), const DefaultPill()],
                  ],
                ),
                const SizedBox(height: 3),
                Text(a.fullAddress, style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
                const SizedBox(height: 2),
                Text(
                  'Contacto: ${a.contactName}${a.phone == null ? '' : ' (${a.phone})'}',
                  style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FulfillmentOptions extends StatelessWidget {
  const _FulfillmentOptions({required this.vm});
  final CheckoutViewModel vm;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (vm.fulfillmentOptions.isEmpty) {
      return const OutlinedCard(child: Text('La tienda no tiene modalidades de entrega configuradas.'));
    }
    return OutlinedCard(
      padding: EdgeInsets.zero,
      child: RadioGroup<FulfillmentType>(
        groupValue: vm.fulfillment,
        onChanged: (f) {
          if (f != null) vm.setFulfillment(f);
        },
        child: Column(
          children: [
            for (final f in vm.fulfillmentOptions)
              RadioListTile<FulfillmentType>(
                value: f,
                secondary: Icon(f.icon, color: vm.fulfillment == f ? scheme.primary : null),
                title: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(child: Text(f.label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                    Text(
                      f.fee == 0 ? 'Gratis' : formatQ(f.fee),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: f.fee == 0 ? kMoneyGreen : scheme.onSurface,
                      ),
                    ),
                  ],
                ),
                subtitle: Text(f.description, style: const TextStyle(fontSize: 12)),
              ),
          ],
        ),
      ),
    );
  }
}

class _PaymentOptions extends StatelessWidget {
  const _PaymentOptions({required this.vm, required this.storeName});
  final CheckoutViewModel vm;
  final String storeName;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (vm.paymentOptions.isEmpty) {
      return const OutlinedCard(child: Text('La tienda no tiene métodos de pago configurados.'));
    }
    final needsRef = vm.payment == PaymentMethod.transfer || vm.payment == PaymentMethod.card;
    return OutlinedCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          RadioGroup<PaymentMethod>(
            groupValue: vm.payment,
            onChanged: (p) {
              if (p != null) vm.setPayment(p);
            },
            child: Column(
              children: [
                for (final m in vm.paymentOptions)
                  RadioListTile<PaymentMethod>(
                    value: m,
                    secondary: Icon(m.icon, color: vm.payment == m ? scheme.primary : null),
                    title: Text(m.label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    subtitle: Text(m.subtitle, style: const TextStyle(fontSize: 12)),
                  ),
              ],
            ),
          ),
          if (needsRef) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _PaymentHint(storeName: storeName),
                  const SizedBox(height: 10),
                  TextField(
                    maxLength: 120,
                    decoration: InputDecoration(
                      labelText: vm.payment == PaymentMethod.card ? 'Número de voucher' : 'Número de boleta o referencia',
                      helperText: 'Opcional: también puedes informarlo después desde el pedido.',
                    ),
                    onChanged: (v) => vm.reference = v,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PaymentHint extends StatelessWidget {
  const _PaymentHint({required this.storeName});
  final String storeName;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, size: 18, color: scheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Coordina los datos de pago con $storeName. La tienda verificará tu pago antes de confirmar el pedido.',
              style: TextStyle(fontSize: 11.5, color: scheme.onPrimaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({required this.vm});
  final CheckoutViewModel vm;

  @override
  Widget build(BuildContext context) {
    final f = vm.fulfillment;
    return OutlinedCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          AmountRow('Subtotal productos', formatQ(vm.cart?.subtotal ?? 0)),
          const SizedBox(height: 6),
          AmountRow(
            'Costo de envío${f == null ? '' : ' (${f.label})'}',
            vm.fee == 0 ? 'Gratis' : formatQ(vm.fee),
            valueColor: vm.fee == 0 ? kMoneyGreen : null,
            bold: vm.fee == 0,
          ),
          const Divider(height: 20),
          AmountRow('Total a pagar', formatQ(vm.total), big: true, valueColor: kMoneyGreen),
        ],
      ),
    );
  }
}
