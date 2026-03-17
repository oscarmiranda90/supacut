import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';

enum TranscribeStatus { idle, loading, done, error }

class TranscribeState {
  const TranscribeState({
    this.status = TranscribeStatus.idle,
    this.transcript,
    this.error,
  });

  final TranscribeStatus status;
  final Map<String, dynamic>? transcript;
  final String? error;
}

class TranscribeNotifier extends Notifier<TranscribeState> {
  @override
  TranscribeState build() => const TranscribeState();

  Future<void> transcribe(String fileName, Uint8List wavBytes,
      {double frameRate = 25}) async {
    state = const TranscribeState(status: TranscribeStatus.loading);

    try {
      final uri = Uri.parse(ApiConfig.transcribeUrl);
      final request = http.MultipartRequest('POST', uri)
        ..fields['frameRate'] = frameRate.toString()
        ..files.add(http.MultipartFile.fromBytes(
          'file',
          wavBytes,
          filename: '${fileName.replaceAll(RegExp(r'\.[^.]+$'), '')}.wav',
        ));

      final streamed = await request.send();
      final body = await streamed.stream.bytesToString();
      final json = jsonDecode(body) as Map<String, dynamic>;

      if (streamed.statusCode != 200) {
        state = TranscribeState(
          status: TranscribeStatus.error,
          error: json['error']?.toString() ?? 'HTTP ${streamed.statusCode}',
        );
        return;
      }

      state = TranscribeState(status: TranscribeStatus.done, transcript: json);
    } catch (e) {
      state = TranscribeState(
        status: TranscribeStatus.error,
        error: e.toString(),
      );
    }
  }

  void reset() => state = const TranscribeState();
}

final transcribeProvider =
    NotifierProvider<TranscribeNotifier, TranscribeState>(
        TranscribeNotifier.new);
