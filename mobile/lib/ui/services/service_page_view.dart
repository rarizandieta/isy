import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/service_repository.dart';
import '../../domain/models/service_models.dart';
import '../shared/storefront_widgets.dart';
import '../store/store_ui.dart' show formatPrice;
import 'service_offering_editor_view.dart';
import 'service_page_editor_view.dart';
import 'service_page_view_model.dart';
import 'service_request_form_view.dart';
import 'service_requests_view.dart';
import 'services_ui.dart';

/// Página de servicios. Misma estructura que la vitrina de la Mini Tienda: sin
/// AppBar, con portada + logo, datos en carrusel y el listado debajo. Para el
/// dueño (perfil activo = proveedor) muestra todos sus servicios con controles
/// de edición; para cualquier otro, solo lo publicado y el acceso a solicitar.
class ServicePageView extends StatelessWidget {
  const ServicePageView({super.key, required this.pageId});
  final int pageId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => ServicePageViewModel(ctx.read<ServiceRepository>(), pageId),
      child: const _PageScreen(),
    );
  }
}

class _PageScreen extends StatelessWidget {
  const _PageScreen();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ServicePageViewModel>();
    final page = vm.page;

    if (page == null) {
      return Scaffold(
        appBar: AppBar(),
        body: vm.loading
            ? const Center(child: CircularProgressIndicator())
            : StateMessage(
                icon: Icons.error_outline,
                message: vm.error ?? 'No se pudo cargar la página.',
                actionLabel: 'Reintentar',
                onAction: vm.load,
              ),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final accent = parseHex(page.accentColor);
    final owner = page.isOwner;
    final offerings = owner ? page.offerings : page.offerings.where((o) => o.isPublished).toList();

    return Scaffold(
      floatingActionButton: owner
          ? FloatingActionButton.extended(
              onPressed: () => _openOfferingEditor(context, page),
              backgroundColor: accent,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Servicio'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: vm.load,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            StorefrontCover(
              coverUrl: page.coverUrl,
              logoUrl: page.logoUrl,
              accent: accent,
              logoIcon: Icons.handyman,
              categoryLabel: page.category,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          page.name,
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusBadge(
                        active: page.isAvailable,
                        activeLabel: 'Disponible',
                        inactiveLabel: 'No disponible',
                      ),
                    ],
                  ),
                  if ((page.tagline ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      '"${page.tagline!.trim()}"',
                      style: TextStyle(fontStyle: FontStyle.italic, color: scheme.onSurfaceVariant),
                    ),
                  ],
                  if ((page.description ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(page.description!.trim()),
                  ],
                  const SizedBox(height: 16),
                  InfoCarousel(panels: _panels(page), accent: accent),
                  if (owner) ...[
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: () => _personalize(context, page),
                      icon: const Icon(Icons.tune),
                      label: const Text('Personalizar página'),
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(50),
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => _openRequests(context, page),
                      icon: Badge(
                        isLabelVisible: page.stats.newRequestCount > 0,
                        label: Text('${page.stats.newRequestCount}'),
                        child: const Icon(Icons.inbox_outlined),
                      ),
                      label: const Text('Solicitudes recibidas'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: accent,
                        minimumSize: const Size.fromHeight(50),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const StorefrontSectionLabel('Servicios'),
                  const SizedBox(height: 10),
                  if (offerings.isEmpty)
                    StorefrontEmpty(
                      icon: Icons.handyman_outlined,
                      title: owner ? 'Aún no has agregado servicios' : 'Aún no hay servicios publicados',
                      hint: owner ? 'Toca "Servicio" para crear el primero.' : 'Vuelve más tarde.',
                    )
                  else
                    for (final o in offerings) _OfferingCard(page: page, offering: o, accent: accent, owner: owner),
                ],
              ),
            ),
            const SizedBox(height: 88), // espacio para el FAB
          ],
        ),
      ),
    );
  }

  /// Datos de la página, una categoría por tarjeta del carrusel (como la tienda).
  static List<InfoPanel> _panels(ServicePage page) => [
        if ((page.schedule ?? '').trim().isNotEmpty)
          InfoPanel(
            icon: Icons.schedule,
            title: 'Horario',
            chips: [(Icons.schedule, page.schedule!.trim())],
          ),
        if (page.modes.isNotEmpty)
          InfoPanel(
            icon: Icons.home_repair_service_outlined,
            title: 'Modalidades de atención',
            chips: [for (final m in page.modes) (modeIcon(m), m.label)],
          ),
        if (page.paymentMethods.isNotEmpty)
          InfoPanel(
            icon: Icons.account_balance_wallet_outlined,
            title: 'Opciones de pago',
            chips: [for (final p in page.paymentMethods) (paymentIcon(p), p.label)],
          ),
        // Cobertura de entrega (solo a domicilio). Si la página aún tiene el texto libre
        // anterior y no ha elegido zonas, se muestra ese texto.
        if (page.modes.contains(ServiceMode.atClient) && page.coverageSummary.isNotEmpty)
          InfoPanel(
            icon: Icons.map_outlined,
            title: 'Zona de cobertura',
            chips: [for (final label in page.coverageSummary) (Icons.place_outlined, label)],
          )
        else if ((page.zone ?? '').trim().isNotEmpty)
          InfoPanel(
            icon: Icons.map_outlined,
            title: 'Zona de cobertura',
            chips: [(Icons.place_outlined, page.zone!.trim())],
          ),
      ];

  static Future<void> _personalize(BuildContext context, ServicePage page) async {
    final vm = context.read<ServicePageViewModel>();
    final res = await Navigator.push<Object?>(
      context,
      MaterialPageRoute(builder: (_) => ServicePageEditorView(page: page)),
    );
    if (!context.mounted) return;
    // 'deleted': la página se eliminó desde el editor.
    if (res == 'deleted') {
      Navigator.pop(context, 'deleted');
    } else {
      await vm.load();
    }
  }

  static Future<void> _openRequests(BuildContext context, ServicePage page) async {
    final vm = context.read<ServicePageViewModel>();
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => ServiceRequestsView.received(pageId: page.id)),
    );
    await vm.load();
  }

  static Future<void> _openOfferingEditor(BuildContext context, ServicePage page, [ServiceOffering? o]) async {
    final vm = context.read<ServicePageViewModel>();
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => ServiceOfferingEditorView(page: page, offering: o)),
    );
    await vm.load();
  }
}

