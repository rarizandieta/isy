import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../domain/models/service_models.dart';
import '../api_exception.dart';
import 'json_api.dart';

/// Cliente de la API del microservicio `servicios` (vía gateway). El gateway
/// valida el token e inyecta `x-user-id` / `x-profile-id` / `x-profile-type`;
/// por eso ningún body lleva el id del perfil.
class ServiciosApi extends JsonApi {
  ServiciosApi({super.client, super.baseUrl});

  /// Subida multipart más generosa que el timeout JSON (hasta 25 MB).
  static const Duration _uploadTimeout = Duration(seconds: 90);

  List<T> _list<T>(dynamic decoded, T Function(Map<String, dynamic>) f) => decoded is List
      ? decoded.whereType<Map<String, dynamic>>().map(f).toList()
      : <T>[];

  // --- Catálogo de arranque ---

  Future<TemplateCatalog> getTemplates(String token) async {
    final json = await sendJson(() => httpClient.get(uri('/service-templates'), headers: bearer(token)));
    return TemplateCatalog.fromJson(json);
  }

  // --- Páginas ---

  /// GET /service-pages/mine -> páginas del perfil activo (service_provider).
  Future<List<ServicePage>> listMyPages(String token) async {
    final decoded = await sendRaw(() => httpClient.get(uri('/service-pages/mine'), headers: bearer(token)));
    return _list(decoded, ServicePage.fromJson);
  }

  Future<ServicePage> getPage(String token, int pageId) async {
    final json = await sendJson(() => httpClient.get(uri('/service-pages/$pageId'), headers: bearer(token)));
    return ServicePage.fromJson(json);
  }

  Future<ServicePage> createPage(String token, PageDraft draft) async {
    final json = await sendJson(
      () => httpClient.post(
        uri('/service-pages'),
        headers: bearerJson(token),
        body: jsonEncode(draft.toJson(create: true)),
      ),
    );
    return ServicePage.fromJson(json);
  }

  Future<ServicePage> updatePage(String token, int pageId, PageDraft draft) async {
    final json = await sendJson(
      () => httpClient.patch(
        uri('/service-pages/$pageId'),
        headers: bearerJson(token),
        body: jsonEncode(draft.toJson()),
      ),
    );
    return ServicePage.fromJson(json);
  }

  Future<void> deletePage(String token, int pageId) async {
    await sendRaw(
      () => httpClient.delete(uri('/service-pages/$pageId'), headers: bearer(token)),
      expectBody: false,
    );
  }

  // --- Servicios (offerings) ---

  Future<ServiceOffering> createOffering(String token, int pageId, OfferingDraft draft) async {
    final json = await sendJson(
      () => httpClient.post(
        uri('/service-pages/$pageId/offerings'),
        headers: bearerJson(token),
        body: jsonEncode(draft.toJson()),
      ),
    );
    return ServiceOffering.fromJson(json);
  }

  Future<ServiceOffering> updateOffering(
    String token,
    int pageId,
    int offeringId,
    OfferingDraft draft,
  ) async {
    final json = await sendJson(
      () => httpClient.patch(
        uri('/service-pages/$pageId/offerings/$offeringId'),
        headers: bearerJson(token),
        body: jsonEncode(draft.toJson()),
      ),
    );
    return ServiceOffering.fromJson(json);
  }

  /// Cambio rápido de estado (publicar/ocultar) sin tocar el formulario.
  Future<ServiceOffering> setOfferingStatus(
    String token,
    int pageId,
    int offeringId, {
    required bool published,
  }) async {
    final json = await sendJson(
      () => httpClient.patch(
        uri('/service-pages/$pageId/offerings/$offeringId'),
        headers: bearerJson(token),
        body: jsonEncode({'status': published ? 'published' : 'draft'}),
      ),
    );
    return ServiceOffering.fromJson(json);
  }

  Future<void> deleteOffering(String token, int pageId, int offeringId) async {
    await sendRaw(
      () => httpClient.delete(uri('/service-pages/$pageId/offerings/$offeringId'), headers: bearer(token)),
      expectBody: false,
    );
  }

  // --- Feed público ---

  /// GET /service-feed -> `{items, total, limit, offset}` (igual que /feed de ministores).
  Future<ServiceFeedPage> listFeed(String token, {int limit = 20, int offset = 0}) async {
    final json = await sendJson(
      () => httpClient.get(uri('/service-feed?limit=$limit&offset=$offset'), headers: bearer(token)),
    );
    return ServiceFeedPage.fromJson(json);
  }

