import 'package:flutter_test/flutter_test.dart';

import 'package:aoos_workbench/shared/services/runtime_folder_service.dart';
import 'package:aoos_workbench/shared/services/runtime_loader.dart';
import 'package:aoos_workbench/shared/services/runtime_prompt_builder.dart';

void main() {
  const builder = RuntimePromptBuilder();

  RuntimeSession session({
    String startContent = '',
    String departmentContent = '',
    String workspaceContent = '',
    String department = 'Architecture',
    String agentIdentity = '',
  }) {
    return RuntimeSession(
      rootPath: '/runtime',
      startContent: startContent,
      department: department,
      departmentContent: departmentContent,
      workspaceContent: workspaceContent,
      workspaceMode: WorkspaceMode.department,
      agentIdentity: agentIdentity.isEmpty ? 'AOOS $department' : agentIdentity,
    );
  }

  group('RuntimePromptBuilder (PR55)', () {
    test('builds the system prompt from START_HERE + README + workspace', () {
      final prompt = builder.build(session(
        startContent: '# START_HERE\n\n用繁體中文回覆所有工作。',
        departmentContent: '# Architecture\n\nDepartment profile.',
        workspaceContent: '# 00_Incoming\n\nRFC content.',
      ));

      expect(prompt, contains('# START_HERE'));
      expect(prompt, contains('用繁體中文回覆所有工作。'));
      expect(prompt, contains('# Architecture'));
      expect(prompt, contains('Department profile.'));
      expect(prompt, contains('# 00_Incoming'));
      expect(prompt, contains('RFC content.'));
    });

    test('orders sections in Runtime boot order', () {
      final prompt = builder.build(session(
        startContent: 'START',
        departmentContent: 'README',
        workspaceContent: 'WS',
      ));

      expect(prompt.indexOf('START_HERE'), lessThan(prompt.indexOf('Department Profile')));
      expect(
        prompt.indexOf('Department Profile'),
        lessThan(prompt.indexOf('Department Workspace')),
      );
    });

    test('omits sections the Runtime did not load', () {
      final prompt = builder.build(session(
        startContent: 'Only START_HERE',
        departmentContent: '',
        workspaceContent: '',
      ));

      expect(prompt, contains('Only START_HERE'));
      expect(prompt, isNot(contains('Department Profile')));
      expect(prompt, isNot(contains('Department Workspace')));
    });

    test('injects the Runtime-first instruction', () {
      final prompt = builder.build(session(
        startContent: 'START_HERE content',
      ));

      expect(prompt, contains('single source of truth'));
      expect(prompt, contains('the Runtime wins'));
    });

    test('carries the Traditional Chinese working-language policy', () {
      final prompt = builder.build(session(
        startContent: 'language policy: 繁體中文',
      ));

      expect(prompt, contains('Traditional Chinese'));
    });
  });
}
