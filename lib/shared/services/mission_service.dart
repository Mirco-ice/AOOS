import 'dart:io';

import 'package:flutter/foundation.dart';
import '../models/mission.dart';
import 'runtime_folder_service.dart';
import 'runtime_metadata_service.dart';
import 'runtime_write_service.dart';

/// Creates and tracks Missions for the current session.
///
/// The Board creates a Mission (Assigned), a Department accepts it (Running),
/// saves its report (Review), and the Board completes it (Completed).
/// Missions are persisted to the Runtime as Markdown objects
/// (`ObjectType: Mission` under `02_Objects/Missions/`) so they survive
/// restarts; every mutation is written through, and Missions are re-loaded
/// automatically whenever the Runtime root changes.
class MissionService extends ChangeNotifier {
  static final MissionService instance = MissionService();

  /// Where Mission objects are stored inside the Runtime root.
  static const String missionsFolder = '02_Objects/Missions';

  final List<Mission> _missions = [];
  int _nextNumber = 1;
  String? _loadedRoot;

  MissionService() {
    RuntimeFolderService.instance.addListener(_onFolderChanged);
  }

  /// All missions created this session, oldest first.
  List<Mission> get missions => List.unmodifiable(_missions);

  /// The most recently created mission.
  Mission? get latestMission => _missions.isEmpty ? null : _missions.last;

  /// The most recent mission assigned to [department], if any.
  Mission? missionFor(String department) {
    for (final mission in _missions.reversed) {
      if (mission.department == department) return mission;
    }
    return null;
  }

  /// Creates a new Mission assigned to [department] in Assigned status.
  ///
  /// Returns a Mission with an initial empty report path.
  /// The path will be updated when the Mission reaches Review status.
  Mission createMission({
    required String title,
    required String description,
    required String department,
    String creator = 'Board',
    String workspace = 'board',
    String priority = 'normal',
  }) {
    final id = 'M-${_nextNumber.toString().padLeft(5, '0')}';
    _nextNumber++;
    final mission = Mission(
      id: id,
      title: title,
      description: description,
      creator: creator,
      workspace: workspace,
      department: department,
      priority: priority,
      status: MissionStatus.assigned,
      createdAt: DateTime.now(),
    );
    _missions.add(mission);
    notifyListeners();
    _save();
    return mission;
  }

  /// Accepts the Mission: Assigned → Running.
  void acceptMission(String id) {
    final index = _indexOf(id);
    if (index < 0 || _missions[index].status != MissionStatus.assigned) {
      return;
    }
    _missions[index] = _missions[index].copyWith(status: MissionStatus.running);
    notifyListeners();
    _save();
  }

  /// Marks the Mission as Review once its report is saved.
  void markReview(String id, String reportPath) {
    final index = _indexOf(id);
    if (index < 0 || _missions[index].status != MissionStatus.running) return;
    _missions[index] = _missions[index].copyWith(
      status: MissionStatus.review,
      reportPath: reportPath,
    );
    notifyListeners();
    _save();
  }

  /// Completes the Mission and writes the report to Runtime.
  ///
  /// After completing a Mission, the report is saved to the Department's
  /// Reports folder with proper metadata. A Work Report is then created
  /// automatically next to it. The Runtime Explorer is notified to refresh
  /// and display the new files.
  Future<bool> completeMission(String id) async {
    final index = _indexOf(id);
    if (index < 0 || _missions[index].status != MissionStatus.review) return false;

    final mission = _missions[index];
    final completedAt = DateTime.now();

    // Read the Mission report; fall back to the Mission description when the
    // report file is not available yet.
    String reportContent;
    try {
      reportContent = await File(mission.reportPath).readAsString();
    } catch (_) {
      reportContent = mission.description;
    }

    // PR39: write the Mission report to Runtime.
    final result = await RuntimeWriteService.instance.writeMissionReport(
      missionId: mission.id,
      reportContent: reportContent,
      department: mission.department,
      reportTitle: mission.title,
      creator: mission.creator,
      workspace: mission.workspace,
    );

    if (result == null) {
      // The Board decided to complete the Mission; keep it Completed even when
      // the Runtime write failed.
      _missions[index] = mission.copyWith(
        status: MissionStatus.completed,
        completedAt: completedAt,
      );
      notifyListeners();
      _save();
      return false;
    }

    final completed = mission.copyWith(
      status: MissionStatus.completed,
      completedAt: completedAt,
      reportPath: result,
    );

    // PR40: auto-create the Work Report next to the Mission report.
    await RuntimeWriteService.instance.writeWorkReport(
      mission: completed,
      reportContent: reportContent,
      completedAt: completedAt,
    );

    _missions[index] = completed;
    notifyListeners();
    _save();
    return true;
  }

  /// Marks the Mission as Completed (without writing to Runtime).
  void completeMissionLegacy(String id) {
    final index = _indexOf(id);
    if (index < 0 || _missions[index].status != MissionStatus.review) return;
    _missions[index] = _missions[index].copyWith(
      status: MissionStatus.completed,
      completedAt: DateTime.now(),
    );
    notifyListeners();
    _save();
  }