class _OfferingCard extends StatelessWidget {
  const _OfferingCard({required this.page, required this.offering, required this.accent, required this.owner});
  final ServicePage page;
  final ServiceOffering offering;
  final Color accent;
  final bool owner;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final o = offering;
    final price = o.priceLabel(formatPrice);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: owner ? () => _PageScreen._openOfferingEditor(context, page, o) : () => _request(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Icon(flowIcon(o.flow), size: 17, color: accent),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      o.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (owner)
                    PopupMenuButton<String>(
                      onSelected: (v) => _menu(context, v),
                      itemBuilder: (_) => [
                        PopupMenuItem(value: 'toggle', child: Text(o.isPublished ? 'Ocultar' : 'Publicar')),
                        const PopupMenuItem(value: 'edit', child: Text('Editar')),
                        const PopupMenuItem(value: 'delete', child: Text('Eliminar')),
                      ],
                    )
                  else
                    const SizedBox(width: 8),
                ],
              ),
              if (o.isFeatured || (owner && !o.isPublished)) ...[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (o.isFeatured) PillChip(icon: Icons.star, label: 'Destacado', color: accent),
                      if (owner && !o.isPublished)
                        PillChip(icon: Icons.edit_note, label: 'Borrador', color: Colors.grey.shade700),
                    ],
                  ),
                ),
              ],
              if ((o.description ?? '').isNotEmpty) ...[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    o.description!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (price.isNotEmpty)
                      Text(price, style: TextStyle(color: accent, fontWeight: FontWeight.w700)),
                    SoftTag(icon: flowIcon(o.flow), label: o.flow.label, color: scheme.secondary),
                    if (o.durationMinutes != null)
                      SoftTag(icon: Icons.timer_outlined, label: '${o.durationMinutes} min', color: scheme.secondary),
                  ],
                ),
              ),
              if (!owner) ...[
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.white),
                      onPressed: page.isAvailable ? () => _request(context) : null,
                      child: Text(switch (o.flow) {
                        ServiceFlow.booking => 'Agendar',
                        ServiceFlow.quote => 'Pedir cotización',
                        ServiceFlow.order => 'Hacer pedido',
                      }),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _request(BuildContext context) {
    Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => ServiceRequestFormView(page: page, offering: offering)),
    );
  }

  Future<void> _menu(BuildContext context, String action) async {
    final vm = context.read<ServicePageViewModel>();
    switch (action) {
      case 'edit':
        await _PageScreen._openOfferingEditor(context, page, offering);
      case 'toggle':
        final err = await vm.setPublished(offering, !offering.isPublished);
        if (err != null && context.mounted) showSnack(context, err);
      case 'delete':
        final ok = await confirm(
          context,
          title: 'Eliminar servicio',
          message: '¿Eliminar "${offering.name}"? Esta acción no se puede deshacer.',
          confirmLabel: 'Eliminar',
        );
        if (!ok) return;
        final err = await vm.deleteOffering(offering);
        if (err != null && context.mounted) showSnack(context, err);
    }
  }
}
