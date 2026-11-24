import 'dart:typed_data';

import '../../core/result.dart';
import '../../domain/models/service_models.dart';

/// Contrato del repositorio de Servicios (páginas, servicios y solicitudes).
abstract class ServiceRepository {
  Future<Result<TemplateCatalog>> getTemplates();

  Future<Result<List<ServicePage>>> listMyPages();
  Future<Result<ServicePage>> getPage(int pageId);
  Future<Result<ServicePage>> createPage(PageDraft draft);
  Future<Result<ServicePage>> updatePage(int pageId, PageDraft draft);
  Future<Result<void>> deletePage(int pageId);

  Future<Result<ServiceOffering>> createOffering(int pageId, OfferingDraft draft);
  Future<Result<ServiceOffering>> updateOffering(int pageId, int offeringId, OfferingDraft draft);
  Future<Result<ServiceOffering>> setOfferingStatus(int pageId, int offeringId, {required bool published});
  Future<Result<void>> deleteOffering(int pageId, int offeringId);

  Future<Result<List<ServiceFeedItem>>> listFeed({int limit, int offset});

  Future<Result<ServiceRequestDetail>> createRequest(RequestDraft draft);
  Future<Result<RequestListPage>> listMyRequests({required RequestGroup group});
  Future<Result<RequestListPage>> listReceivedRequests({required RequestGroup group, int? pageId});
  Future<Result<ServiceRequestDetail>> getRequest(int id);
  Future<Result<ServiceRequestDetail>> runAction(
    int id,
    RequestAction action, {
    double? amount,
    String? note,
  });
  Future<Result<Uint8List>> downloadFile(int requestId, int fileId);
}
