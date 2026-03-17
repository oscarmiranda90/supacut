import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';

enum CutListStatus { idle, loading, done, error }

class CutListState {
  const CutListState({
    this.status = CutListStatus.idle,
    this.cutList,
    this.error,
  });

  final CutListStatus status;
  final Map<String, dynamic>? cutList;
  final String? error;
}

class CutListNotifier extends Notifier<CutListState> {
  @override
  CutListState build() => const CutListState();

  Future<void> generate(
    Map<String, dynamic> transcript, {
    String? userIntent,
  }) async {
    state = const CutListState(status: CutListStatus.loading);

    try {
      final uri = Uri.parse(ApiConfig.cutUrl);
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'transcript': transcript,
          if (userIntent != null && userIntent.isNotEmpty)
            'userIntent': userIntent,
        }),
      );

      final json = jsonDecode(response.body) as Map<String, dynamic>;

      if (response.statusCode != 200) {
        state = CutListState(
          status: CutListStatus.error,
          error: json['error']?.toString() ?? 'HTTP ${response.statusCode}',
        );
        return;
      }

      state = CutListState(status: CutListStatus.done, cutList: json);
    } catch (e) {
      state = CutListState(status: CutListStatus.error, error: e.toString());
    }
  }

  void reset() => state = const CutListState();
}

final cutListProvider = NotifierProvider<CutListNotifier, CutListState>(
  CutListNotifier.new,
);
