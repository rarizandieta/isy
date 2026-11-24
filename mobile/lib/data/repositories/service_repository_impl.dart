import 'dart:typed_data';

import '../../core/result.dart';
import '../../domain/failure.dart';
import '../../domain/models/service_models.dart';
import '../api_exception.dart';
import '../services/servicios_api.dart';
import 'auth_repository.dart';
import 'service_repository.dart';

/// Implementación del repositorio de Servicios. Toma el access token del
/// [AuthRepository] y delega en [ServiciosApi].
class ServiceRepositoryImpl implements ServiceRepository {
  ServiceRepositoryImpl(this._api, this._auth);

  final ServiciosApi _api;
  final AuthRepository _auth;

  @override
  Future<Result<TemplateCatalog>> getTemplates() => _guard((t) => _api.getTemplates(t));

  @override
  Future<Result<List<ServicePage>>> listMyPages() => _guard((t) => _api.listMyPages(t));

  @override
  Future<Result<ServicePage>> getPage(int pageId) => _guard((t) => _api.getPage(t, pageId));

  @override
  Future<Result<ServicePage>> createPage(PageDraft draft) => _guard((t) => _api.createPage(t, draft));

  @override
  Future<Result<ServicePage>> updatePage(int pageId, PageDraft draft) =>
      _guard((t) => _api.updatePage(t, pageId, draft));

  @override
  Future<Result<void>> deletePage(int pageId) => _guard((t) => _api.deletePage(t, pageId));

  @override
  Future<Result<ServiceOffering>> createOffering(int pageId, OfferingDraft draft) =>
      _guard((t) => _api.createOffering(t, pageId, draft));

  @override
  Future<Result<ServiceOffering>> updateOffering(int pageId, int offeringId, OfferingDraft draft) =>
      _guard((t) => _api.updateOffering(t, pageId, offeringId, draft));

  @override
  Future<Result<ServiceOffering>> setOfferingStatus(int pageId, int offeringId, {required bool published}) =>
      _guard((t) => _api.setOfferingStatus(t, pageId, offeringId, published: published));

  @override
  Future<Result<void>> deleteOffering(int pageId, int offeringId) =>
      _guard((t) => _api.deleteOffering(t, pageId, offeringId));

  @override
  Future<Result<List<ServiceFeedItem>>> listFeed({int limit = 20, int offset = 0}) =>
      _guard((t) => _api.listFeed(t, limit: limit, offset: offset));

  @override
  Future<Result<ServiceRequestDetail>> createRequest(RequestDraft draft) =>
      _guard((t) => _api.createRequest(t, draft));

  @override
  Future<Result<RequestListPage>> listMyRequests({required RequestGroup group}) =>
      _guard((t) => _api.listMyRequests(t, group: group));

  @override
  Future<Result<RequestListPage>> listReceivedRequests({required RequestGroup group, int? pageId}) =>
      _guard((t) => _api.listReceivedRequests(t, group: group, pageId: pageId));

  @override
  Future<Result<ServiceRequestDetail>> getRequest(int id) => _guard((t) => _api.getRequest(t, id));

  @override
  Future<Result<ServiceRequestDetail>> runAction(
    int id,
    RequestAction action, {
    double? amount,
    String? note,
  }) =>
      _guard((t) => _api.runAction(t, id, action, amount: amount, note: note));

  @override
  Future<Result<Uint8List>> downloadFile(int requestId, int fileId) =>
      _guard((t) => _api.downloadFile(t, requestId, fileId));

  Future<Result<T>> _guard<T>(Future<T> Function(String token) action) async {
    final token = _auth.accessToken;
    if (token == null) return Err<T>(const Failure(FailureKind.unknown, 'Tu sesión expiró. Inicia sesión de nuevo.'));
    try {
      return Ok<T>(await action(token));
    } catch (e) {
      return Err<T>(_failureOf(e));
    }
  }

  /// Los 400/403/404/409/413/415 de Servicios traen un mensaje en español del
  /// backend: se muestra tal cual. (No se usa `failureFromError`: ese mapea
  /// 401/409 a textos propios del login/registro.)
  Failure _failureOf(Object e) {
    if (e is ApiException) {
      if (e.statusCode == 401) {
        return const Failure(FailureKind.unknown, 'Tu sesión expiró. Inicia sesión de nuevo.');
      }
      return Failure(FailureKind.unknown, e.message);
    }
    if (e is NetworkException) return Failure(FailureKind.network, e.message);
    return const Failure(FailureKind.unknown);
  }
}
