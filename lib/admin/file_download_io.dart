import 'dart:io';
import 'dart:typed_data';
import 'package:share_plus/share_plus.dart';
Future<void> downloadFile(Uint8List bytes, String filename, String mimeType) async {
  final dir = Directory.systemTemp;
  final sep = Platform.pathSeparator;
  final file = File('${dir.path}$sep$filename');
  await file.writeAsBytes(bytes);
  await SharePlus.instance.share(ShareParams(files: [XFile(file.path)], text: filename));
}
