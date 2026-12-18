---
name: team3-gitlab-issue-manager
description: >-
  Cheatsheet and procedures for managing GitLab issues, milestones, child tasks, and merge requests
  for Team 3 using the GitLab MCP server. Use when creating or querying issues, breaking user stories
  into child tasks, tracking sprint status, or formatting MR descriptions.
---

# Team 3 GitLab Issue & MR Management Guide

This skill guides interaction with GitLab for Team 3 project tracking, sprint planning, and MR preparation using the GitLab MCP server.

---

## 1. Project Configuration & Identifiers

- **Host**: `https://research-git.uiowa.edu`
- **Project Path / ID**: `engr-classes/selt2026fall/project/team3`
- **Default Branch**: `main`
- **Heroku App**: `https://pets-ward-team3-ee3eddeaedf2.herokuapp.com/`

---

## 2. Issue Hierarchy & Conventions

Team 3 structures work into Parent User Stories and Child Tasks:

### A. Parent User Story
- **Labels**: `User Story`, a points label (`1 pt` to `8 pt`), a priority label (`High`, `Medium`, `Low`), and a board column label (`Backlog`, `To Do`, `In Progress`, `In Review`, `Done`). Sprints are milestones, not labels.
- **Milestone**: `Sprint X` (e.g. `Sprint 1`, `Sprint 2`). Its description lists the sprint goal, dates, and stories with points (AGENTS.md rule 17).
- **Template Structure**:
  ```markdown
  **As a [role],**
  **I want [capability],**
  **So that [business value].**

  **Story Points: [1, 2, 3, 5, or 8]**

  ### Customer need
  > "[Direct quote from Project Deliverables-Final.pdf or One-PageSummary-Final.pdf]"

  ### Acceptance criteria
  ```gherkin
  Feature: ...
    Scenario: ...
  ```

  ### Test that proves this story is done
  - **Cucumber:** `features/...`
  - **RSpec:** `spec/...`

  ### Definition of done
  - [ ] All acceptance scenarios pass
  - [ ] RSpec examples above pass
  - [ ] Task issues linked below are closed
  - [ ] Merged to the default branch through a reviewed merge request

  ### Tasks
  - [ ] #<child_task_iid_1>: <Task description>
  - [ ] #<child_task_iid_2>: <Task description>
  ```

### B. Child Task Issue
- **Labels**: `Task` and a priority label (`High`, `Medium`, `Low`).
- **Estimate**: hours set with GitLab time tracking (`/estimate 2h`) (AGENTS.md rule 16).
- **Milestone and assignee**: the same as the parent story.
- **Template Structure**:
  ```markdown
  **Parent story:** #<parent_story_iid>

  ## What to do
  <Detailed technical steps, files to create/edit, endpoints, migrations>

  ## Done when
  - [ ] <Specific acceptance criteria checklist item>
  - [ ] Tests for this task pass (`spec/...` or `features/...`)
  ```

---

## 3. Merge Request Description Format

Always draft MR descriptions matching `.gitlab/merge_request_templates/default.md`:

```markdown
### Description
<Story narrative, stakeholder value, and requirements covered>

---

### Changes Made
- **Database & Domain Models:**
  - Migrations, models, associations, validations
- **Controllers & Routing & Security:**
  - Controllers, actions, authentication/IDOR filters, routing
- **Views & UI Styling:**
  - ERB views, shared partials, navigation links, formatting
- **Test Suites (TDD / BDD):**
  - Cucumber scenarios and RSpec unit/request specs

---

### Related Issues
Closes #<parent_story_id>
Closes #<child_task_id_1>
Closes #<child_task_id_2>

---

### Additional Notes
- Impacted areas, migrations to run, demo seeds
- Test Results: RSpec examples/failures, Cucumber scenarios/steps, RuboCop offenses

---

### Merge Request Checklists
- [x] Code follows project coding guidelines.
- [x] Documentation reflects the changes made.
- [x] I have already covered the unit testing.
```

> **IMPORTANT**: Always format issue closures as **one `Closes #` per line**. If multiple issue numbers are combined on a single line, GitLab will only close the first one and leave remaining tasks open.
