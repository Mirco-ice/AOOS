import 'dart:io';

import 'package:flutter/material.dart';
import '../framework/command_manager.dart';
import '../framework/keyboard_handler.dart';
import '../localization/localization_service.dart';
import '../services/model_service.dart';
import '../services/runtime_folder_service.dart';
import '../services/runtime_loader_service.dart';
import '../widgets/board_workspace.dart';
import '../widgets/conversation_list_panel.dart';
import '../widgets/custom_app_bar.dart';
import '../widgets/custom_status_bar.dart';
import '../widgets/department_workspace.dart';
import '../widgets/runtime_explorer.dart';
import '../widgets/runtime_preview_panel.dart';
import '../widgets/runtime_properties_panel.dart';
import '../widgets/workspace_panel.dart';
import '../widgets/workspace_tabs.dart';

/// Main workspace shell with three resizable panels:
///   LEFT   = Conversation List (grouped by Department)
///   CENTER = Tabbed Conversation Workspace (primary, largest)
///   RIGHT  = Runtime Explorer (browse only)
///
/// PR39: the center panel is a browser-style tab bar (`Board │ PR38 │ +`).
/// Each tab keeps its own Conversation alive; switching tabs preserves state.
class WorkspaceLayout extends StatefulWidget {
  const WorkspaceLayout({super.key});

  @override
  State<WorkspaceLayout> createState() => _WorkspaceLayoutState();
}

class _WorkspaceLayoutState extends State<WorkspaceLayout> {
  static const double _defaultFraction = 0.25;
  static const double _minFraction = 0.10;
  static const double _minCenterFraction = 0.20;

  late final CommandManager _commandManager;

  // Panel widths as fractions of total width. Persisted for the session.
  double _leftFraction = _defaultFraction;
  double _rightFraction = _defaultFraction;

  // Whether the left Conversation sidebar is collapsed to a rail.
  bool _leftCollapsed = false;
  static const double _leftRailWidth = 40.0;

  // Center tabs. The Board tab is pinned and always present.
  final List<WorkspaceTabInfo> _tabs = <WorkspaceTabInfo>[
    const WorkspaceTabInfo(
      id: 'board',
      title: '',
      kind: WorkspaceTabKind.board,
    ),
  ];
  int _activeIndex = 0;

  @override
  void initState() {
    super.initState();
    _commandManager = CommandManager();
    _registerDefaultCommands();
    // Detect local AI models on launch so Execute uses the real Agent out of
    // the box; the app bar selector updates when the list changes.
    ModelService.instance.refresh();
  }

  /// Opens [tab]: activates an existing tab with the same [WorkspaceTabInfo.id]
  /// or adds a new one and makes it active.
  void _openTab(WorkspaceTabInfo tab) {
    setState(() {
      final existing = _tabs.indexWhere((t) => t.id == tab.id);
      if (existing >= 0) {
        _activeIndex = existing;
      } else {
        _tabs.add(tab);
        _activeIndex = _tabs.length - 1;
      }
    });
  }

  /// Board tab (pinned, always present).
  void _openBoard() {
    _openTab(const WorkspaceTabInfo(
      id: 'board',
      title: '',
      kind: WorkspaceTabKind.board,
    ));
  }

  /// A Conversation tab for [department], titled by the department name (M3).
  /// Opening any report of a department switches to that department's tab.
  void _openConversation(String department) {
    _openTab(WorkspaceTabInfo(
      id: 'conversation:$department',
      title: department,
      kind: WorkspaceTabKind.conversation,
      department: department,
    ));
  }

  /// A read-only Markdown document opened from the Runtime Explorer.
  void _openDocument(File file) {
    _openTab(WorkspaceTabInfo(
      id: 'document:${file.path}',
      title: file.path.split(RegExp(r'[/\\]')).last,
      kind: WorkspaceTabKind.document,
      file: file,
    ));
  }

  /// Adds a new Conversation tab.
  ///
  /// D3: it follows the currently selected sidebar Department — pinned to it
  /// and titled by it. With no department selected it is a generic
  /// 'New Conversation' tab that follows the global selection.
  void _addConversationTab() {
    setState(() {
      final t = LocalizationService.instance.t;
      final dept = RuntimeFolderService.instance.selectedDepartment;
      final pinned = dept != null && dept.isNotEmpty;
      _tabs.add(WorkspaceTabInfo(
        id: 'conversation:new:${DateTime.now().microsecondsSinceEpoch}',
        title: pinned ? dept : t('new_conversation'),
        kind: WorkspaceTabKind.conversation,
        department: pinned ? dept : null,
      ));
      _activeIndex = _tabs.length - 1;
    });
  }

  /// Closes the tab at [index]. The pinned Board tab cannot be closed.
  void _closeTab(int index) {
    if (index >= _tabs.length || !_tabs[index].isClosable) return;
    setState(() {
      _tabs.removeAt(index);
      if (_activeIndex >= _tabs.length) {
        _activeIndex = _tabs.length - 1;
      }
    });
  }

