import '../models/media_probe_info.dart';

class VideoProcessingException implements Exception {
  final String message;
  final String? details;

  const VideoProcessingException(this.message, {this.details});

  @override
  String toString() => details == null || details!.trim().isEmpty
      ? 'VideoProcessingException: $message'
      : 'VideoProcessingException: $message\n$details';
}

class VideoProcessingCancelledException implements Exception {
  const VideoProcessingCancelledException();

  @override
  String toString() => 'Video processing was cancelled by user.';
}

abstract class VideoProcessingBackend {
  Future<MediaProbeInfo> probe(String path);

  Future<void> execute(
    List<String> args, {
    void Function(double timeSec)? onProgress,
  });

  Future<void> cancel();
}
