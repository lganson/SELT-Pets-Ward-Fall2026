# Feature: Final Presentation, Retrospective & Clean Database Destruction

---

## User Story 1: Application Clean Teardown & Database Destruction

**As the project development team,**  
**I want a reliable script and documented procedure to completely delete the application and destroy its database on command,**  
**So that we satisfy the course final deliverable requirements for data sanitation and app lifecycle closure.**

**Story Points: [1, 2, 3, 5, or 8]**

### Customer need
> "The final deliverable expected on the 5th sprint and presented on at the end of the semester. As part of the final deliverable, it will be expected for the application to be deleted and its database destroyed." — *One-PageSummary-Final.pdf*  
> "Each sprint should feature a tag of the sprint's final release, a retrospective, and a wiki summary." — *One-PageSummary-Final.pdf*

### Acceptance criteria

```gherkin
Feature: Project Teardown and Final Milestone Closure

  Scenario: Teardown task cleanly purges database and removes live resources (Happy Path)
    Given the project is ready for final delivery and evaluation
    When the team executes the teardown rake task "rails db:teardown_and_destroy"
    Then all user data, posts, booking records, and Active Storage attachments should be irreversibly wiped
    And the database should be dropped cleanly
    And Heroku dynos and add-ons should be decommissioned with verified audit output

  Scenario: Final release tagging and wiki summaries exist
    Given Sprint 5 is finalized
    When inspecting the Git repository
    Then release tags "v1.0", "v2.0", "v3.0", "v4.0", and "v5.0" should exist
    And each sprint must have an associated retrospective and wiki summary document
```

### Test that proves this story is done
- **Cucumber:** `features/teardown.feature`
- **RSpec:** `spec/tasks/teardown_rake_spec.rb`
- **Seams, doubles, fixtures needed:** Mock database connection teardown test; Heroku CLI automation script.

### Definition of done
- [ ] All acceptance scenarios pass
- [ ] RSpec examples above pass
- [ ] Task issues linked below are closed
- [ ] Merged to the default branch through a reviewed merge request

### Tasks
- [ ] #TBD: Create custom Rake task `lib/tasks/teardown.rake` to cleanly wipe local/test data
- [ ] #TBD: Document Heroku app deletion steps (`heroku apps:destroy`) in `planning/teardown_guide.md`
- [ ] #TBD: Compile Sprint 1-5 retrospective templates and wiki documentation

/label ~"User Story" ~"Sprint 5" ~"Release"
