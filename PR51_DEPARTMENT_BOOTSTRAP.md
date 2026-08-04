# PR51: Department Bootstrap

## Objective

Create a standardized template structure for Department workspaces that:

1. Provides consistent structure for all Department workspaces
2. Automates workspace creation when departments are first accessed
3. Ensures departments have essential files and folder structure
4. Maintains alignment with AOOS architecture principles

## Implementation

### Templates Created

Located in: `assets/runtime_templates/department/`

#### Root Files
- **README.md** - Department overview and responsibilities
- **START_HERE.md** - Welcome document for the Department workspace

#### Subdirectories
- **00_Inbox** - Tasks and items that need attention
- **01_Working** - Active work in progress
- **02_Review** - Work awaiting review or approval
- **03_Completed** - Completed items and final deliverables
- **Reports/** - Department work reports

### Modified Files

#### DepartmentRouter (`lib/shared/services/department_router.dart`)
- Added `templateRoot` constant pointing to template directory
- Enhanced `ensureWorkspace()` to:
  - Create directory if it doesn't exist
  - Copy template files (README.md, START_HERE.md)
  - Create subdirectories with .gitkeep files
  - Create Reports folder with README
  - Refresh Runtime Explorer on completion

#### DepartmentPage (`lib/features/department/department_page.dart`)
- Updated `_DepartmentCard` to show workspace existence status
- Added `workspaceExists()` check that triggers when selecting a department

#### DepartmentWorkspace (`lib/shared/widgets/department_workspace.dart`)
- Added `_ensureWorkspaceExists()` method
- Modified `build()` to use `FutureBuilder` for bootstrap
- Displays loading indicator during workspace creation
- Falls back to department name in conversation section

### Workflow

1. User selects a Department from the Department list
2. DepartmentWorkspace checks if workspace exists
3. If workspace doesn't exist:
   - Shows loading indicator
   - Calls `DepartmentRouter().ensureWorkspace()`
   - Copies all template files
   - Creates folder structure
4. Displays workspace entry document (START_HERE.md)
5. Conversation area appears below

### Template Files

#### START_HERE.md Content
```
# Welcome to the Department Workspace

This document serves as the starting point for this Department.

## What is a Department?

A Department in AOOS is responsible for executing assigned missions and delivering results. Departments work independently but must align with organizational governance and Board decisions.

## Department Responsibilities

- **Execute Missions**: Complete assigned work and deliver results
- **Maintain Workspace**: Keep this workspace organized with current work and completed items
- **Report Progress**: Provide regular updates on mission status
- **Store Reports**: Save completed work reports in this workspace

## Workspace Structure

- **00_Incoming**: Tasks and items that need attention
- **01_Working**: Active work in progress
- **02_Review**: Work awaiting review or approval
- **03_Completed**: Completed items and final reports
- **Reports**: All work reports produced by this Department

## Getting Started

1. Review the `00_Incoming` folder for new assignments
2. Move completed work to `01_Working`
3. Request review of work in `02_Review`
4. Archive completed items in `03_Completed`
5. Save all reports in the `Reports` folder

## Contact

For questions or support, contact the Department Head listed in the Board Governance documents.
```

## Benefits

1. **Consistency**: Every Department workspace has the same structure
2. **Automated Setup**: No manual creation required
3. **Clear Expectations**: Template documents explain department responsibilities
4. **Better UX**: Users immediately see workspace content on first access
5. **Standards Compliance**: Aligns with AOOS architectural principles

## Testing Checklist

- [ ] Select a Department that doesn't have a workspace
- [ ] Verify workspace is created with all template files
- [ ] Check START_HERE.md is displayed on workspace entry
- [ ] Verify all subdirectories exist
- [ ] Check Runtime Explorer shows the new department folder
- [ ] Select another Department (should not recreate workspace)
- [ ] Test with existing workspace (should show it immediately)

## Future Enhancements

- Add custom icons for each subdirectory
- Include default mission templates
- Add Board governance references
- Provide workflow templates for common mission types
- Add Department-specific metadata fields

## References

- PR41: Department Workspace Entry
- AOOS Runtime Architecture
- Department Workspace UI Design