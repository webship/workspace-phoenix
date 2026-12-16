Feature: The product form
  A record a scenario makes, it deletes.

  Scenario: A field is checked as it is typed in
    Given I am a logged in user with the "administrator" user
    When I open "/products/new"
    And I change the field "Name" to ""
    Then the field "Name" should show the error "can't be blank"

  Scenario: An empty form is sent back with the error of each field
    Given I am a logged in user with the "administrator" user
    When I open "/products/new"
    And I send the form with "Save Product"
    Then the form should have been sent back to me
    And the field "Price" should show the error "can't be blank"

  Scenario: A product is made and deleted
    Given I am a logged in user with the "administrator" user
    When I open "/products/new"
    And I fill in "Name" with "Webship example product"
    And I fill in "Description" with "Made by an example feature"
    And I fill in "Price" with "3"
    And I send the form with "Save Product"
    Then I should see the message "Product created successfully"
    And the list should show the record "Webship example product"
    When I press "Delete" in the record "Webship example product" and confirm
    Then the list should not show the record "Webship example product"