  // --- Solicitudes ---

  /// POST /service-requests. Sin archivos viaja como JSON; con archivos, como
  /// multipart: parte `payload` (JSON) + una parte por archivo, nombrada con el
  /// id del campo.
  Future<ServiceRequestDetail> createRequest(String token, RequestDraft draft) async {
    final hasFiles = draft.answers.any((a) => a.files.isNotEmpty);
    if (!hasFiles) {
      final json = await sendJson(
        () => httpClient.post(
          uri('/service-requests'),
          headers: bearerJson(token),
          body: jsonEncode(draft.toJson()),
        ),
      );
      return ServiceRequestDetail.fromJson(json);
    }

    final json = await _sendMultipart(token, draft);
    return ServiceRequestDetail.fromJson(json);
  }

  Future<Map<String, dynamic>> _sendMultipart(String token, RequestDraft draft) async {
    final req = http.MultipartRequest('POST', uri('/service-requests'))
      ..headers.addAll(bearer(token))
      ..fields['payload'] = jsonEncode(draft.toJson());
    for (final a in draft.answers) {
      for (final f in a.files) {
        req.files.add(http.MultipartFile.fromBytes('${a.fieldId}', f.bytes, filename: f.fileName));
      }
    }

    final http.Response res;
    try {
      final streamed = await httpClient.send(req).timeout(_uploadTimeout);
      res = await http.Response.fromStream(streamed).timeout(_uploadTimeout);
    } catch (_) {
      throw const NetworkException(
        'No se pudo enviar la solicitud. Verifica tu conexión e inténtalo de nuevo.',
      );
    }
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final decoded = jsonDecode(res.body);
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    }
    throw ApiException(res.statusCode, _messageOf(res));
  }

  Future<RequestListPage> listMyRequests(
    String token, {
    required RequestGroup group,
    int limit = 30,
    int offset = 0,
  }) async {
    final json = await sendJson(
      () => httpClient.get(
        uri('/service-requests/mine?group=${group.wire}&limit=$limit&offset=$offset'),
        headers: bearer(token),
      ),
    );
    return RequestListPage.fromJson(json);
  }

  Future<RequestListPage> listReceivedRequests(
    String token, {
    required RequestGroup group,
    int? pageId,
    int limit = 30,
    int offset = 0,
  }) async {
    final extra = pageId == null ? '' : '&pageId=$pageId';
    final json = await sendJson(
      () => httpClient.get(
        uri('/service-requests/received?group=${group.wire}&limit=$limit&offset=$offset$extra'),
        headers: bearer(token),
      ),
    );
    return RequestListPage.fromJson(json);
  }

  Future<ServiceRequestDetail> getRequest(String token, int id) async {
    final json = await sendJson(() => httpClient.get(uri('/service-requests/$id'), headers: bearer(token)));
    return ServiceRequestDetail.fromJson(json);
  }

  Future<ServiceRequestDetail> runAction(
    String token,
    int id,
    RequestAction action, {
    double? amount,
    String? note,
  }) async {
    final body = <String, dynamic>{
      'amount': ?amount,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    };
    final json = await sendJson(
      () => httpClient.post(
        uri('/service-requests/$id/actions/${action.wire}'),
        headers: bearerJson(token),
        body: jsonEncode(body),
      ),
    );
    return ServiceRequestDetail.fromJson(json);
  }

  /// Descarga un adjunto (requiere Bearer, por eso no se usa Image.network).
  Future<Uint8List> downloadFile(String token, int requestId, int fileId) async {
    final http.Response res;
    try {
      res = await httpClient
          .get(uri('/service-requests/$requestId/files/$fileId'), headers: bearer(token))
          .timeout(_uploadTimeout);
    } catch (_) {
      throw const NetworkException('No se pudo descargar el archivo.');
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return res.bodyBytes;
    throw ApiException(res.statusCode, _messageOf(res));
  }

  String _messageOf(http.Response res) {
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map && decoded['message'] != null) {
        final msg = decoded['message'];
        return msg is List ? msg.join('\n') : msg.toString();
      }
    } catch (_) {}
    return 'Error ${res.statusCode}';
  }
}
