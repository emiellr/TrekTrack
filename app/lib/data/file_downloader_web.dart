import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'file_downloader.dart';

class _WebFileDownloader implements FileDownloader {
  @override
  Future<void> downloadText({
    required String filename,
    required String content,
    String mimeType = 'text/csv;charset=utf-8',
  }) async {
    final blob = web.Blob(
      <JSAny>[content.toJS].toJS,
      web.BlobPropertyBag(type: mimeType),
    );
    final url = web.URL.createObjectURL(blob);
    try {
      final anchor = web.HTMLAnchorElement()
        ..href = url
        ..download = filename
        ..style.display = 'none';
      web.document.body?.append(anchor);
      anchor.click();
      anchor.remove();
    } finally {
      web.URL.revokeObjectURL(url);
    }
  }

  @override
  Future<void> downloadUrl({
    required String url,
    required String filename,
  }) async {
    final anchor = web.HTMLAnchorElement()
      ..href = url
      ..download = filename
      ..target = '_blank'
      ..rel = 'noopener noreferrer'
      ..style.display = 'none';
    web.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
  }
}

FileDownloader createFileDownloaderImpl() => _WebFileDownloader();
