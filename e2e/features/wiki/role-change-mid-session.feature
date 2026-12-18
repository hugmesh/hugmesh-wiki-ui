# USER-SITUATIONAL / SESSION SYNC — SessionService's whole broadcast/storage-sync
# design (the hug-session-change same-document event + cross-tab storage events)
# exists so a role change reaches ALREADY-OPEN guards and menubars without a
# reload. It is only unit-tested today. Here an admin on /wiki/pages has their
# session downgraded to a granted-MOD reader (the host's role re-sync); the open
# tab's menubar must drop the write destinations, the New-page affordance must
# vanish, and the next guarded navigation must bounce — all without a reload.
#
# This is a PURE client-side behaviour (no BFF call), so a seeded localStorage
# session is the honest tool: the scenario asserts the guard/menubar reaction to a
# session mutation, not a server decision.
#
# @cluster — needs the host shell serving the federated remote; ships dark.
@cluster @wiki-ui @user-situational
Feature: Role change mid-session — a revoked capability propagates to an open tab
  As the wiki console
  I must react to a live session role change without a reload
  So a downgraded operator immediately loses the write surface

  Scenario: an admin downgraded to a granted MOD loses write nav + affordance live
    Given "e2e-admin" has a seeded session
    When "e2e-admin" navigates to "/wiki/pages"
    Then "e2e-admin" sees the "pages" nav item
    And "e2e-admin" sees the "new" nav item
    And "e2e-admin" sees the "access" nav item
    And "e2e-admin" sees the "wiki-new-page" affordance
    When the session roles for "e2e-admin" are re-synced to "mod,wiki"
    Then "e2e-admin" does not see the "new" nav item
    And "e2e-admin" does not see the "access" nav item
    And "e2e-admin" does not see the "wiki-new-page" affordance
    And "e2e-admin" sees the "pages" nav item
    When "e2e-admin" navigates to "/wiki/new"
    Then "e2e-admin" is sent to the wiki forbidden screen
