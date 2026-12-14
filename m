From: Xiubo Li <xiubo.li@clyso.com>
Date: Mon, 14 Dec 2026 01:54:06 +0100
Subject: [PATCH 2/2] ceph/006: update the kernel fix commit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-ceph-snapshot-cleanup-v1-2-1fff327629b2@clyso.com>
References: <20261214-ceph-snapshot-cleanup-v1-0-1fff327629b2@clyso.com>
In-Reply-To: <20261214-ceph-snapshot-cleanup-v1-0-1fff327629b2@clyso.com>
To: fstests@vger.kernel.org
Cc: Zorro Lang <zlang@kernel.org>, ceph-devel@vger.kernel.org, 
 ethanwu <ethanwu@synology.com>, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797209644; l=891;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=f+ndFa+LOjA9xSDpbHERKYceoozxmec3Maciv6CfVqE=;
 b=Rckwbw6+QG/s95gRNJl6wNw+eFp4EJWSjGdSKRVHlBZM+rLEPkh3v11HZ3cmcmhJD5uElTjnI
 N90/xPe/RAsCj4xg5EZSM/30YBj0rkC2Q3SG9tLuBEY9vkJZI1gcrrY
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The kernel fix was merged in v7.0-rc1 as commit f16bd3fa74a2 with a
different subject.  Replace the placeholder with it.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 tests/ceph/006 | 5 ++---
 1 file changed, 2 insertions(+), 3 deletions(-)

diff --git a/tests/ceph/006 b/tests/ceph/006
index 35e9123b..982f7e16 100755
--- a/tests/ceph/006
+++ b/tests/ceph/006
@@ -25,9 +25,8 @@ _require_xfs_io_command "fpunch"
 _require_ceph_snapshot
 _exclude_test_mount_option "test_dummy_encryption"
 
-# TODO: commit is not merged yet. Update with final commit SHA once merged.
-_fixed_by_kernel_commit xxxxxxxxxxxx \
-	"ceph: fix snapshot context missing in ceph_zero_partial_object"
+_fixed_by_kernel_commit f16bd3fa74a2 \
+	"ceph: supply snapshot context in ceph_zero_partial_object()"
 
 workdir=$TEST_DIR/test-$seq
 _ceph_remove_snapshot $workdir snap1

-- 
2.53.0

