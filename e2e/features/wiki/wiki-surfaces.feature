# USER-SITUATIONAL coverage — each wiki view, ALLOW + DENY, plus the
# hidden-affordance + helptext surface.
#
# The wiki-ui mounts every view behind a child guard (wiki.routes.ts); the host
# already authgated the user into the whole /wiki mount (route-access ROLE_WIKI),
# so a child-guard DENY is a WITHIN-WIKI privilege boundary — it routes to the
# in-remote /wiki/forbidden screen (NOT /login). The role model
# (session.service.ts, mirroring hugmesh-wiki-bff-api WikiController):
#   wikiReadGuard   WIKI_READ   = ADMIN | SUPERADMIN | (MOD AND WIKI) → content
#   wikiWriteGuard  WIKI_WRITE   = ADMIN | SUPERADMIN                  → new/edit/access
#   wikiManageGuard WIKI_MANAGE  = SUPERADMIN                          → manage
# The role-aware menubar (wiki-console) HIDES nav items + the content list HIDES
# the "New page"/"Edit" affordances a role can't use, so nothing leaks.
#
# @cluster — wave 2b ships DARK. These need the host shell serving the federated
# remote + a live session, so they're tagged @cluster and the config filters them
# out (`tags: 'not @cluster'`) so the default run requires no live stack. They still
# COMPILE + DISCOVER (a no-filter bddgen + `playwright test --list` proves it) — unlike
# playwright-bdd's reserved @skip, which drops a scenario from generation entirely.
@cluster @wiki-ui @user-situational
Feature: Wiki console surfaces — per-role ALLOW, DENY and hidden affordances
  As the wiki-ui remote
  I must render each wiki view only for a role its guard admits
  So content authoring, access control and management never leak to an under-privileged operator

  # ── Content read view (WIKI_READ) ──────────────────────────────────────────
  Scenario: a superadmin reaches the content list (ALLOW)
    Given "e2e-superadmin" has a seeded session
    When "e2e-superadmin" navigates to "/wiki/pages"
    Then "e2e-superadmin" sees the "wiki-pages-title" view

  Scenario: a domain admin reaches the content list (ALLOW)
    Given "e2e-admin" has a seeded session
    When "e2e-admin" navigates to "/wiki/pages"
    Then "e2e-admin" sees the "wiki-pages-title" view

  Scenario: a granted MOD (mod AND wiki) reaches the content list read-only (ALLOW)
    Given "e2e-wiki-mod" has a seeded session
    When "e2e-wiki-mod" navigates to "/wiki/pages"
    Then "e2e-wiki-mod" sees the "wiki-pages-title" view
    And "e2e-wiki-mod" does not see the "wiki-new-page" affordance

  Scenario: a bare MOD without the wiki role is bounced from content (DENY)
    Given "e2e-mod" has a seeded session
    When "e2e-mod" navigates to "/wiki/pages"
    Then "e2e-mod" is sent to the wiki forbidden screen
    And the forbidden screen explains the missing role

  Scenario: a plain user is bounced from content (DENY floor)
    Given "e2e-user" has a seeded session
    When "e2e-user" navigates to "/wiki/pages"
    Then "e2e-user" is sent to the wiki forbidden screen

  # ── Editor / create (WIKI_WRITE) ────────────────────────────────────────────
  Scenario: an admin reaches the new-page editor (ALLOW)
    Given "e2e-admin" has a seeded session
    When "e2e-admin" navigates to "/wiki/new"
    Then "e2e-admin" sees the "wiki-editor-title" view
    And every wiki editor field is labelled

  Scenario: a granted MOD reader is bounced from the editor (DENY — read-only)
    Given "e2e-wiki-mod" has a seeded session
    When "e2e-wiki-mod" navigates to "/wiki/new"
    Then "e2e-wiki-mod" is sent to the wiki forbidden screen

  # ── Access console (WIKI_WRITE) ─────────────────────────────────────────────
  Scenario: an admin reaches the access (grant/timeout/ban) console (ALLOW)
    Given "e2e-admin" has a seeded session
    When "e2e-admin" navigates to "/wiki/access"
    Then "e2e-admin" sees the "wiki-access-title" view

  Scenario: a granted MOD reader is bounced from the access console (DENY)
    Given "e2e-wiki-mod" has a seeded session
    When "e2e-wiki-mod" navigates to "/wiki/access"
    Then "e2e-wiki-mod" is sent to the wiki forbidden screen

  # ── Manage view (WIKI_MANAGE — superadmin only) ─────────────────────────────
  Scenario: a superadmin reaches the management view (ALLOW)
    Given "e2e-superadmin" has a seeded session
    When "e2e-superadmin" navigates to "/wiki/manage"
    Then "e2e-superadmin" sees the "wiki-manage-active-title" view

  Scenario: a domain admin is bounced from the management view (DENY — superadmin only)
    Given "e2e-admin" has a seeded session
    When "e2e-admin" navigates to "/wiki/manage"
    Then "e2e-admin" is sent to the wiki forbidden screen

  # ── Role-aware menubar — the nav itself never offers a denied destination ───
  Scenario: the menubar offers a superadmin every wiki destination
    Given "e2e-superadmin" has a seeded session
    When "e2e-superadmin" navigates to "/wiki/pages"
    Then "e2e-superadmin" sees the "pages" nav item
    And "e2e-superadmin" sees the "new" nav item
    And "e2e-superadmin" sees the "access" nav item
    And "e2e-superadmin" sees the "manage" nav item

  Scenario: the menubar offers an admin content + write but not manage
    Given "e2e-admin" has a seeded session
    When "e2e-admin" navigates to "/wiki/pages"
    Then "e2e-admin" sees the "pages" nav item
    And "e2e-admin" sees the "new" nav item
    And "e2e-admin" sees the "access" nav item
    And "e2e-admin" does not see the "manage" nav item

  Scenario: the menubar offers a granted MOD only content (read-only)
    Given "e2e-wiki-mod" has a seeded session
    When "e2e-wiki-mod" navigates to "/wiki/pages"
    Then "e2e-wiki-mod" sees the "pages" nav item
    And "e2e-wiki-mod" does not see the "new" nav item
    And "e2e-wiki-mod" does not see the "access" nav item
    And "e2e-wiki-mod" does not see the "manage" nav item
