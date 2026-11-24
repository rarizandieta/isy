import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../store/store_ui.dart' show MediaImage, mediaAbsoluteUrl;

/// Selección de imágenes de identidad (portada y logo) compartida por los
/// editores. Mismo comportamiento que el editor de Mini Tienda: se elige de
/// cámara o galería, se reescala/recomprime y viaja como data URI base64 dentro
/// del JSON del recurso (el backend la guarda y devuelve una URL relativa).

/// Tope local (el backend rechaza más de 3 MB).
const int kMaxIdentityImageBytes = 3 * 1024 * 1024;

/// Pregunta el origen (cámara o galería), reescala la imagen y devuelve un data
/// URI base64, o null si el usuario cancela o la imagen no es válida (en cuyo
/// caso ya mostró el aviso).
Future<String?> pickIdentityImage(
  BuildContext context, {
  required bool isCover,
  ImagePicker? picker,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Tomar foto'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Elegir de la galería'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (source == null) return null;

  try {
    final XFile? file = await (picker ?? ImagePicker()).pickImage(
      source: source,
      // Acota el tamaño (galería y cámara): se reescala y recomprime a JPEG para
      // quedar muy por debajo del tope del backend.
      maxWidth: isCover ? 1280 : 640,
      maxHeight: isCover ? 1280 : 640,
      imageQuality: 70,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    if (bytes.lengthInBytes > kMaxIdentityImageBytes) {
      messenger.showSnackBar(
        const SnackBar(content: Text('La imagen es muy grande (máx. 3 MB). Intenta con otra.')),
      );
      return null;
    }
    final mime = file.mimeType ?? 'image/jpeg';
    return 'data:$mime;base64,${base64Encode(bytes)}';
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('No se pudo seleccionar la imagen.')));
    return null;
  }
}

/// Bytes de un data URI base64 (o null si no aplica).
Uint8List? bytesFromDataUri(String? dataUri) {
  if (dataUri == null || dataUri.isEmpty) return null;
  final comma = dataUri.indexOf(',');
  final base64Part = comma >= 0 ? dataUri.substring(comma + 1) : dataUri;
  try {
    return base64Decode(base64Part);
  } catch (_) {
    return null;
  }
}

/// Selectores de imagen de portada (banner) y logo (círculo). Idénticos a los del
/// editor de Mini Tienda: muestran la previsualización, permiten elegir de la
/// galería/cámara y quitar la imagen. [logoIcon] es el ícono del perfil.
class IdentityPickers extends StatelessWidget {
  const IdentityPickers({
    super.key,
    required this.logoIcon,
    required this.coverExistingUrl,
    required this.coverPickedBytes,
    required this.coverRemoved,
    required this.logoExistingUrl,
    required this.logoPickedBytes,
    required this.logoRemoved,
    required this.onPickCover,
    required this.onPickLogo,
    required this.onRemoveCover,
    required this.onRemoveLogo,
  });

  final IconData logoIcon;
  final String? coverExistingUrl;
  final Uint8List? coverPickedBytes;
  final bool coverRemoved;
  final String? logoExistingUrl;
  final Uint8List? logoPickedBytes;
  final bool logoRemoved;
  final VoidCallback onPickCover;
  final VoidCallback onPickLogo;
  final VoidCallback onRemoveCover;
  final VoidCallback onRemoveLogo;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    // Portada: nueva selección (memoria) > existente (URL) > placeholder.
    final bool hasCover = coverPickedBytes != null || (!coverRemoved && coverExistingUrl != null);
    Widget coverChild;
    if (coverPickedBytes != null) {
      coverChild = Image.memory(coverPickedBytes!, fit: BoxFit.cover);
    } else if (!coverRemoved && coverExistingUrl != null) {
      coverChild = MediaImage(url: coverExistingUrl, fit: BoxFit.cover);
    } else {
      coverChild = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.add_photo_alternate_outlined, color: scheme.onSurfaceVariant),
          const SizedBox(height: 6),
          Text('Foto de portada', style: TextStyle(color: scheme.onSurfaceVariant)),
        ],
      );
    }

    // Logo: selección (memoria) > existente (URL) > sin imagen.
    ImageProvider? logoProvider;
    if (logoPickedBytes != null) {
      logoProvider = MemoryImage(logoPickedBytes!);
    } else if (!logoRemoved && logoExistingUrl != null) {
      final abs = mediaAbsoluteUrl(logoExistingUrl);
      if (abs != null) logoProvider = NetworkImage(abs);
    }
    final bool hasLogo = logoProvider != null;

    return SizedBox(
      height: 168,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Portada (banner).
          GestureDetector(
            onTap: onPickCover,
            child: Container(
              height: 132,
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: coverChild,
            ),
          ),
          if (hasCover)
            Positioned(
              top: 6,
              right: 6,
              child: _RemoveBadge(onTap: onRemoveCover),
            ),
          // Logo / foto de perfil (círculo) que solapa el banner.
          Positioned(
            left: 16,
            bottom: 0,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                GestureDetector(
                  onTap: onPickLogo,
                  child: CircleAvatar(
                    radius: 38,
                    backgroundColor: scheme.surfaceContainerHighest,
                    foregroundImage: logoProvider,
                    child: !hasLogo ? Icon(logoIcon, color: scheme.onSurfaceVariant) : null,
                  ),
                ),
                // Badge de cámara/editar (abajo-derecha).
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: GestureDetector(
                    onTap: onPickLogo,
                    child: CircleAvatar(
                      radius: 13,
                      backgroundColor: scheme.primary,
                      child: Icon(hasLogo ? Icons.edit : Icons.camera_alt, size: 14, color: scheme.onPrimary),
                    ),
                  ),
                ),
                // Botón para quitar el logo (arriba-derecha) si hay imagen.
                if (hasLogo)
                  Positioned(
                    right: -6,
                    top: -6,
                    child: _RemoveBadge(onTap: onRemoveLogo),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RemoveBadge extends StatelessWidget {
  const _RemoveBadge({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black54,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.all(4),
          child: Icon(Icons.close, size: 18, color: Colors.white),
        ),
      ),
    );
  }
}