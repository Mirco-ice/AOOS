import 'dart:io';

import 'package:flutter/material.dart';
import '../framework/command_manager.dart';
import '../framework/keyboard_handler.dart';
import '../localization/localization_service.dart';
import '../services/runtime_folder_service.dart';
import '../widgets/board_workspace.dart';
import '../widgets/custom_app_bar.dart';
import '../widgets/custom_status_bar.dart';
import '../widgets/runtime_explorer.dart';
import '../widgets/workspace_panel.dart';

/// Main workspace shell with three resizable panels:
///   LEFT   = Governance / Organization (Board, Departments)
///   CENTER = Conversation Workspace (primary, largest)
///   RIGHT  = Runtime Explorer (browse only)
class WorkspaceLayout extends StatefulWidget {
  const WorkspaceLayout({super.key});

  @override
  State<WorkspaceLayout> createState() => _WorkspaceLayoutState();
}

class _WorkspaceLayoutState extends State<WorkspaceLayout> {
  static const double _defaultFraction = 0.20;
  static const double _minFraction = 0.10;
  static const double _minCenterFraction = 0.20;

  late final CommandManager _commandManager;

  // Panel widths as fractions of total width. Persisted for the session.
  double _leftFraction = _defaultFraction;
  double _rightFraction = _defaultFraction;

  @override
  void initState() {
    super.initState();
    _commandManager = CommandManager();
    _registerDefaultCommands();
  }

  void _registerDefaultCommands() {
    final t = LocalizationService.instance.t;
    _commandManager.register(WorkspaceCommand(
      id: CommandIds.refresh,
      label: t('refresh'),
      icon: Icons.refresh,
      onExecute: () {},
    ));
    _commandManager.register(WorkspaceCommand(
      id: CommandIds.search,
      label: t('search'),
      icon: Icons.search,
      onExecute: () {},
    ));
    _commandManager.register(WorkspaceCommand(
      id: CommandIds.escape,
      label: t('escape'),
      icon: Icons.close,
      onExecute: () {},
    ));
  }

  @override
  Widget build(BuildContext context) {
    return WorkspaceKeyboardHandler(
      commandManager: _commandManager,
      child: Scaffold(
        appBar: const CustomAppBar(),
        body: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final totalWidth = constraints.maxWidth;
                  final leftWidth = totalWidth * _leftFraction;
                  final rightWidth = totalWidth * _rightFraction;
                  return Row(
                    children: [
                      SizedBox(
                        width: leftWidth,
                        child: const _GovernancePanel(),
                      ),
                      _PanelDivider(
                        onHorizontalDragUpdate: (dx) {
                          setState(() {
                            _leftFraction = (_leftFraction + dx / totalWidth)
                                .clamp(
                              _minFraction,
                              1 - _rightFraction - _minCenterFraction,
                            )
                                .toDouble();
                          });
                        },
                      ),
                      // Center panel: the Board and the Department are two
                      // different products with entirely different layouts.
                      // Both stay alive so their state survives switching.
                      Expanded(
                        child: ListenableBuilder(
                          listenable: RuntimeFolderService.instance,
                          builder: (context, _) {
                            final isBoard =
                                RuntimeFolderService.instance.workspaceMode ==
                                    WorkspaceMode.board;
                            return IndexedStack(
                              index: isBoard ? 0 : 1,
                              children: const [
                                BoardWorkspace(),
                                WorkspacePanel(),
                              ],
                            );
                          },
                        ),
                      ),
                      _PanelDivider(
                        onHorizontalDragUpdate: (dx) {
                          setState(() {
                            _rightFraction = (_rightFraction - dx / totalWidth)
                                .clamp(
                              _minFraction,
                              1 - _leftFraction - _minCenterFraction,
                            )
                                .toDouble();
                          });
                        },
                      ),
                      SizedBox(
                        width: rightWidth,
                        child: const RuntimeExplorer(),
                      ),
                    ],
                  );
                },
              ),
            ),
            const CustomStatusBar(),
          ],
        ),
      ),
    );
  }
}

/// Draggable divider between two panels.
class _PanelDivider extends StatelessWidget {
  final ValueChanged<double> onHorizontalDragUpdate;

  const _PanelDivider({required this.onHorizontalDragUpdate});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.resizeLeftRight,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (details) =>
            onHorizontalDragUpdate(details.delta.dx),
        child: Container(
          width: 8,
          color: Colors.transparent,
          alignment: Alignment.center,
          child: Container(
            width: 2,
            height: double.infinity,
            color: theme.colorScheme.outlineVariant,
          ),
        ),
      ),
    );
  }
}

/// LEFT panel: Governance / Organization.
/// Displays the Board (`01_Governance`) and the Departments
/// (`04_Workspace/Departments`) straight from the real Runtime folder.
class _GovernancePanel extends StatelessWidget {
  const _GovernancePanel();

