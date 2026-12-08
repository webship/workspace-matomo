---
name: matomo-scenarios
description: Write webship-js scenarios for a Matomo site (the open-source web analytics) of the Webship Workspace from phrases that exist — the Matomo step pack's steps by area (signing in and out and a refused sign-in, the dashboard and its widgets, a report from the menu with its figures and rows, the visits log, the date range and the segments, goals and websites added and deleted, the IP mask, the test pages that carry the tracking code and their opt-out, what an account may do), the sample data they read, and the traps found on real sites. Use when writing or fixing a Matomo scenario.
---

# matomo-scenarios

Scenarios for a site built with the Matomo plugin (`bash cmd-matomo-project.sh <site> --install --add-users
--sample-data`) in a container-based workspace (DDEV by default), tested with webship-js and `@webship-js/matomo-steps`
once `bash cmd-tools-testing.sh <site>` set the project up. Every phrase below exists in the pack or in webship-js; a
scenario names no platform.

## Accounts

- `Given I am a logged in user with the "editor" user`. `administrator` has superuser access (websites, privacy),
  `editor` write access to the test website (reports, goals), `viewer` view access (reports only). `Given I am not
  logged in` is a visitor, for the test pages.
- The accounts are made by the build (`cmd-tools-matomo-cli.sh <site> --add-users`); a suite never creates or deletes
  one, and never writes a password: it signs in by the handle.

## Phrases by area

| Area | Steps |
| --- | --- |
| Session | `I am a logged in user with the "editor" user`, `I log in with the "viewer" user`, `I log in as "…" with the password "…"`, `I am not logged in`, `I should be logged in with the "editor" user`, `I sign out of the web analytics`, `I should be signed out of the web analytics`, `the web analytics should refuse "viewer" with a wrong password`, `the web analytics should make no outside requests` |
| Dashboard and reports | `I open the dashboard`, `the dashboard should show the widget "Visits Overview"`, `I open the "Visits Log" report under "Visitors"`, `the figure "Visits" should read "5"`, `the report should list "blog.example.org"` (`with 1 in "Visits"`) |
| Visits log | `the visits log should list 5 visits`, `the visits log should show a visit with "Campaign: webship-newsletter" and "Contact page"` |
| Dates and segments | `I choose the date range "Last 7 days"`, `I choose the segment "Visits from a campaign"` (`"All visits"`), `the reports should be for the segment "…"` |
| Goals and websites | `I add the goal "…" for visits to pages whose URL contains "…"`, `I delete the goal "…"`, `the goals should list "…"` (`should not list`), `I add the website "…" for the domain "…"`, `I delete the website "…"`, `the web analytics should list the website "…"` (`should not list`), `the tracking code of the website "…" should load the tracker` |
| Privacy | `visitors' IP addresses should be masked by 2 bytes`, `I mask 3 bytes of visitors' IP addresses`, `I opt out of being tracked on the test page "privacy.html"`, `the test page "privacy.html" should say I am opted out` (`I am not opted out`) |
| Tracking | `I visit the test page "index.html"`, `the visit should be recorded` (`should not be recorded`) |
| What an account may do | `the web analytics should offer "Manage Goals"` (`should not offer "Add a new goal"`) |

## The sample data

`--sample-data` adds the test pages at `/webship-test/` (`index.html`, `products.html`, `contact.html`, `search.html`,
`privacy.html` with the opt-out), the goal "Contact page" (a visit to `contact.html`), the segment "Visits from a
campaign" (shared with every user) and the same five visits on each of the seven days before today: two direct, one from
`blog.example.org`, one from `search.example.com` (not a known search engine: a website), one from the campaign
`webship-newsletter`; two reach the contact page, one searches for "analytics". Yesterday reads 5 visits, 8 page views,
1 search, a bounce rate of 40%; "Last 7 days" (today and the six days before) reads 30 visits. A suite reads them and
never changes them.

## Traps found on real sites

- The reports open on yesterday: read yesterday's figures; today's grow with every visit a run makes to a test page.
- A popup ("Here's what's new in Matomo") opens after a sign-in; the pack closes it.
- The pages keep hidden templates of a loading sign and an error: only what a person sees counts.
- The menu's categories open to show their reports; use the names as the menu shows them.
- A form reads a field 50 ms after its last key; deleting a website asks for the password again.
- The Campaigns report counts "Unique visitors", not "Visits".
- The analytics blocks an address after many refused sign-ins: refuse sparingly.
- An opt-out keeps a cookie in the browser of the scenario; a new scenario starts without it.

## Whole features

`examples/` holds three features that pass on a site built with `--install --add-users --sample-data`: the session
(`session.feature`), the reports (`reports.feature`) and goals and privacy (`goals-and-privacy.feature`).

## The book

For any automated functional testing in this work (a Gherkin feature, a step definition, choosing a
step, a test run and its failures), read the book *Automated Functional Testing Recipes* first.

- **Where.** Use the first that exists: `.claude/automated-functional-testing-recipes/` in the project,
  `~/.claude/automated-functional-testing-recipes/` (installed by webship/webship-js-ai-agent,
  webship/webship-js-skills or webship/ai-agents), or
  https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes
- **How.** Its `README.md` first, then the chapter that matches the task (one file per chapter,
  named by its subject), not the single complete file.
- **Which wins.** The installed webship-js package and the step pack are the source of truth for
  step phrasing. When they differ from the book, follow them and say so.
- **For a site.** Start with `ch10-authentication-authorization.md` (logins, refusals and what each role may do),
  `ch07-waiting-dynamic-content.md` (waiting on the app's own signals) and `ch26-testing-cms-applications.md`
  (content made and removed, roles, a workflow across roles).
