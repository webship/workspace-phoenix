Feature: The protections of the app

  Scenario: The forms of the login page carry a security token
    Given I open "/users/log-in"
    Then every form of the page should carry a security token

  @js-off
  Scenario: A logout with an expired security token is refused
    Given I am a logged in user with the "editor" user
    When I open "/products"
    And I use the link "Log out" with an expired security token
    Then I should be on an error page with the status 403
    And I should be logged in as "editor"

  Scenario: The session cookie is kept from scripts and sent over HTTPS only
    Given I am a logged in user with the "administrator" user
    Then the session cookie should be kept from scripts and sent over HTTPS only
