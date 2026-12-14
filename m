From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH 0/2] ceph: fix a spurious ceph/006 failure
Date: Mon, 14 Dec 2026 01:54:04 +0100
Message-Id: <20261214-ceph-snapshot-cleanup-v1-0-1fff327629b2@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBBA0auQWTsJLYroVQiLMg50jClNBwgJ4
 e5WWb7F/zsoJ2GFZ7FD4lVUppBhLgWQd2FklFc22NLWxporEkePGlxUP81IH3ZhiXh72OruGqK
 mGiC3MfEg2//bdqd16d9M828Gx/EFS5jonXkAAAA=
X-Change-ID: 20261214-ceph-snapshot-cleanup-59237a8cc83f
To: fstests@vger.kernel.org
Cc: Zorro Lang <zlang@kernel.org>, ceph-devel@vger.kernel.org, 
 ethanwu <ethanwu@synology.com>, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797209644; l=1272;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=y5d9kheG/SRG52Q3he6Aj93i+U9VWyCUQT7ueUPZT34=;
 b=E13XiOC4QH6GQglUj+EfjJflO9EbPOlxBzUWorHot+M6xjOtKS2fGJ3A8vp3g+IIWOM6yvLc4
 1X+MC8OW0PaCL1y2uWwaMyxZXeAvltbAUw2MX9aBQ9Da2Tzx6Woszqy
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph/006 fails on the first run against a fresh TEST_DIR:

  -Silence is golden
  +df: /mnt/xfs-test/test-006: No such file or directory
  +Silence is golden

The test removes a leftover snapshot from a previous run before it
creates its work directory, and _ceph_remove_snapshot calls df on that
directory even when it does not exist.  The snapshot data itself is
fine; a second run passes because the directory is then left behind.

Patch 1 makes _ceph_remove_snapshot return early when the directory is
missing.  Patch 2 replaces the placeholder kernel commit in ceph/006
with the merged fix.

Tested with a v7.4-rc2 kernel client against a vstart cluster: before,
ceph/006 fails on the first run and passes on the second; after, both
runs pass, and so does the rest of the ceph group.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
Xiubo Li (2):
      common/ceph: don't fail _ceph_remove_snapshot on a missing directory
      ceph/006: update the kernel fix commit

 common/ceph    | 3 +++
 tests/ceph/006 | 5 ++---
 2 files changed, 5 insertions(+), 3 deletions(-)
---
base-commit: 51346b3cce8c5a8b60b1ad890fa8773b558d0369
change-id: 20261214-ceph-snapshot-cleanup-59237a8cc83f

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

