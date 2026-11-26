import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../admin/catalogo_vehiculo.dart';
import '../services/transit_service.dart';

class DriverService {
  SupabaseClient get _client => Supabase.instance.client;
  static const qrBucket = 'driver-payment-qr';

  static Map<String, dynamic> saveParams({
    required String license,
    required String plate,
    required String type,
    required String description,
    required int seats,
    required int lineId,
    int? idTipo,
    int? idMarca,
    int? idModelo,
  }) {
    return {
      'p_license': license.trim(),
      'p_plate': plate.trim().toUpperCase(),
      'p_type': type,
      'p_description': description.trim(),
      'p_seats': seats,
      'p_line': lineId,
      'p_id_tipo': ?idTipo,
      'p_id_marca': ?idMarca,
      'p_id_modelo': ?idModelo,
    };
  }

  Future<Map<String, dynamic>> load() async {
    final id = await _client.rpc('my_chofer_id');
    if (id == null) {
      throw StateError(
        'Tu cuenta aún no tiene registro de chofer. Contacta al administrador.',
      );
    }
    final driver = await _client
        .from('chofer')
        .select('licencia')
        .eq('id_chofer', id)
        .single();
    final vehicles = await _client
        .from('vehiculo')
        .select()
        .eq('id_chofer', id)
        .order('id_vehiculo')
        .limit(1);
    final resultados = await Future.wait<dynamic>([
      TransitService().listLines(),
      _client
          .from('tipo_vehiculo')
          .select('id_tipo_vehiculo, nombre, activo')
          .eq('activo', true)
          .order('nombre'),
      _client
          .from('marca_vehiculo')
          .select('id_marca_vehiculo, id_tipo_vehiculo, nombre, activo')
          .eq('activo', true)
          .order('nombre'),
      _client
          .from('modelo_vehiculo')
          .select(
            'id_modelo, id_tipo_vehiculo, id_marca_vehiculo, nombre, activo',
          )
          .eq('activo', true)
          .order('nombre'),
    ]);

    return {
      ...driver,
      'vehicle': vehicles.isEmpty ? null : vehicles.first,
      'lines': resultados[0] as List<dynamic>,
      'catalogo': catalogoVehiculosDesdeRespuesta(
        tipos: resultados[1] as List<dynamic>,
        marcas: resultados[2] as List<dynamic>,
        modelos: resultados[3] as List<dynamic>,
      ),
    };
  }

  Future<void> save({
    required String license,
    required String plate,
    required String type,
    required String description,
    required int seats,
    required int lineId,
    int? idTipo,
    int? idMarca,
    int? idModelo,
  }) async {
    await _client.rpc(
      'save_driver_vehicle',
      params: saveParams(
        license: license,
        plate: plate,
        type: type,
        description: description,
        seats: seats,
        lineId: lineId,
        idTipo: idTipo,
        idMarca: idMarca,
        idModelo: idModelo,
      ),
    );
  }

  Future<void> changeSeats(int delta) async {
    await _client.rpc('change_driver_seats', params: {'p_delta': delta});
  }

  Future<String?> qrUrl() async {
    final uid = _client.auth.currentUser!.id;
    final bucket = _client.storage.from(qrBucket);
    final files = await bucket.list(path: uid);
    if (!files.any((file) => file.name == 'qr')) return null;
    return bucket.createSignedUrl('$uid/qr', 3600);
  }

  Future<bool> pickAndUploadQr() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null) return false;
    if (await file.length() > 5 * 1024 * 1024) {
      throw StateError('La imagen debe pesar como máximo 5 MB.');
    }
    final bytes = await file.readAsBytes();
    final type = qrImageType(bytes);
    if (type == null) {
      throw StateError('Selecciona una imagen PNG, JPG o WebP.');
    }
    final uid = _client.auth.currentUser!.id;
    await _client.storage
        .from(qrBucket)
        .uploadBinary(
          '$uid/qr',
          bytes,
          fileOptions: FileOptions(
            upsert: true,
            contentType: type,
            cacheControl: '0',
          ),
        );
    return true;
  }

  static String? qrImageType(Uint8List bytes) {
    if (bytes.length < 12) return null;
    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4e &&
        bytes[3] == 0x47 &&
        bytes[4] == 13 &&
        bytes[5] == 10 &&
        bytes[6] == 26 &&
        bytes[7] == 10) {
      return 'image/png';
    }
    if (bytes[0] == 0xff && bytes[1] == 0xd8 && bytes[2] == 0xff) {
      return 'image/jpeg';
    }
    if (String.fromCharCodes(bytes.take(4)) == 'RIFF' &&
        String.fromCharCodes(bytes.skip(8).take(4)) == 'WEBP') {
      return 'image/webp';
    }
    return null;
  }
}
