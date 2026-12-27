// Prueba unitaria de la búsqueda del feed (sin red: repositorio falso).
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:isy/core/result.dart';
import 'package:isy/data/repositories/store_repository.dart';
import 'package:isy/domain/models/feed_item.dart';
import 'package:isy/ui/home/feed_view_model.dart';

class _FakeStore implements StoreRepository {
  final List<String> queries = [];
  final Map<String, Completer<void>> gates = {};

  @override
  Future<Result<FeedPage>> listFeed({int limit = 20, int offset = 0, String query = ''}) async {
    queries.add(query);
    await gates[query]?.future;
    return Ok(FeedPage.fromJson({
      'items': [
        {'id': 1, 'name': 'Producto de "$query"', 'store': {'id': 7, 'name': 'Tienda'}},
      ],
      'stores': [
        if (query.isNotEmpty) {'id': 7, 'name': 'Tienda', 'productCount': 3},
      ],
      'total': 1,
    }));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('espera a que se deje de escribir y busca una sola vez', (t) async {
    final store = _FakeStore();
    final vm = FeedViewModel(store);
    await t.pump();
    vm.search('c');
    vm.search('ca');
    vm.search('café ');
    await t.pump(const Duration(milliseconds: 400));
    expect(store.queries, ['', 'café']);
    expect(vm.query, 'café');
    expect(vm.stores.single.count, 3);
    vm.search('');
    await t.pump(const Duration(milliseconds: 1));
    expect(vm.query, '');
    expect(vm.stores, isEmpty);
    vm.dispose();
  });

  testWidgets('descarta la respuesta tardía de una búsqueda anterior', (t) async {
    final store = _FakeStore()..gates['lenta'] = Completer<void>();
    final vm = FeedViewModel(store);
    await t.pump();
    vm.search('lenta');
    await t.pump(const Duration(milliseconds: 400));
    vm.search('nueva');
    await t.pump(const Duration(milliseconds: 400));
    store.gates['lenta']!.complete();
    await t.pump();
    expect(vm.query, 'nueva');
    expect(vm.items.single.product.name, 'Producto de "nueva"');
    vm.dispose();
  });
}