  /// Loads all Missions persisted in the selected Runtime folder (PR49).
  ///
  /// Called automatically whenever the Runtime root changes (Runtime selected,
  /// opened or re-opened). Mission Status, Department and Report Path are
  /// restored verbatim so the Board Queue and the Department Inboxes match
  /// the saved Runtime state.
  void loadMissions() {
    final root = RuntimeFolderService.instance.runtimeRoot;
    if (root == null || root.isEmpty) return;

    final dir = Directory('$root/$missionsFolder');
    if (!dir.existsSync()) return;

    final loaded = <Mission>[];
    var maxNumber = 0;
    try {
      for (final entity in dir.listSync(followLinks: false)) {
        if (FileSystemEntity.isDirectorySync(entity.path)) continue;
        if (!entity.path.toLowerCase().endsWith('.md')) continue;
        final mission = _readMissionFile(File(entity.path));
        if (mission == null) continue;
        loaded.add(mission);
        final number = _numberOf(mission.id);
        if (number >= maxNumber) maxNumber = number;
      }
    } catch (e) {
      debugPrint('[MissionService] Failed to list $dir: $e');
      return;
    }

    loaded.sort((a, b) => a.id.compareTo(b.id));
    _missions
      ..clear()
      ..addAll(loaded);
    _nextNumber = maxNumber + 1;
    notifyListeners();
  }

  /// Writes every session Mission to the Runtime as a Markdown object so the
  /// work survives restarts (PR49). No-op when no Runtime root is selected.
  void _save() {
    final root = RuntimeFolderService.instance.runtimeRoot;
    if (root == null || root.isEmpty) return;
    try {
      final dir = Directory('$root/$missionsFolder');
      dir.createSync(recursive: true);
      for (final mission in _missions) {
        final file = File('${dir.path}/${mission.id}.md');
        final content = RuntimeMetadataService.instance.serialize(
          {
            'ObjectType': 'Mission',
            'ID': mission.id,
            'Title': mission.title,
            'Status': mission.status.label,
            'Department': mission.department,
            'Creator': mission.creator,
            'Workspace': mission.workspace,
            'Priority': mission.priority,
            'ReportPath': mission.reportPath,
            'Created': mission.createdAt.toIso8601String(),
            if (mission.completedAt != null)
              'Completed': mission.completedAt!.toIso8601String(),
          },
          mission.description,
        );
        file.writeAsStringSync(content, flush: true);
      }
    } catch (e) {
      debugPrint('[MissionService] Failed to save Missions: $e');
    }
  }

  /// Parses one persisted Mission object file back into a [Mission].
  ///
  /// Returns null when the file has no valid `ObjectType: Mission` metadata
  /// block or its `ID` is missing.
  Mission? _readMissionFile(File file) {
    try {
      final doc = RuntimeMetadataService.instance.parse(file.readAsStringSync());
      final id = (doc.metadata['ID'] ?? '').trim();
      final objectType = (doc.metadata['ObjectType'] ?? '').trim();
      if (id.isEmpty || objectType != 'Mission') return null;

      return Mission(
        id: id,
        title: (doc.metadata['Title'] ?? '').trim(),
        description: doc.body.trim(),
        creator: (doc.metadata['Creator'] ?? 'Board').trim(),
        workspace: (doc.metadata['Workspace'] ?? 'board').trim(),
        department: (doc.metadata['Department'] ?? '').trim(),
        priority: (doc.metadata['Priority'] ?? 'normal').trim(),
        status: _statusFromLabel((doc.metadata['Status'] ?? '').trim()),
        createdAt: DateTime.tryParse((doc.metadata['Created'] ?? '').trim()) ??
            DateTime.now(),
        completedAt: DateTime.tryParse(
          (doc.metadata['Completed'] ?? '').trim(),
        ),
        reportPath: (doc.metadata['ReportPath'] ?? '').trim(),
      );
    } catch (e) {
      debugPrint('[MissionService] Failed to read ${file.path}: $e');
      return null;
    }
  }

  /// Maps a persisted status label back to a [MissionStatus]; unknown labels
  /// fall back to Assigned.
  MissionStatus _statusFromLabel(String label) {
    for (final status in MissionStatus.values) {
      if (status.label == label) return status;
    }
    return MissionStatus.assigned;
  }

  /// The numeric suffix of a Mission ID (`M-00042` → 42), or 0.
  int _numberOf(String id) {
    final match = RegExp(r'M-(\d+)').firstMatch(id);
    if (match == null) return 0;
    return int.tryParse(match.group(1)!) ?? 0;
  }

  /// Auto-loads Missions whenever the selected Runtime root changes.
  ///
  /// Root changes include opening, re-opening or switching the Runtime folder.
  /// Selection-only changes (department, file, workspace) do not trigger a
  /// reload because the root path is unchanged.
  void _onFolderChanged() {
    final root = RuntimeFolderService.instance.runtimeRoot;
    if (root == _loadedRoot) return;
    _loadedRoot = root;
    loadMissions();
  }

  /// Clears all session Missions. Test-only: each test starts from an empty
  /// inbox. The loaded root is forgotten so the next Runtime selection
  /// triggers a fresh load.
  @visibleForTesting
  void reset() {
    _missions.clear();
    _nextNumber = 1;
    _loadedRoot = null;
    notifyListeners();
  }

  int _indexOf(String id) => _missions.indexWhere((m) => m.id == id);
}
