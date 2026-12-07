@goals-and-privacy
Feature: Goals and privacy
  As the people who run a website
  We want to set its goals and respect its visitors' privacy
  So that the analytics measures what the site is for, and no more

  Scenario: Adding a goal and deleting it again
    Given I am a logged in user with the "editor" user
    When I add the goal "Products page" for visits to pages whose URL contains "products.html"
    Then the goals should list "Products page"
    When I delete the goal "Products page"
    Then the goals should not list "Products page"

  Scenario: Visitors' IP addresses are masked, and the mask can change
    Given I am a logged in user with the "administrator" user
    Then visitors' IP addresses should be masked by 2 bytes
    When I mask 3 bytes of visitors' IP addresses
    Then visitors' IP addresses should be masked by 3 bytes
    When I mask 2 bytes of visitors' IP addresses
    Then visitors' IP addresses should be masked by 2 bytes

  Scenario: A visitor opts out, and the next visit is not recorded
    Given I am not logged in
    When I visit the test page "index.html"
    Then the visit should be recorded
    When I opt out of being tracked on the test page "privacy.html"
    Then the test page "privacy.html" should say I am opted out
    When I visit the test page "products.html"
    Then the visit should not be recorded
