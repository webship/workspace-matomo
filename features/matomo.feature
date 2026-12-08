Feature: The Matomo plugin on the dashboard
  Once the plugin is activated and installed, the sites folders offer the Matomo builder, each AI folder lists the
  items of its kind the plugin ships, and Settings lists the plugin with its own page.

  # Settings lists every plugin that was added; the package and what the plugin ships are on its own page.
  Scenario: Settings lists the plugin, and its own page names its package and what it ships
    Given I am on "/settings"
     Then I should see "Matomo"
     When I go to "/settings/plugin/matomo"
     Then I should see "@webship.co/workspace-matomo"
      And I should see "cmd-matomo-project.sh"
      And I should see "matomo-site-builder"

  Scenario: A sites folder offers the Matomo builder
    Given I am on "/dev"
     Then "option[value='cmd-matomo-project.sh']" should be attached

  # The AI folders are searched by name: with every plugin on, a folder lists more than one page of items.
  Scenario: The AI Agents folder lists the agents the plugin ships
    Given I am on "/ai-agents?q=matomo-"
     Then I should see "matomo-site-builder"
      And I should see "matomo-tester"

  Scenario: The AI Skills folder lists the skill the plugin ships
    Given I am on "/ai-skills?q=matomo-scenarios"
     Then I should see "matomo-scenarios"

  Scenario: The AI Commands folder lists the command the plugin ships
    Given I am on "/ai-commands?q=matomo-test"
     Then I should see "matomo-test"

  Scenario: The AI Prompts folder lists the prompt the plugin ships
    Given I am on "/ai-prompts?q=matomo-"
     Then I should see "matomo-build-and-test"
