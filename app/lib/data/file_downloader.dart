import 'file_downloader_stub.dart'
    if (dart.library.js_interop) 'file_downloader_web.dart';

/// Platform-injectable seam for downloading generated text files (e.g. CSV)
/// and linked media URLs (e.g. receipt photos).
abstract class FileDownloader {
  Future<void> downloadText({
    required String filename,
    required String content,
    String mimeType = 'text/csv;charset=utf-8',
  });

  Future<void> downloadUrl({
    required String url,
    required String filename,
  });
}

FileDownloader createPlatformFileDownloader() => createFileDownloaderImpl();
