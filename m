From: Daniel Turull <daniel.turull@ericsson.com>
Subject: [PATCH 0/2] spdx30: record the upstream URLs of backported patches
Date: Fri, 11 Dec 2026 13:46:41 +0000
Message-Id: <20261211-spdx-upstream-v1-0-73b9255b3213@ericsson.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAML+G2sC/yXMQQ7CIBBA0auQWUvSmUWxXsW4wDLqNBEJA6YJ6
 d1LdfkW/zdQzsIKF9Mg81dUPrEDTwbml49PthK6gQYakRCtprDamrRk9m+L7Eea3NkNjqA3KfN
 D1t/vevtb633huRwT2LYd1SHNyHEAAAA=
X-Change-ID: 20261211-spdx-upstream-1ea629787072
To: JPEWhacker@gmail.com, openembedded-core@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796996817; l=3024;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=m0N4uJ4W9tP4AyHGEI6j4yM4a+r8VzDWVFNZTbaHlA8=;
 b=BHS9vbXKLIN1gyv63oSq46JpWLDIhFxX4kivJLQLQaLB7utDMRyoQVPM8vJtmP+NIfih3gjCR
 omE769kTxyOBdE9EOE70SU6ARx1STpGTBeyPL0DOXiDLQ1f7pt+BqsY
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SPDX 3 output marks patches as software_File with the patch purpose,
but drops where a backport comes from. Add it to the patch file.

For each URL in "Upstream-Status: Backport [...]", the software_File gets
a vcs ExternalRef. The locator is only the URL, like the vcs reference of
git downloads. A commit that follows a URL is added to the comment of the
reference, as the URL alone may name only the repository. Only full
40 character commits are taken, to not mistake dates or words for one.
The same URL is not added twice.

The refs are added to the patch files of the build document and of the
static document, where the VEX patchedBy relationship links the CVEs to the
patch files. 

It is always on, and reads the start of each patch once more. Headers that
spread the URLs over several lines (only ruby has one in oe-core), remote
patches and other schemes than http(s) and git are not handled. The
Upstream-Status regex of patchtest could use the new helper in a
follow-up.

Example of output, the externalRef is the new part.

    {
      "type": "software_File",
      "spdxId": "http://spdx.org/spdxdocs/util-linux-native-311487df-a828-5ece-9030-a69e2f32a233/70f7878fd1ad265b3a81627e8332eb41eb256c61c3102cd384eaab3b4e57e393/source/10",
      "software_primaryPurpose": "patch",
      "creationInfo": "_:CreationInfo20",
      "externalRef": [
        {
          "type": "ExternalRef",
          "comment": "Upstream-Status: Backport",
          "externalRefType": "vcs",
          "locator": [
            "https://github.com/util-linux/util-linux/commit/ab519f323c620a32b21a0861285f1a4a5591d3dc"
          ]
        }
      ],
      "name": "0001-tests-flock-increase-wait-for-flock-child-timeout.patch",
      "verifiedUsing": [
    [...]

Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
Daniel Turull (2):
      lib/oe/patch: add get_upstream_status()
      spdx30: add upstream backport refs to patch files

 .../spdx/files/0001-backport-cve.patch             |  9 +++++
 .../spdx/files/0002-backport-two-urls.patch        |  8 ++++
 .../spdx/files/0003-backport-bare.patch            |  8 ++++
 .../spdx/files/0004-backport-git.patch             |  8 ++++
 .../spdx/files/0005-backport-punctuation.patch     |  8 ++++
 .../spdx/files/0006-backport-gitweb.patch          |  8 ++++
 .../recipes-test/spdx/spdx-backport-test_1.0.bb    | 19 +++++++++
 meta/lib/oe/patch.py                               | 12 ++++++
 meta/lib/oe/qa.py                                  |  3 +-
 meta/lib/oe/spdx30_tasks.py                        | 45 +++++++++++++++++-----
 meta/lib/oeqa/selftest/cases/oelib/patch.py        | 23 +++++++++++
 meta/lib/oeqa/selftest/cases/spdx.py               | 39 +++++++++++++++++++
 12 files changed, 179 insertions(+), 11 deletions(-)
---
base-commit: 1e67321f4f1cffca310e4dbddaaa2674f4acc62e
change-id: 20261211-spdx-upstream-1ea629787072

Best regards,
--  
Daniel Turull <daniel.turull@ericsson.com>

