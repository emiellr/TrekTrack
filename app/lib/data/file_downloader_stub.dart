import 'file_downloader.dart';

class _StubFileDownloader implements FileDownloader {
  @override
  Future<void> downloadText({
    required String filename,
    required String content,
    String mimeType = 'text/csv;charset=utf-8',
  }) async {}

  @override
  Future<void> downloadUrl({
    required String url,
    required String filename,
  }) async {}
}

FileDownloader createFileDownloaderImpl() => _StubFileDownloader();
