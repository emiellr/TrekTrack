import '../domain/receipt.dart';
import 'receipt_photo_picker_stub.dart'
    if (dart.library.js_interop) 'receipt_photo_picker_web.dart';

/// Platform-injectable seam for picking a receipt photo from camera, gallery,
/// or local file picker.
abstract class ReceiptPhotoPicker {
  Future<ReceiptPhoto?> pickPhoto({bool preferCamera = false});
}

ReceiptPhotoPicker createPlatformReceiptPhotoPicker() =>
    createReceiptPhotoPickerImpl();
