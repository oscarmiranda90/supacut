import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/models/project_model.dart';

final projectsProvider = NotifierProvider<ProjectsNotifier, List<Project>>(
  ProjectsNotifier.new,
);

/// Currently selected project id — drives the top bar picker.
final activeProjectIdProvider =
    NotifierProvider<_ActiveProjectIdNotifier, String?>(
      _ActiveProjectIdNotifier.new,
    );

class _ActiveProjectIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? id) => state = id;
}

/// Convenience: the currently active project object.
final activeProjectProvider = Provider<Project?>((ref) {
  final id = ref.watch(activeProjectIdProvider);
  if (id == null) return null;
  final projects = ref.watch(projectsProvider);
  try {
    return projects.firstWhere((p) => p.id == id);
  } catch (_) {
    return null;
  }
});

class ProjectsNotifier extends Notifier<List<Project>> {
  static const _key = 'projects';

  @override
  List<Project> build() {
    _load();
    return [];
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? [];
    final loaded = raw
        .map((s) {
          try {
            return Project.fromJson(jsonDecode(s) as Map<String, dynamic>);
          } catch (_) {
            return null;
          }
        })
        .whereType<Project>()
        .toList();
    state = loaded;
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    // Exclude binary-heavy fields from persistence
    await prefs.setStringList(
      _key,
      state.map((p) => jsonEncode(p.toJson())).toList(),
    );
  }

  Project createProject({
    required String name,
    String? description,
    required String videoFileName,
    String? videoObjectUrl,
  }) {
    final project = Project(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      description: description,
      videoFileName: videoFileName,
      videoObjectUrl: videoObjectUrl,
      createdAt: DateTime.now(),
      status: ProjectStatus.idle,
    );
    state = [...state, project];
    _save();
    return project;
  }

  void updateStatus(String id, ProjectStatus status) {
    _update(id, (p) => p.copyWith(status: status));
  }

  void setTranscript(String id, Map<String, dynamic> data) {
    _update(
      id,
      (p) => p.copyWith(transcriptData: data, status: ProjectStatus.ready),
    );
  }

  void setCutList(String id, Map<String, dynamic> data) {
    _update(
      id,
      (p) => p.copyWith(cutListData: data, status: ProjectStatus.cutListReady),
    );
  }

  void setError(String id, String message) {
    _update(
      id,
      (p) => p.copyWith(status: ProjectStatus.error, errorMessage: message),
    );
  }

  void setJobId(String id, String jobId) {
    _update(id, (p) => p.copyWith(jobId: jobId));
  }

  void _update(String id, Project Function(Project) fn) {
    state = [
      for (final p in state)
        if (p.id == id) fn(p) else p,
    ];
    _save();
  }
}
