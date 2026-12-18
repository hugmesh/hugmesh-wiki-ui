# MULTIUSER — the core content pipeline the suite never proved end to end:
# create → view → edit → publish, with an INDEPENDENT superadmin auditor
# confirming the writer's action landed in the audit trail. wiki-authoring.feature
# only checks affordance visibility ("despite the name, no page is ever
# authored"), and the manage scenario only checks the audit region renders — never
# that it CONTAINS the writer's slug. Here a real admin authors real content (the
# BFF renders the markdown, sanitizes it, bumps the version, writes the audit row)
# and a separate real superadmin verifies it — writer acts, auditor independently
# confirms.
#
# @cluster — ships dark; config filters `not @cluster` so no live stack is needed.
@cluster @wiki-ui @multiuser
Feature: Wiki authoring journey — create, edit, publish; a superadmin audits it
  As the wiki platform
  I must render, version and audit a writer's content end to end
  So an independent superadmin can confirm what was authored

  Scenario: an admin authors and publishes a page; a superadmin sees it audited
    Given "e2e-admin" is logged in in their own context
    And "e2e-superadmin" is logged in in their own context
    When "e2e-admin" starts a new wiki page
    And "e2e-admin" sets the editor slug to "authoring-journey"
    And "e2e-admin" sets the editor title to "Authoring journey"
    And "e2e-admin" writes the seed markdown in the editor body
    And "e2e-admin" saves the editor
    Then "e2e-admin" lands on the wiki page view for "authoring-journey"
    And "e2e-admin" sees the wiki page title "Authoring journey"
    And "e2e-admin" sees the rendered wiki body containing "reference link"
    And "e2e-admin" sees the rendered wiki body containing "inline code"
    When "e2e-admin" opens the editor for the wiki page "authoring-journey"
    And "e2e-admin" sets the editor title to "Authoring journey (revised)"
    And "e2e-admin" saves the editor
    Then "e2e-admin" lands on the wiki page view for "authoring-journey"
    And "e2e-admin" sees the wiki page title "Authoring journey (revised)"
    When "e2e-admin" publishes the wiki page
    Then "e2e-admin" sees the publish message containing "Published version"
    When "e2e-superadmin" navigates to "/wiki/manage"
    Then "e2e-superadmin" sees the audit trail containing "authoring-journey"
