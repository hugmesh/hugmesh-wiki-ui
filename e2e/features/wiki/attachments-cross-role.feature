# MULTIUSER — the per-page attachments panel (upload/list/download/delete, PR #20)
# has zero e2e; no feature references any wiki-att-* testid. The read-tier download
# by a MOD reader of a writer's upload is a genuine two-user data handoff, and the
# disabled+helptext contract for a non-writer is a platform rule worth pinning in
# the DOM. Here an admin really uploads (multipart), a same-domain granted MOD
# reader lists + downloads it (a real browser download event with the right
# filename) while their upload/delete controls are disabled with the role help, and
# the admin's delete empties the panel on the reader's reload.
#
# @cluster — ships dark; config filters `not @cluster` so no live stack is needed.
@cluster @wiki-ui @multiuser @cross-user
Feature: Wiki attachments cross-role — a writer uploads, a reader downloads, a non-writer is blocked
  As the wiki platform
  I must let any reader download a page's attachments
  While only a writer may upload or delete them

  Scenario: an admin uploads; a MOD reader downloads; the non-writer controls are disabled
    Given "e2e-admin" is logged in in their own context
    And "e2e-wiki-mod" is logged in in their own context
    And "e2e-admin" authors the wiki page "attach-demo" via the API
    When "e2e-admin" opens the wiki page "attach-demo"
    And "e2e-admin" uploads an attachment "diagram.png" to the current page
    And "e2e-wiki-mod" opens the wiki page "attach-demo"
    Then "e2e-wiki-mod" sees the attachment "diagram.png" in the list
    And "e2e-wiki-mod" downloads the attachment "diagram.png"
    And "e2e-wiki-mod"'s attachment write controls are disabled with role help
    When "e2e-admin" deletes the attachment "diagram.png" from the current page
    Then "e2e-wiki-mod" sees no attachments after reloading the wiki page "attach-demo"
