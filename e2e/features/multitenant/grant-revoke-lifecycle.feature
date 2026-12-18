# MULTIUSER — the grant/revoke round trip and the two result-row buttons the
# suite references nowhere: wiki-access-remove (DELETE …/access/read/{user}) and
# wiki-access-restore (DELETE …/access/banned/{user}). A CAS-revoke regression
# (active→revoked) or a grant that never takes effect would pass the whole current
# suite. Here a real victim is DENIED first (victim-creates-first), an admin's
# grant flips their read to ALLOW, Remove-grant flips it back to DENY; and on the
# ban half, a ban (which takes precedence over the grant) is lifted by Restore and
# the surviving grant lets the victim read again — every transition observed at
# the BFF with the victim's own live session.
#
# @cluster — ships dark; config filters `not @cluster` so no live stack is needed.
@cluster @wiki-ui @multiuser @cross-user
Feature: Grant/revoke lifecycle — grant enables read, Remove/Restore reverse it
  As the wiki platform
  I must make a grant enable a denied reader and a revoke/ban take it away
  And let Restore lift a ban so the surviving grant reads again

  Scenario: grant enables a denied reader; Remove grant denies them again
    Given "e2e-user" is logged in in their own context
    And "e2e-admin" is logged in in their own context
    Then "e2e-user"'s wiki read is denied at the BFF
    When "e2e-admin" navigates to "/wiki/access"
    And "e2e-admin" grants read access to "e2e-user"
    Then "e2e-admin" sees the access result type "read" and state "active"
    And "e2e-admin" sees the "wiki-access-remove" affordance
    And "e2e-user"'s wiki read succeeds at the BFF
    When "e2e-admin" clicks remove grant on the result
    Then "e2e-admin" sees the access notice containing "Read grant removed"
    And "e2e-user"'s wiki read is denied at the BFF

  Scenario: a ban takes precedence over the grant; Restore lifts it and read returns
    Given "e2e-user" is logged in in their own context
    And "e2e-admin" is logged in in their own context
    When "e2e-admin" navigates to "/wiki/access"
    And "e2e-admin" grants read access to "e2e-user"
    Then "e2e-user"'s wiki read succeeds at the BFF
    When "e2e-admin" bans "e2e-user"
    Then "e2e-admin" sees the access result type "banned" and state "active"
    And "e2e-admin" sees the "wiki-access-restore" affordance
    And "e2e-user"'s wiki read is denied at the BFF
    When "e2e-admin" clicks restore on the result
    Then "e2e-admin" sees the access notice containing "Ban lifted"
    And "e2e-user"'s wiki read succeeds at the BFF
