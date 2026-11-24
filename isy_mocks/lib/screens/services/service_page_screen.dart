import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/chat_controller.dart';
import '../../data/service_controller.dart';
import '../../data/session_controller.dart';
import '../../models/mini_store.dart';
import '../../models/service_page.dart';
import '../../core/formatting.dart';
import '../chat/chat_screen.dart';
import 'service_offering_editor_screen.dart';
import 'service_page_editor_screen.dart';
import 'service_request_screen.dart';
import 'service_requests_screen.dart';
import 'service_widgets.dart';

/// Vitrina de un perfil de servicios. Vista de visitante o de dueño.
class ServicePageScreen extends StatelessWidget {
  final String pageId;

  const ServicePageScreen({super.key, required this.pageId});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ServiceController>();
    final session = context.watch<SessionController>();
    final page = controller.pageById(pageId);

    if (page == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Esta página ya no existe.')),
      );
    }

    final isOwner = session.profiles.any((p) => p.id == page.providerProfileId);
    final offerings = controller.offeringsOf(page.id, includeDrafts: isOwner);

    return Scaffold(
      floatingActionButton: isOwner
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => ServiceOfferingEditorScreen(pageId: page.id),
                ),
              ),
              backgroundColor: page.accent,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Servicio'),
            )
          : null,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _Cover(page: page, isOwner: isOwner),
          _Header(page: page, isOwner: isOwner),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                Icon(Icons.handyman_outlined, color: page.accent, size: 20),
                const SizedBox(width: 6),
                Text('Servicios',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          if (offerings.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  isOwner
                      ? 'Aún no tienes servicios. Toca "Servicio" para crear el primero.'
                      : 'Este proveedor aún no ha publicado servicios.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ),
            ),
          for (final o in offerings)
            _OfferingCard(page: page, offering: o, isOwner: isOwner),
          const SizedBox(height: 90),
        ],
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  final ServicePage page;
  final bool isOwner;
  const _Cover({required this.page, required this.isOwner});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 150,
      child: Stack(
        children: [
          Container(
            height: 120,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [page.accent, darkenColor(page.accent)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _RoundIcon(
                    icon: Icons.arrow_back,
                    tooltip: 'Volver',
                    onTap: () => Navigator.pop(context),
                  ),
                  if (isOwner)
                    _RoundIcon(
                      icon: Icons.tune,
                      tooltip: 'Personalizar página',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              ServicePageEditorScreen(pageId: page.id),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 16,
            bottom: 0,
            child: Container(
              height: 72,
              width: 72,
              decoration: BoxDecoration(
                color: page.accent,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                    color: Theme.of(context).colorScheme.surface, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(Icons.handyman, color: Colors.white, size: 36),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  const _RoundIcon(
      {required this.icon, required this.tooltip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.35),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        icon: Icon(icon, color: Colors.white),
        onPressed: onTap,
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final ServicePage page;
  final bool isOwner;
  const _Header({required this.page, required this.isOwner});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final newCount = context.watch<ServiceController>().newCountFor(page.id);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(page.name,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800)),
              ),
              _AvailabilityBadge(isAvailable: page.isAvailable),
            ],
          ),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: page.accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(page.category,
                style: TextStyle(
                    color: darkenColor(page.accent, .05),
                    fontSize: 12,
                    fontWeight: FontWeight.w600)),
          ),
          if (page.tagline.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('“${page.tagline}”',
                style: TextStyle(
                    fontStyle: FontStyle.italic,
                    color: scheme.onSurfaceVariant)),
          ],
          if (page.description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(page.description),
          ],
          const SizedBox(height: 12),
          InfoRow(icon: Icons.schedule, text: page.schedule),
          InfoRow(icon: Icons.place_outlined, text: page.zone),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in page.modes)
                SoftTag(icon: m.icon, label: m.label, color: page.accent),
              for (final p in page.payments)
                SoftTag(icon: p.icon, label: p.label, color: scheme.secondary),
            ],
          ),
          const SizedBox(height: 14),
          if (isOwner)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => ServicePageEditorScreen(pageId: page.id),
                      ),
                    ),
                    icon: const Icon(Icons.tune),
                    label: const Text('Personalizar'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: page.accent),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => ServiceRequestsScreen(pageId: page.id),
                      ),
                    ),
                    icon: Badge(
                      isLabelVisible: newCount > 0,
                      label: Text('$newCount'),
                      child: const Icon(Icons.inbox_outlined),
                    ),
                    label: const Text('Solicitudes'),
                  ),
                ),
              ],
            )
          else
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _contact(context, page),
                style: FilledButton.styleFrom(backgroundColor: page.accent),
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Contactar'),
              ),
            ),
          const Divider(height: 28),
        ],
      ),
    );
  }

  void _contact(BuildContext context, ServicePage page) {
    final conv = context
        .read<ChatController>()
        .ensureConversationWithStore(providerProfileOf(page));
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ChatScreen(conversationId: conv.id),
      ),
    );
  }
}