  /// Collapses or restores the left Conversation sidebar.
  void _toggleLeftCollapsed() {
    setState(() => _leftCollapsed = !_leftCollapsed);
  }

  /// Moves the tab at [from] to [to], keeping the active tab focused.
  void _reorderTabs(int from, int to) {
    if (from < 0 || from >= _tabs.length || to < 0 || to >= _tabs.length) {
      return;
    }
    setState(() {
      final tab = _tabs.removeAt(from);
      _tabs.insert(to, tab);
      _activeIndex = to;
    });
  }

  @override
  void dispose() {
    _commandManager.dispose();
    super.dispose();
  }

  void _registerDefaultCommands() {
    final t = LocalizationService.instance.t;
    _commandManager.register(WorkspaceCommand(
      id: CommandIds.refresh,
      label: t('refresh'),
      icon: Icons.refresh,
      onExecute: _refreshRuntime,
    ));
    _commandManager.register(WorkspaceCommand(
      id: CommandIds.newObject,
      label: t('new_conversation'),
      icon: Icons.add,
      onExecute: _addConversationTab,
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

  /// Re-lists the Runtime: reloads the index when a Runtime is open so the
  /// Explorer and sidebar pick up any filesystem changes.
  void _refreshRuntime() {
    final root = RuntimeFolderService.instance.rootPath;
    if (root == null || root.isEmpty) return;
    RuntimeLoaderService.instance.load(root);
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
                      if (_leftCollapsed)
                        _CollapsedRail(onExpand: _toggleLeftCollapsed)
                      else
                        SizedBox(
                          width: leftWidth,
                          child: ConversationListPanel(
                            onOpenBoard: _openBoard,
                            onOpenConversation: _openConversation,
                            onOpenDocument: _openDocument,
                            onCollapse: _toggleLeftCollapsed,
                          ),
                        ),
                      _PanelDivider(
                        onHorizontalDragUpdate: _leftCollapsed
                            ? null
                            : (dx) {
                                setState(() {
                                  _leftFraction = (_leftFraction +
                                          dx / totalWidth)
                                      .clamp(
                                    _minFraction,
                                    1 - _rightFraction - _minCenterFraction,
                                  )
                                      .toDouble();
                                });
                              },
                      ),
                      // Center panel: browser-style tabs. Each tab stays alive
                      // so its Conversation state survives switching.
                      Expanded(
                        child: Column(
                          children: [
                            WorkspaceTabBar(
                              tabs: _tabs,
                              activeIndex: _activeIndex,
                              onSelect: (i) =>
                                  setState(() => _activeIndex = i),
                              onClose: _closeTab,
                              onAdd: _addConversationTab,
                              onReorder: _reorderTabs,
                            ),
                            const Divider(height: 1),
                            Expanded(
                              child: IndexedStack(
                                index: _activeIndex,
                                children: [
                                  for (final tab in _tabs)
                                    _buildTabContent(tab),
                                ],
                              ),
                            ),
                          ],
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
                        child: Column(
                          children: [
                            Expanded(child: RuntimeExplorer(onOpenInTab: _openDocument)),
                            const Divider(height: 1),
                            const RuntimePreviewPanel(),
                            const Divider(height: 1),
                            const RuntimePropertiesPanel(),
                          ],
                        ),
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

  /// Builds the content widget for [tab]. Board and Conversation tabs keep
  /// their own state; Document tabs are read-only Markdown viewers.
  Widget _buildTabContent(WorkspaceTabInfo tab) {
    switch (tab.kind) {
      case WorkspaceTabKind.board:
        return BoardWorkspace(onOpenDepartment: _openConversation);
      case WorkspaceTabKind.conversation:
        final department = tab.department;
        if (department == null || department.isEmpty) {
          return WorkspacePanel(onOpenDocument: _openDocument);
        }
        return DepartmentWorkspace(
          department: department,
          onOpenDocument: _openDocument,
        );
      case WorkspaceTabKind.document:
        return DocumentTab(file: tab.file!);
    }
  }
}

/// Draggable divider between two panels.
class _PanelDivider extends StatelessWidget {
  final ValueChanged<double>? onHorizontalDragUpdate;

  const _PanelDivider({this.onHorizontalDragUpdate});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.resizeLeftRight,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: onHorizontalDragUpdate == null
            ? null
            : (details) => onHorizontalDragUpdate!(details.delta.dx),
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

/// Narrow vertical rail shown instead of the Conversation sidebar when it is
/// collapsed. Tapping the chevron restores the sidebar.
class _CollapsedRail extends StatelessWidget {
  final VoidCallback onExpand;

  const _CollapsedRail({required this.onExpand});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: _WorkspaceLayoutState._leftRailWidth,
      color: theme.colorScheme.surfaceDim,
      child: Column(
        children: [
          IconButton(
            onPressed: onExpand,
            tooltip: 'Expand',
            icon: const Icon(Icons.chevron_right, size: 18),
          ),
        ],
      ),
    );
  }
}

