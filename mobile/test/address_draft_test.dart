// Prueba unitaria pura de las coordenadas en el formulario de dirección.
import 'package:flutter_test/flutter_test.dart';
import 'package:isy/domain/models/shopping_models.dart';

void main() {
  group('AddressDraft: coordenadas', () {
    test('se envían con 7 decimales, el máximo que acepta el backend', () {
      final json = AddressDraft(latitude: 14.545512345678, longitude: -90.384098765432).toJson(editing: false);
      expect(json['latitude'], 14.5455123);
      expect(json['longitude'], -90.3840988);
    });

    test('sin ubicación, al crear se omiten y al editar viajan como null', () {
      final draft = AddressDraft();
      expect(draft.toJson(editing: false).containsKey('latitude'), isFalse);
      final editing = draft.toJson(editing: true);
      expect(editing.containsKey('latitude') && editing.containsKey('longitude'), isTrue);
      expect(editing['latitude'], isNull);
      expect(editing['longitude'], isNull);
    });

    test('editar una dirección conserva su ubicación', () {
      final address = BuyerAddress.fromJson({'id': 1, 'latitude': 14.5, 'longitude': -90.3});
      final json = AddressDraft.fromAddress(address).toJson(editing: true);
      expect(json['latitude'], 14.5);
      expect(json['longitude'], -90.3);
    });
  });
}
