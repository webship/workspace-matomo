@site
Feature: The reports of the test website
  A first feature of a Matomo site of the Webship Workspace, placed by the testing setup: an account with view access
  reads yesterday's figures, where the visitors came from and the visits log; a visit to a test page is recorded. It
  passes on a site built with --install --add-users --sample-data; add your own features beside it.

  Scenario: Yesterday's figures on the dashboard
    Given I am a logged in user with the "viewer" user
    When I open the dashboard
    Then the dashboard should show the widget "Visits Overview"
    And the figure "Visits" should read "5"
    And the figure "Pageviews" should read "8"

  Scenario: Where yesterday's visitors came from
    Given I am a logged in user with the "viewer" user
    When I open the "All Channels" report under "Acquisition"
    Then the report should list "Websites" with 2 in "Visits"
    And the report should list "Campaigns" with 1 in "Visits"

  Scenario: Yesterday's visits, one by one
    Given I am a logged in user with the "editor" user
    When I open the "Visits Log" report under "Visitors"
    Then the visits log should list 5 visits
    And the visits log should show a visit with "Campaign: webship-newsletter" and "Contact page"

  Scenario: A visit to a test page is recorded
    Given I am not logged in
    When I visit the test page "index.html"
    Then the visit should be recorded
