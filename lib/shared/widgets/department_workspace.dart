import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../localization/localization_service.dart';
import '../models/mission.dart';
import '../services/department_router.dart';
import '../services/mission_service.dart';
import '../services/runtime_folder_service.dart';
import 'markdown_view.dart';
import 'workspace_panel.dart';

/// CENTER panel: the Department Workspace (PR41 + PR45 + PR47).
///
/// Every Department opens the same workspace surface:
///
///  - A Workspace Entry section on top that auto-loads the Department's
///    `START_HERE.md`; when it does not exist the `README.md` is shown
///    instead (fallback). The entry document is rendered as Markdown.
///  - The Department Inbox below (PR47): the Department's own Mission queue,
///    grouped Assigned / Running / Review / Completed and updated live from
///    [MissionService], so the Department can Accept, Continue and Submit its
///    work without leaving the Workspace.
///  - The conversation workspace at the bottom: chat, Agent execution and
///    report attachments (previewable / openable), unchanged from the existing
///    flow. A completed run auto-saves a report, which unlocks "Submit Work
///    Report" for the Running mission (PR45).
///
/// The Department executes; the Board owns the missions. Missions stay in the
/// Board Workspace; this panel never duplicates them.
class DepartmentWorkspace extends StatefulWidget {
  final String department;

  /// Opens a saved report in a dedicated Document tab.
  final ValueChanged<File>? onOpenDocument;

  const DepartmentWorkspace({
    super.key,
    required this.department,
    this.onOpenDocument,
  });

  @override
  State<DepartmentWorkspace> createState() => _DepartmentWorkspaceState();
}

class _DepartmentWorkspaceState extends State<DepartmentWorkspace> {
  File? _entryFile;
  String _entryContent = '';
  bool _loading = true;
  bool _expanded = true;

  /// Whether the PR51 workspace bootstrap has been resolved for this
  /// Department. Only a missing workspace folder is ever created; an existing
  /// workspace is never modified so its START_HERE / README entry rules stay
  /// authoritative.
  bool _bootstrapComplete = false;

  /// The latest report auto-saved by the conversation for this Department.
  /// While the Running mission has a saved report, the Inbox unlocks
  /// "Submit Work Report" (PR45).
  String? _savedReportPath;

  /// Focuses the chat composer below so a Running mission can be continued
  /// (PR47 "Continue").
  final FocusNode _composerFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _composerFocus.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    await _ensureWorkspaceExists();
    await _loadEntry();
  }

  /// Ensures the Department workspace exists in the Runtime.
  ///
  /// PR51 bootstrap: the workspace folder is created (with the template files)
  /// only when it is missing. Existing workspaces are left untouched so the
  /// standard `START_HERE.md` → `README.md` entry resolution keeps working.
  Future<void> _ensureWorkspaceExists() async {
    if (_bootstrapComplete) return;
    _bootstrapComplete = true;
    if (DepartmentRouter().resolve(widget.department) == null) {
      debugPrint(
        '[DepartmentWorkspace] Creating workspace for ${widget.department}',
      );
      await DepartmentRouter().ensureWorkspace(widget.department);
    }
  }

  Future<void> _loadEntry() async {
    final entry = DepartmentRouter().entryDocument(widget.department);
    if (entry != null) {
      try {
        _entryFile = entry;
        _entryContent = await entry.readAsString();
      } catch (e) {
        debugPrint('[DepartmentWorkspace] Error reading entry: $e');
      }
    }
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = LocalizationService.instance.t;
    final entryFile = _entryFile;
    return Column(
      children: [
        _WorkspaceEntrySection(
          title: t('department_workspace'),
          loading: _loading,
          hasEntry: entryFile != null,
          expanded: _expanded,
          onToggle: () {
            setState(() => _expanded = !_expanded);
          },
          onOpen: entryFile == null
              ? null
              : () => context
                  .read<RuntimeFolderService>()
                  .selectFile(entryFile),
          fileName: entryFile?.path.split(RegExp(r'[/\\]')).last,
          child: _loading
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16.0),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 12),
                        Text('Loading workspace...'),
                      ],
                    ),
                  ),
                )
              : _entryFile == null
                  ? Center(
                      child: Padding(
                        padding: EdgeInsets.all(16.0),
                        child: Text(
                          t('no_entry_document'),
                          style: TextStyle(color: theme.colorScheme.outline),
                        ),
                      ),
                    )
                  : MarkdownView(
                      text: _entryContent,
                      style: theme.textTheme.bodySmall,
                    ),
        ),
        const Divider(height: 1),
        _DepartmentInbox(
          department: widget.department,
          reportPath: _savedReportPath,
          composerFocus: _composerFocus,
          onOpenDocument: widget.onOpenDocument,
        ),
        const Divider(height: 1),
        Expanded(
          child: WorkspacePanel(
            department: widget.department,
            onOpenDocument: widget.onOpenDocument,
            inputFocusNode: _composerFocus,
            onReportSaved: (file) {
              if (mounted) {
                setState(() => _savedReportPath = file.path);
              }
            },
          ),
        ),
      ],
    );
  }
}

/// The Department's own Mission queue (PR47).
///
/// Lists every Mission assigned to [department] grouped under the four status
/// headers (Assigned / Running / Review / Completed), newest first. Driven by
/// a [ListenableBuilder] on [MissionService.instance], so a status change on
/// the Board is reflected here live and vice versa. Each group shows its
/// empty-state row when it has no Missions.
class _DepartmentInbox extends StatelessWidget {
  final String department;
  final String? reportPath;
  final FocusNode composerFocus;
  final ValueChanged<File>? onOpenDocument;

