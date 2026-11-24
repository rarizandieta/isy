import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/service_repository.dart';
import '../../domain/models/service_models.dart';
import '../store/store_ui.dart' show formatPrice;
import 'service_page_view.dart';
import 'services_feed_view_model.dart';
import 'services_ui.dart';

/// Pestaña "Explorar": feed público de servicios publicados.
class ServicesFeedView extends StatelessWidget {
  const ServicesFeedView({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => ServicesFeedViewModel(ctx.read<ServiceRepository>()),
      child: const _Screen(),
    );
  }
}

class _Screen extends StatelessWidget {
  const _Screen();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ServicesFeedViewModel>();
    final items = vm.items;

    return Scaffold(
      appBar: AppBar(title: const Text('Explorar servicios')),
      body: vm.loading
          ? const Center(child: CircularProgressIndicator())
          : vm.error != null && items.isEmpty
              ? StateMessage(
                  icon: Icons.error_outline,
                  message: vm.error!,
                  actionLabel: 'Reintentar',
                  onAction: vm.refresh,
                )
              : RefreshIndicator(
                  onRefresh: vm.refresh,
                  child: items.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(
                              height: 320,
                              child: StateMessage(
                                icon: Icons.handyman_outlined,
                                message: 'Aún no hay servicios publicados.',
                              ),
                            ),
                          ],
                        )
                      : NotificationListener<ScrollNotification>(
                          onNotification: (n) {
                            if (n.metrics.pixels >= n.metrics.maxScrollExtent - 300) vm.loadMore();
                            return false;
                          },
                          child: ListView.builder(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            itemCount: items.length + (vm.loadingMore ? 1 : 0),
                            itemBuilder: (_, i) {
                              if (i >= items.length) {
                                return const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Center(child: CircularProgressIndicator()),
                                );
                              }
                              return _FeedCard(item: items[i]);
                            },
                          ),
                        ),
                ),
    );
  }
}

class _FeedCard extends StatelessWidget {
  const _FeedCard({required this.item});
  final ServiceFeedItem item;

  @override
  Widget build(BuildContext context) {
    final accent = parseHex(item.accentColor);
    final scheme = Theme.of(context).colorScheme;
    final price = item.priceLabel(formatPrice);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push<void>(
          context,
          MaterialPageRoute(builder: (_) => ServicePageView(pageId: item.pageId)),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 6, color: accent),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.pageName, style: TextStyle(color: accent, fontWeight: FontWeight.w600, fontSize: 12.5)),
                      const SizedBox(height: 2),
                      Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      if ((item.description ?? '').isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(item.description!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: scheme.onSurfaceVariant)),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (price.isNotEmpty) Text(price, style: TextStyle(color: accent, fontWeight: FontWeight.w800)),
                          SoftTag(icon: flowIcon(item.flow), label: item.flow.label, color: scheme.secondary),
                          if (item.category.isNotEmpty)
                            SoftTag(icon: Icons.category_outlined, label: item.category, color: scheme.secondary),
                        ],
                      ),
                    ],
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
