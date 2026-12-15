import 'dart:async';

import 'package:flutter_edge_ai/flutter_edge_ai.dart';

import 'model_config.dart';

/// Thrown when a model download stops reporting progress for too long.
///
/// iOS can keep a stalled HTTP/3/QUIC request alive inside `URLSession` for
/// hours without surfacing an error to Dart. The watchdog in
/// [ModelService.downloadModel] turns that silent stall into a recoverable
/// error so the UI can offer a retry.
class ModelDownloadStalledException implements Exception {
  const ModelDownloadStalledException();

  @override
  String toString() =>
      'La descarga se ha quedado sin respuesta. Revisa la conexión o '
      'desactiva la VPN e inténtalo de nuevo.';
}

/// Owns the model lifecycle: detection, download, loading into memory and the
/// `InferenceChat` used to stream responses.
///
/// This class is deliberately model-agnostic: everything concrete comes from
/// the injected [config]. It is a singleton because only one copy of the model
/// (multiple GB) should ever live in memory at a time.
class ModelService {
  ModelService._();

  static final ModelService instance = ModelService._();

  /// Active model description. Defaults to [kDefaultModel]; assign another
  /// [ModelConfig] to target a different model.
  ModelConfig config = kDefaultModel;

  /// How long the download may go without a progress event before it is
  /// considered stalled and cancelled.
  static const Duration _downloadStallTimeout = Duration(seconds: 120);

  InferenceModel? _model;
  InferenceChat? _chat;

  Timer? _downloadWatchdog;
  bool _downloadStalled = false;

  InferenceModel? get model => _model;
  InferenceChat? get chat => _chat;
  bool get hasModel => _model != null;

  Future<bool> isModelInstalled() async {
    return await FlutterEdgeAi.isModelInstalled(config.fileName);
  }

  Future<void> downloadModel({
    required void Function(int progress) onProgress,
    String? huggingFaceToken,
  }) async {
    final cancelToken = CancelToken();
    _downloadStalled = false;

    void armWatchdog() {
      _downloadWatchdog?.cancel();
      _downloadWatchdog = Timer(_downloadStallTimeout, () {
        _downloadStalled = true;
        cancelToken.cancel(
          'No download progress for ${_downloadStallTimeout.inSeconds}s',
        );
      });
    }

    // The native downloader can retry a dead connection internally for hours
    // without emitting a progress event. Arm the watchdog before enqueueing
    // and reset it on every progress event.
    armWatchdog();

    try {
      await FlutterEdgeAi.installModel(
            modelType: config.modelType,
            fileType: config.fileType,
          )
          .fromNetwork(config.url, token: huggingFaceToken)
          .withProgress((progress) {
            armWatchdog();
            onProgress(progress);
          })
          .withCancelToken(cancelToken)
          .install();
    } catch (_) {
      if (_downloadStalled) {
        throw const ModelDownloadStalledException();
      }
      rethrow;
    } finally {
      _downloadWatchdog?.cancel();
      _downloadWatchdog = null;
      _downloadStalled = false;
    }
  }

  Future<InferenceModel> loadModel({PreferredBackend? preferredBackend}) async {
    _model = await FlutterEdgeAi.getActiveModel(
      maxTokens: config.contextTokens,
      preferredBackend: preferredBackend ?? config.preferredBackend,
    );
    return _model!;
  }

  Future<InferenceChat> createChat({required String systemInstruction}) async {
    if (_model == null) {
      throw StateError('Model not loaded. Call loadModel() first.');
    }
    _chat = await _model!.openChat(
      systemInstruction: systemInstruction,
      modelType: config.modelType,
      maxOutputTokens: config.maxOutputTokens,
      topK: config.topK,
    );
    return _chat!;
  }

  Stream<String> sendMessageStream(InferenceChat chat, String text) async* {
    await chat.addQueryChunk(Message.text(text: text, isUser: true));
    await for (final response in chat.generateChatResponseAsync()) {
      if (response is TextResponse) {
        yield response.token;
      }
    }
  }

  Future<void> cancel() async {
    await _chat?.stopGeneration();
  }

  Future<void> resetChat() async {
    await _chat?.close();
    _chat = null;
  }

  Future<void> dispose() async {
    await _chat?.close();
    _chat = null;
    await _model?.close();
    _model = null;
  }
}
