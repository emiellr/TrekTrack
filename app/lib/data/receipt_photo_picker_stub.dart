import '../domain/receipt.dart';
import 'receipt_photo_picker.dart';

class _StubReceiptPhotoPicker implements ReceiptPhotoPicker {
  @override
  Future<ReceiptPhoto?> pickPhoto({bool preferCamera = false}) async {
    return null;
  }
}

ReceiptPhotoPicker createReceiptPhotoPickerImpl() => _StubReceiptPhotoPicker();
