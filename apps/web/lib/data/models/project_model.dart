import 'package:flutter/foundation.dart';

enum ProjectStatus {
  idle,
  extractingAudio,
  transcribing,
  ready,
  generatingCutList,
  cutListReady,
  error,
}

@immutable
class Project {
  const Project({
    required this.id,
    required this.name,
    required this.videoFileName,
    required this.createdAt,
    this.description,
    this.videoObjectUrl,
    this.status = ProjectStatus.idle,
    this.transcriptData,
    this.cutListData,
    this.jobId,
    this.errorMessage,
  });

  final String id;
  final String name;
  final String? description;
  final String videoFileName;
  final String? videoObjectUrl;
  final ProjectStatus status;
  final DateTime createdAt;
  final Map<String, dynamic>? transcriptData;
  final Map<String, dynamic>? cutListData;
  final String? jobId;
  final String? errorMessage;

  Project copyWith({
    String? name,
    String? description,
    String? videoFileName,
    String? videoObjectUrl,
    ProjectStatus? status,
    DateTime? createdAt,
    Map<String, dynamic>? transcriptData,
    Map<String, dynamic>? cutListData,
    String? jobId,
    String? errorMessage,
  }) {
    return Project(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      videoFileName: videoFileName ?? this.videoFileName,
      videoObjectUrl: videoObjectUrl ?? this.videoObjectUrl,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      transcriptData: transcriptData ?? this.transcriptData,
      cutListData: cutListData ?? this.cutListData,
      jobId: jobId ?? this.jobId,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'videoFileName': videoFileName,
    'status': status.name,
    'createdAt': createdAt.toIso8601String(),
    if (transcriptData != null) 'transcriptData': transcriptData,
    if (cutListData != null) 'cutListData': cutListData,
  };

  factory Project.fromJson(Map<String, dynamic> json) => Project(
    id: json['id'] as String,
    name: json['name'] as String,
    description: json['description'] as String?,
    videoFileName: json['videoFileName'] as String,
    status: ProjectStatus.values.firstWhere(
      (e) => e.name == json['status'],
      orElse: () => ProjectStatus.idle,
    ),
    createdAt: DateTime.parse(json['createdAt'] as String),
    transcriptData: json['transcriptData'] != null
        ? Map<String, dynamic>.from(json['transcriptData'] as Map)
        : null,
    cutListData: json['cutListData'] != null
        ? Map<String, dynamic>.from(json['cutListData'] as Map)
        : null,
  );

  String get statusLabel {
    return switch (status) {
      ProjectStatus.idle => 'Ready',
      ProjectStatus.extractingAudio => 'Extracting audio...',
      ProjectStatus.transcribing => 'Transcribing...',
      ProjectStatus.ready => 'Ready to edit',
      ProjectStatus.generatingCutList => 'Generating cuts...',
      ProjectStatus.cutListReady => 'Cut list ready',
      ProjectStatus.error => 'Error',
    };
  }

  bool get isProcessing =>
      status == ProjectStatus.extractingAudio ||
      status == ProjectStatus.transcribing ||
      status == ProjectStatus.generatingCutList;
}
