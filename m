From: Xiubo Li <xiubo.li@clyso.com>
Date: Mon, 14 Dec 2026 01:54:05 +0100
Subject: [PATCH 1/2] common/ceph: don't fail _ceph_remove_snapshot on a
 missing directory
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-ceph-snapshot-cleanup-v1-1-1fff327629b2@clyso.com>
References: <20261214-ceph-snapshot-cleanup-v1-0-1fff327629b2@clyso.com>
In-Reply-To: <20261214-ceph-snapshot-cleanup-v1-0-1fff327629b2@clyso.com>
To: fstests@vger.kernel.org
Cc: Zorro Lang <zlang@kernel.org>, ceph-devel@vger.kernel.org, 
 ethanwu <ethanwu@synology.com>, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797209644; l=1011;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=Udy8t2SGSxrZC+zp18CZO2rHTf4Li3ppM824uurFCHE=;
 b=xYGYFG/9IhQwTGd/5e+etZwgmIfBuvcERZN2Isc6H65OOJnFImd1xb0x4MyCkByoggspnquwk
 35zYXDbK/WSDiyn+UyxzMwbEyxWWt92L0xJu1W27tfVm2yFvxcBvViR
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph/006 removes a leftover snapshot from a previous run before it
creates its work directory.  On the first run that directory does not
exist yet, so the df call in _ceph_remove_snapshot prints

  df: /mnt/xfs-test/test-006: No such file or directory

to stderr, and the test fails with an output mismatch although the
snapshot data is fine.

There can be no snapshot under a directory that does not exist, so
return early in that case.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 common/ceph | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/common/ceph b/common/ceph
index ff707bb0..79bcde73 100644
--- a/common/ceph
+++ b/common/ceph
@@ -98,6 +98,9 @@ _ceph_remove_snapshot()
 		return 1
 	fi
 
+	# Nothing to remove if the directory does not exist (yet)
+	[ -d "$dir_path" ] || return 0
+
 	# Find the mount point for this directory
 	mnt_point=$(df -P "$dir_path" | tail -1 | awk '{print $NF}')
 	snapdirname=$(_ceph_get_snapdirname "$mnt_point")

-- 
2.53.0

