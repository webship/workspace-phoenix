Feature: The login and the session
  The accounts are the default ones (cmd-tools-phoenix-mix.sh --add-users); a scenario logs in by a
  handle of the users registry, and never creates or deletes an account.

  Scenario: An account logs in with the login form and out again
    When I log in as "administrator" with the login form
    Then I should see the message "Welcome back!"
    And I should be logged in as "administrator"
    When I log out
    Then I should not be logged in

  Scenario: A login link sent by email logs the account in
    When I ask for a login link for "editor"
    Then an email with the subject "Log in instructions" should be sent to "editor"
    When I follow the link of the latest email to "editor"
    And I send the form with "Log me in only this time"
    Then I should be logged in as "editor"
    And the login should not be remembered on this device

  Scenario: The list of products asks a visitor for a login
    Given I open "/"
    Then the page "/products" should ask for a login
    And I should see the message "You must log in to access this page."
