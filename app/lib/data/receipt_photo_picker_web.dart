import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../domain/receipt.dart';
import 'receipt_photo_picker.dart';

class _WebReceiptPhotoPicker implements ReceiptPhotoPicker {
  static const int _maxBytes = 10 * 1024 * 1024; // 10 MB

  @override
  Future<ReceiptPhoto?> pickPhoto({bool preferCamera = false}) async {
    final input = web.HTMLInputElement()
      ..type = 'file'
      ..accept = 'image/jpeg,image/png,image/webp,image/heic,image/heif,image/*';
    if (preferCamera) {
      input.setAttribute('capture', 'environment');
    }

    final completer = Completer<ReceiptPhoto?>();

    void finish(ReceiptPhoto? value) {
      if (!completer.isCompleted) {
        completer.complete(value);
      }
    }

    input.onchange = (web.Event _) {
      final files = input.files;
      if (files == null || files.length == 0) {
        finish(null);
        return;
      }
      final file = files.item(0);
      if (file == null) {
        finish(null);
        return;
      }
      if (file.size > _maxBytes) {
        if (!completer.isCompleted) {
          completer.completeError(
            const ReceiptException(
              'De gekozen foto is groter dan 10 MB. Kies een kleinere afbeelding.',
            ),
          );
        }
        return;
      }

      file.arrayBuffer().toDart.then((buffer) {
        final bytes = Uint8List.view(buffer.toDart);
        final mimeType =
            file.type.isNotEmpty ? file.type : _guessMimeType(file.name);
        finish(
          ReceiptPhoto(
            filename: file.name.isNotEmpty ? file.name : 'bonnetje.jpg',
            bytes: bytes,
            mimeType: mimeType,
          ),
        );
      }).catchError((Object _) {
        if (!completer.isCompleted) {
          completer.completeError(
            const ReceiptException('Kon de geselecteerde foto niet inlezen.'),
          );
        }
      });
    }.toJS;

    input.addEventListener(
      'cancel',
      (web.Event _) {
        finish(null);
      }.toJS,
    );

    input.click();
    return completer.future;
  }

  String _guessMimeType(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.heic')) return 'image/heic';
    if (lower.endsWith('.heif')) return 'image/heif';
    return 'image/jpeg';
  }
}

ReceiptPhotoPicker createReceiptPhotoPickerImpl() => _WebReceiptPhotoPicker();
