import 'dart:typed_data';

/// Determine le type MIME reel d'une image a partir de ses octets d'en-tete.
///
/// Les APIs de vision valident le type declare contre le contenu reel : envoyer
/// des octets PNG en annonçant `image/jpeg` fait echouer la requete (400 chez
/// Anthropic). L'extension du fichier n'est pas fiable — un fichier peut porter
/// `.jpg` et contenir du PNG — donc on lit la signature plutot que le nom.
///
/// Le repli est `image/jpeg`, le format de loin le plus courant pour une photo
/// de voiture et le comportement historique de l'application.
String sniffImageMimeType(Uint8List bytes) {
  // JPEG : FF D8 FF
  if (bytes.length >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
    return 'image/jpeg';
  }

  // PNG : 89 50 4E 47 0D 0A 1A 0A
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A) {
    return 'image/png';
  }

  // GIF : "GIF87a" ou "GIF89a"
  if (bytes.length >= 6 && bytes[0] == 0x47 && bytes[1] == 0x49 && bytes[2] == 0x46) {
    return 'image/gif';
  }

  // WebP : "RIFF" .... "WEBP"
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return 'image/webp';
  }

  return 'image/jpeg';
}
