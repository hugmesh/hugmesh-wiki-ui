# CROSS-USER ISOLATION — the multi-tenant keystone for the wiki. The wiki access
# console is domain-scoped ("Changes are domain-scoped to your brand"), and the
# superadmin management surface is above every domain admin. The CLIENT guards are
# role-only (they cannot see another brand's data regardless), so the cross-brand
# and cross-tier boundary is enforced at the BFF: a cross-tier read or a
# cross-domain write returns 403/404 (fail-closed) even if the UI were bypassed.
#
# HONESTY: the API-probe scenarios use REAL Casdoor logins (bff_ cookie) and REAL
# routes/verbs — an earlier revision GET-probed `/bff/wiki/admin/access?domain=…`
# and `…/access/grant?domain=…`, neither of which exists in openapi.json (admin
# access is POST grant/timeout/ban + DELETE revoke), with seeded localStorage
# sessions that never obtain the cookie (so a live call would be 401, not the
# asserted 403/404). Those are replaced below. The two parallel client-nav
# scenarios keep seedSession deliberately — they assert pure client-side guard
# behaviour (no BFF call), the only honest use of a cookieless seeded session.
#
# @cluster — ships dark; config filters `not @cluster` so no live stack is needed.
@cluster @wiki-ui @cross-user
Feature: Cross-domain wiki isolation — a domain admin cannot reach another brand's wiki
  As the multi-tenant wiki platform
  I must isolate each brand's wiki content + access state from every other brand
  So a compromised domain-A admin token cannot read or mutate domain-B's wiki

  Scenario: a domain-B admin is denied the superadmin access list at the BFF (403)
    Given "e2e-admin" is logged in in their own context
    And "e2e-tenant2-admin" is logged in in their own context
    When "e2e-tenant2-admin" GETs "/bff/wiki/superadmin/access"
    Then the response status is 403

  Scenario: a domain-B admin cannot publish a domain-A page (cross-domain write DENY)
    Given "e2e-admin" is logged in in their own context
    And "e2e-tenant2-admin" is logged in in their own context
    When "e2e-admin" authors the wiki page "iso-a-page" via the API
    And "e2e-tenant2-admin" attempts to publish the wiki page "iso-a-page" via the API
    Then the response status is one of 403 or 404

  Scenario: a domain admin cannot reach the superadmin audit surface via the BFF (403)
    Given "e2e-admin" is logged in in their own context
    When "e2e-admin" GETs "/bff/wiki/superadmin/audit"
    Then the response status is 403

  Scenario: each domain admin reaches only their own wiki content shell (parallel ALLOW)
    Given "e2e-admin" has a seeded session in their own context
    And "e2e-tenant2-admin" has a seeded session in their own context
    When "e2e-admin" navigates to "/wiki/pages"
    And "e2e-tenant2-admin" navigates to "/wiki/pages"
    Then "e2e-admin" sees the "wiki-pages-title" view
    And "e2e-tenant2-admin" sees the "wiki-pages-title" view

  Scenario: a domain admin is denied the manage view while the superadmin is allowed (parallel DENY+ALLOW)
    Given "e2e-admin" has a seeded session in their own context
    And "e2e-superadmin" has a seeded session in their own context
    When "e2e-admin" navigates to "/wiki/manage"
    And "e2e-superadmin" navigates to "/wiki/manage"
    Then "e2e-admin" is sent to the wiki forbidden screen
    And "e2e-superadmin" sees the "wiki-manage-active-title" view