  const _DepartmentInbox({
    required this.department,
    required this.reportPath,
    required this.composerFocus,
    required this.onOpenDocument,
  });

  static const _groups = [
    MissionStatus.assigned,
    MissionStatus.running,
    MissionStatus.review,
    MissionStatus.completed,
  ];

  String _statusLabel(MissionStatus status) =>
      LocalizationService.instance.t('status_${status.name}');

  /// The Mission tiles for one status group, newest first. An empty group
  /// renders a dash row so every status header stays aligned.
  List<Widget> _groupTiles(
    ThemeData theme,
    String Function(String) t,
    MissionStatus status,
    List<Mission> missions,
  ) {
    final group = missions.where((m) => m.status == status).toList();
    if (group.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2.0),
          child: Text(
            '—',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ];
    }
    return [
      for (final mission in group.reversed)
        _MissionTile(
          mission: mission,
          reportPath: reportPath,
          composerFocus: composerFocus,
          onOpenDocument: onOpenDocument,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = LocalizationService.instance.t;
    return Container(
      color: theme.colorScheme.surfaceContainerLow,
      padding: const EdgeInsets.fromLTRB(12.0, 8.0, 12.0, 4.0),
      child: ListenableBuilder(
        listenable: MissionService.instance,
        builder: (context, _) {
          final missions = MissionService.instance.missions
              .where((m) => m.department == department)
              .toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.inbox_outlined,
                    size: 16,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    t('department_inbox'),
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (missions.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6.0),
                  child: Text(
                    t('no_mission_department'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 240),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final status in _groups) ...[
                          Padding(
                            padding: const EdgeInsets.only(top: 6.0, bottom: 2.0),
                            child: Text(
                              _statusLabel(status),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          ..._groupTiles(theme, t, status, missions),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// A single Mission row in the Department Inbox, with per-status actions.
class _MissionTile extends StatelessWidget {
  final Mission mission;
  final String? reportPath;
  final FocusNode composerFocus;
  final ValueChanged<File>? onOpenDocument;

  const _MissionTile({
    required this.mission,
    required this.reportPath,
    required this.composerFocus,
    required this.onOpenDocument,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = LocalizationService.instance.t;

    final Widget actions = switch (mission.status) {
      // Assigned: the Department accepts the work (PR45).
      MissionStatus.assigned => FilledButton.icon(
          onPressed: () =>
              MissionService.instance.acceptMission(mission.id),
          icon: const Icon(Icons.playlist_add_check, size: 18),
          label: Text(t('accept_mission')),
        ),
      // Running: keep working in the chat, then submit the saved report.
      MissionStatus.running => Row(
          children: [
            OutlinedButton.icon(
              onPressed: () => composerFocus.requestFocus(),
              icon: const Icon(Icons.chat_bubble_outline, size: 18),
              label: Text(t('continue_mission')),
            ),
            const SizedBox(width: 8),
            if (reportPath == null || reportPath!.isEmpty)
              Expanded(
                child: Text(
                  t('produce_report_first'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              FilledButton.icon(
                onPressed: () =>
                    MissionService.instance.markReview(mission.id, reportPath!),
                icon: const Icon(Icons.send_outlined, size: 18),
                label: Text(t('submit_work_report')),
              ),
          ],
        ),
      // Review / Completed: open the submitted report in a Document tab.
      MissionStatus.review || MissionStatus.completed => OutlinedButton.icon(
          onPressed: mission.reportPath.isEmpty
              ? null
              : () => onOpenDocument?.call(File(mission.reportPath)),
          icon: const Icon(Icons.open_in_new, size: 18),
          label: Text(t('open')),
        ),
      MissionStatus.draft || MissionStatus.cancelled => const SizedBox.shrink(),
    };

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 2.0),
      padding: const EdgeInsets.fromLTRB(10.0, 6.0, 10.0, 8.0),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${mission.id} · ${mission.title}',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          if (mission.description.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2.0),
              child: Text(
                mission.description,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 6.0),
            child: actions,
          ),
        ],
      ),
    );
  }
}

/// A consistent entry point section for all Department workspaces.
class _WorkspaceEntrySection extends StatelessWidget {
  final String title;
  final bool loading;
  final bool hasEntry;
  final bool expanded;
  final VoidCallback onToggle;
  final VoidCallback? onOpen;
  final String? fileName;
  final Widget child;

  const _WorkspaceEntrySection({
    required this.title,
    required this.loading,
    required this.hasEntry,
    required this.expanded,
    required this.onToggle,
    required this.onOpen,
    required this.fileName,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      child: InkWell(
        onTap: onToggle,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12.0, 6.0, 6.0, 6.0),
              child: Row(
                children: [
                  Icon(
                    Icons.login_outlined,
                    size: 16,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    title,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (fileName != null) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        fileName!,
                        style: Theme.of(context).textTheme.labelSmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ] else
                    const Spacer(),
                  if (hasEntry && onOpen != null)
                    IconButton(
                      onPressed: onOpen,
                      tooltip: 'Open',
                      icon: const Icon(Icons.open_in_new, size: 16),
                      visualDensity: VisualDensity.compact,
                    ),
                  Icon(
                    expanded ? Icons.expand_more : Icons.chevron_right,
                    size: 18,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
            if (expanded)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12.0, 0.0, 12.0, 8.0),
                  child: child,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