  /// Prompts for a name and creates a real Department folder + README in the
  /// Runtime. Returns true when created, false when cancelled or failed.
  Future<bool> _createDepartment(BuildContext context) async {
    final service = RuntimeFolderService.instance;
    final t = LocalizationService.instance.t;
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(t('new_department')),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            labelText: t('department_name'),
            hintText: t('dept_name_hint'),
          ),
          onSubmitted: (value) => Navigator.of(dialogContext).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: Text(t('create')),
          ),
        ],
      ),
    );
    controller.dispose();

    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty) return false;

    final created = await service.createDepartment(trimmed);
    if (created) service.selectDepartment(trimmed);
    return created;
  }

  /// The `01_Governance` folder in the Runtime root, when present.
  RuntimeFolderEntry? _findBoardFolder(RuntimeFolderService service) {
    final root = service.rootPath;
    if (root == null || root.isEmpty) return null;
    for (final entry in service.listChildren(root)) {
      if (entry.isDirectory &&
          entry.name == RuntimeFolderService.governanceFolder) {
        return entry;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = RuntimeFolderService.instance;
    final t = LocalizationService.instance.t;

    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final boardFolder = _findBoardFolder(service);
        final departments = service.departments;

        return Container(
          color: theme.colorScheme.surfaceDim,
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: Row(
                  children: [
                    Icon(
                      Icons.account_balance_outlined,
                      size: 16,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        t('governance'),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              // + New Department button
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: service.hasFolder
                        ? () => _createDepartment(context)
                        : null,
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(t('new_department')),
                  ),
                ),
              ),
              const Divider(height: 1),

              // Board + Departments tree
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _GovernanceSectionHeader(title: t('board')),
                      if (boardFolder == null)
                        _EmptyRow(t('no_board'))
                      else
                        _GovernanceBoardNode(
                          service: service,
                          folderName: boardFolder.name,
                        ),
                      const Divider(height: 1),
                      _GovernanceSectionHeader(title: t('departments')),
                      if (departments.isEmpty)
                        _EmptyRow(t('no_departments'))
                      else
                        for (final name in departments)
                          _GovernanceDepartmentNode(
                            service: service,
                            name: name,
                          ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Small section header inside the Governance panel.
class _GovernanceSectionHeader extends StatelessWidget {
  final String title;

  const _GovernanceSectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
      child: Text(
        title,
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// Empty placeholder row.
class _EmptyRow extends StatelessWidget {
  final String text;

  const _EmptyRow(this.text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// A single selectable Board Workspace node in the Governance panel.
///
/// Tapping the Board selects it as the active workspace (switching the
/// WorkspaceMode to board and clearing the selected Department). The Board is
/// not browsed like a folder tree: it is a workspace that governs.
class _GovernanceBoardNode extends StatelessWidget {
  final RuntimeFolderService service;
  final String folderName;

  const _GovernanceBoardNode({
    required this.service,
    required this.folderName,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = LocalizationService.instance.t;
    final selected = service.workspaceMode == WorkspaceMode.board;
    return ListTile(
      dense: true,
      selected: selected,
      selectedTileColor: theme.colorScheme.primaryContainer
          .withValues(alpha: 0.4),
      onTap: () => service.selectBoard(),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 8.0, vertical: 0),
      leading: Icon(
        Icons.account_balance_outlined,
        size: 16,
        color: selected
            ? theme.colorScheme.primary
            : theme.colorScheme.onSurfaceVariant,
      ),
      title: Text(
        t('board_workspace'),
        style: theme.textTheme.bodySmall?.copyWith(
          fontWeight: selected ? FontWeight.bold : null,
        ),
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        folderName,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// A single expandable Department node in the Governance tree.
///
/// Tapping a Department selects it (updates the WorkflowService target) and
/// expands/collapses its README, which is browse-only.
class _GovernanceDepartmentNode extends StatefulWidget {
  final RuntimeFolderService service;
  final String name;

  const _GovernanceDepartmentNode({required this.service, required this.name});

  @override
  State<_GovernanceDepartmentNode> createState() =>
      _GovernanceDepartmentNodeState();
}

class _GovernanceDepartmentNodeState extends State<_GovernanceDepartmentNode> {
  late bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = widget.service;
    final selected = service.selectedDepartment == widget.name;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          dense: true,
          selected: selected,
          selectedTileColor: theme.colorScheme.primaryContainer
              .withValues(alpha: 0.4),
          onTap: () {
            service.selectDepartment(widget.name);
            setState(() => _expanded = !_expanded);
          },
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 8.0, vertical: 0),
          leading: Icon(
            _expanded ? Icons.arrow_drop_down : Icons.arrow_right,
            size: 16,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          title: Row(
            children: [
              Icon(
                _expanded
                    ? Icons.folder_open_outlined
                    : Icons.folder_outlined,
                size: 16,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  widget.name,
                  style: theme.textTheme.bodySmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        if (_expanded)
          Padding(
            padding: const EdgeInsets.only(left: 12.0),
            child: _GovernanceFileNode(
              service: service,
              path: '${service.rootPath}/${RuntimeFolderService.departmentsFolder}'
                  '/${widget.name}/README.md',
            ),
          ),
      ],
    );
  }
}

/// A browse-only Markdown row inside a Department.
class _GovernanceFileNode extends StatelessWidget {
  final RuntimeFolderService service;
  final String path;

  const _GovernanceFileNode({required this.service, required this.path});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      dense: true,
      onTap: () => service.selectFile(File(path)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 0),
      leading: const SizedBox(width: 16),
      title: Row(
        children: [
          Icon(
            Icons.description_outlined,
            size: 16,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'README.md',
              style: theme.textTheme.bodySmall,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