class _AvailabilityBadge extends StatelessWidget {
  final bool isAvailable;
  const _AvailabilityBadge({required this.isAvailable});

  @override
  Widget build(BuildContext context) {
    final color = isAvailable ? const Color(0xFF2E7D32) : const Color(0xFF9E9E9E);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 9, color: color),
          const SizedBox(width: 5),
          Text(isAvailable ? 'Disponible' : 'No disponible',
              style: TextStyle(
                  color: color, fontSize: 12, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _OfferingCard extends StatelessWidget {
  final ServicePage page;
  final ServiceOffering offering;
  final bool isOwner;
  const _OfferingCard(
      {required this.page, required this.offering, required this.isOwner});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final gradient = gradientForSeed(offering.imageSeed);
    final o = offering;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Card(
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: InkWell(
          onTap: () {
            if (isOwner) {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => ServiceOfferingEditorScreen(
                      pageId: page.id, existing: offering),
                ),
              );
            } else {
              _showOfferingSheet(context, page, offering);
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: LinearGradient(colors: gradient),
                  ),
                  child: Icon(o.flow.icon,
                      color: Colors.white.withValues(alpha: 0.9)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (o.isFeatured)
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Icon(Icons.star_rounded,
                                  size: 18, color: page.accent),
                            ),
                          Expanded(
                            child: Text(o.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 15)),
                          ),
                          if (!o.isPublished) const _DraftBadge(),
                        ],
                      ),
                      if (o.description.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(o.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 12.5, color: scheme.onSurfaceVariant)),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(o.priceText,
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: page.accent,
                                  fontSize: 14.5)),
                          if (o.durationText != null)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.timer_outlined,
                                    size: 14, color: scheme.onSurfaceVariant),
                                const SizedBox(width: 3),
                                Text(o.durationText!,
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: scheme.onSurfaceVariant)),
                              ],
                            ),
                          SoftTag(
                              icon: o.flow.icon,
                              label: o.flow.label,
                              color: scheme.secondary),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DraftBadge extends StatelessWidget {
  const _DraftBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.edit_note, color: Colors.white, size: 13),
          SizedBox(width: 3),
          Text('Borrador',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

void _showOfferingSheet(
    BuildContext context, ServicePage page, ServiceOffering o) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      final required = o.fields.where((f) => f.required).length;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(o.name,
                  style: Theme.of(ctx)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(o.priceText,
                  style: Theme.of(ctx).textTheme.headlineSmall?.copyWith(
                      color: page.accent, fontWeight: FontWeight.w800)),
              if (o.description.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(o.description),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SoftTag(icon: o.flow.icon, label: o.flow.label, color: page.accent),
                  if (o.durationText != null)
                    SoftTag(
                        icon: Icons.timer_outlined,
                        label: o.durationText!,
                        color: scheme.secondary),
                  if (o.fields.any((f) => f.type.isAttachment))
                    SoftTag(
                        icon: Icons.attach_file,
                        label: 'Adjuntas archivos',
                        color: scheme.secondary),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                switch (o.flow) {
                  ServiceFlow.booking =>
                    'Elige fecha y hora y el proveedor confirmará tu cita.',
                  ServiceFlow.quote =>
                    'Cuéntale lo que necesitas y recibirás un precio antes de aceptar.',
                  ServiceFlow.order =>
                    'Envía tu pedido y el proveedor lo confirmará.',
                },
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              if (required > 0) ...[
                const SizedBox(height: 4),
                Text('Te pediremos $required dato${required == 1 ? '' : 's'} obligatorio${required == 1 ? '' : 's'}.',
                    style: TextStyle(
                        fontSize: 12.5, color: scheme.onSurfaceVariant)),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: page.accent),
                  onPressed: page.isAvailable
                      ? () {
                          Navigator.pop(ctx);
                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => ServiceRequestScreen(
                                  pageId: page.id, offeringId: o.id),
                            ),
                          );
                        }
                      : null,
                  icon: Icon(o.flow.icon),
                  label: Text(page.isAvailable ? o.flow.cta : 'No disponible por ahora'),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
