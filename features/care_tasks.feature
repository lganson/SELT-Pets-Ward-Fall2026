Feature: Recurring care tasks

  Scenario: Owner configures a recurring care task on their pet profile
    Given I am logged in as "mowgli_mom"
    And I own a pet named "Mowgli"
    When I visit the page for pet "Mowgli"
    And I add a care task "Morning Feed" with 2 times per day, 15 minutes, and notes "Half cup dry food"
    Then I should see "Care task added"
    And I should see "Morning Feed x 2/day, 15 min" under Care Tasks
    And I should see "Half cup dry food" under Care Tasks

  Scenario: Care task names must be unique per pet
    Given I am logged in as "mowgli_mom"
    And I own a pet named "Mowgli"
    And "Mowgli" has a care task "Morning Feed"
    When I visit the page for pet "Mowgli"
    And I add a care task "Morning Feed" with 1 times per day
    Then I should see "Name has already been added for this pet"

  Scenario: Owner attaches previously saved care task when drafting a post
    Given I am logged in as "mowgli_mom"
    And I own a pet named "Mowgli"
    And "Mowgli" has a care task "Morning Feed"
    When I draft a post titled "Vacation Sitting" for "Mowgli" with saved care task "Morning Feed"
    Then I should see "Vacation Sitting" under My Posts
    When I visit the post "Vacation Sitting"
    Then I should see "Morning Feed x 2/day" under Care Routine
    And I should not see "No care tasks added yet."

  Scenario: Owner defines a new care task inline while creating a post
    Given I am logged in as "mowgli_mom"
    And I own a pet named "Mowgli"
    When I draft a post titled "Weekend Care" for "Mowgli" with inline care task "Evening Walk" with 1 times per day, 30 minutes, and notes "Leash by door"
    Then I should see "Weekend Care" under My Posts
    When I visit the post "Weekend Care"
    Then I should see "Evening Walk x 1/day, 30 min" under Care Routine
    And I should not see "No care tasks added yet."
    When I visit the page for pet "Mowgli"
    Then I should see "Evening Walk x 1/day, 30 min" under Care Tasks

  Scenario: Owner adds saved care task and removes care task on edit post page
    Given I am logged in as "mowgli_mom"
    And I own a pet named "Mowgli"
    And "Mowgli" has a care task "Morning Feed"
    And I have a post titled "Weekend Care" for "Mowgli"
    When I open the edit page for post "Weekend Care"
    Then I should see "No care tasks added yet."
    When I add the saved care task "Morning Feed" to the post
    Then I should see "Task added to post"
    And I should see "Morning Feed x 2/day" under Post Care Routine
    And I should not see "No care tasks added yet."
    When I remove the care task "Morning Feed" from the post
    Then I should see "Task removed from post"
    And I should see "No care tasks added yet."
    When I visit the page for pet "Mowgli"
    Then I should see "Morning Feed x 2/day" under Care Tasks

  Scenario: Owner configures a weekly care task for specific days of the week
    Given I am logged in as "mowgli_mom"
    And I own a pet named "Mowgli"
    When I visit the page for pet "Mowgli"
    And I add a care task "Litter Box" on days "Mon, Wed, Fri" with 1 times per day, 10 minutes, and notes "Scoop clean"
    Then I should see "Care task added"
    And I should see "Litter Box x 3/week on Mon, Wed, Fri, 10 min" under Care Tasks
    When I draft a post titled "Holiday Care" for "Mowgli" with saved care task "Litter Box"
    Then I should see "Holiday Care" under My Posts
    When I visit the post "Holiday Care"
    Then I should see "Litter Box x 3/week on Mon, Wed, Fri, 10 min" under Care Routine

  Scenario: Owner edits a care task on their pet profile
    Given I am logged in as "mowgli_mom"
    And I own a pet named "Mowgli"
    And "Mowgli" has a care task "Morning Feed"
    When I visit the page for pet "Mowgli"
    And I click "Edit" for care task "Morning Feed"
    And I update the care task name to "Early Morning Breakfast" with 1 times per day, 10 minutes, and notes "With a treat"
    Then I should see "Care task updated"
    And I should see "Early Morning Breakfast x 1/day, 10 min" under Care Tasks
    And I should see "With a treat" under Care Tasks
    And I should not see "Morning Feed"

  Scenario: Owner adds care tasks while creating a new pet
    Given I am logged in as "mowgli_mom"
    When I add a pet named "Bagheera" with species "Panther" and care task "Night Patrol" with 1 times per day, 45 minutes, and notes "Around the perimeter"
    Then I should see "Bagheera was added to My Pets"
    When I visit the page for pet "Bagheera"
    Then I should see "Night Patrol x 1/day, 45 min" under Care Tasks
    And I should see "Around the perimeter" under Care Tasks

  Scenario: Owner edits a care task from a post and is returned to the post
    Given I am logged in as "mowgli_mom"
    And I own a pet named "Mowgli"
    And "Mowgli" has a care task "Morning Feed"
    And I have a post titled "Weekend Care" for "Mowgli"
    When I open the edit page for post "Weekend Care"
    And I add the saved care task "Morning Feed" to the post
    And I click "Edit" for care task "Morning Feed"
    Then I should see "Edit Care Task for Mowgli"
    When I update the care task name to "Morning Feast" with 2 times per day, 20 minutes, and notes "Extra treat"
    Then I should see "Care task updated"
    And I should see "Post Care Routine"
    And I should see "Morning Feast x 2/day, 20 min" under Post Care Routine

  Scenario: Only care tasks for the selected pets in the post are visible
    Given I am logged in as "mowgli_mom"
    And I own a pet named "Mowgli"
    And I own a pet named "Baloo"
    And "Mowgli" has a care task "Mowgli Walk"
    And "Baloo" has a care task "Baloo Honey"
    And I have a post titled "Mowgli Care" for "Mowgli"
    When I open the edit page for post "Mowgli Care"
    Then I should see "Mowgli Walk"
    And I should not see "Baloo Honey"

  Scenario: Removing a pet from a post removes its care tasks from the post
    Given I am logged in as "mowgli_mom"
    And I own a pet named "Mowgli"
    And I own a pet named "Baloo"
    And "Mowgli" has a care task "Mowgli Walk"
    And "Baloo" has a care task "Baloo Honey"
    And I have a post titled "Double Care" for "Mowgli" and "Baloo"
    When I open the edit page for post "Double Care"
    And I add the saved care task "Mowgli Walk" to the post
    And I add the saved care task "Baloo Honey" to the post
    When I uncheck pet "Baloo"
    And I update the post
    When I visit the post "Double Care"
    Then I should see "Mowgli Walk" under Care Routine
    And I should not see "Baloo Honey"

  Scenario: Preserving care task inputs when adding an invalid care task on pet profile
    Given I am logged in as "mowgli_mom"
    And I own a pet named "Mowgli"
    When I visit the page for pet "Mowgli"
    And I add a care task "" on days "Mon, Wed" with 2 times per day, 20 minutes, and notes "With warm water"
    Then I should see "Name can't be blank"
    And the care task form on the pet page should preserve days "Mon, Wed", 2 times per day, 20 minutes, and notes "With warm water"

  Scenario: Task repeating zero times
    Given I am logged in as "mowgli_mom"
    And I own a pet named "Mowgli"
    When I visit the page for pet "Mowgli"
    And I add a care task "Walk" with 0 times per day
    Then I should see "Times per day must be at least 1"

  Scenario: Negative duration
    Given I am logged in as "mowgli_mom"
    And I own a pet named "Mowgli"
    When I visit the page for pet "Mowgli"
    And I add a care task "Play" with 1 times per day and -5 minutes
    Then I should see "Duration must be greater than 0"

  Scenario: Owner adds the vacation tasks
    Given I am logged in as "mowgli_mom"
    And I own a pet named "Mowgli"
    When I visit the page for pet "Mowgli"
    And I add a care task "Feed" with 2 times per day
    And I add a care task "Walk" with 1 times per day
    And I add a care task "Play" with 1 times per day and 20 minutes
    Then I should see "Feed x 2/day" under Care Tasks
    And I should see "Walk x 1/day" under Care Tasks
    And I should see "Play x 1/day, 20 min" under Care Tasks
