Feature: The app answers and its accounts work
  As the owner of the app
  I want the login form, each default account and the production build to work
  So that a build that came out broken is caught before anything else is tested

  # Placed by the workspace's testing setup as a starting point: it is yours to change.
  # The accounts are the default ones (cmd-tools-phoenix-mix.sh --add-users); a scenario logs in by a
  # handle of the users registry in cucumber.js, so no password is written here.

  @critical
  Scenario: A visitor who opens the list of products is sent to the login form
    Given I open "/"
    Then the page "/products" should ask for a login
    And I should see the login form
    And I should not be logged in

  @critical
  Scenario Outline: The <account> account logs in
    Given I am a logged in user with the "<account>" user
    Then I should be logged in as "<account>"

    Examples:
      | account       |
      | administrator |
      | editor        |

  Scenario: The product form shows the error of each field, as a production build
    Given I am a logged in user with the "administrator" user
    When I open "/products/new"
    And I send the form with "Save Product"
    Then the field "Name" should show the error "can't be blank"
    And the app should be served as a production build
    And every form of the page should carry a security token

  Scenario: Logging out ends the session
    Given I am a logged in user with the "editor" user
    When I log out
    Then I should not be logged in
