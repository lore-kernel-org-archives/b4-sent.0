From: Xiubo Li <xiubo.li@clyso.com>
Date: Thu, 10 Dec 2026 04:03:28 +0100
Subject: [PATCH v3 2/5] libceph: don't leave the OSD arrays half resized on
 -ENOMEM
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-libceph-upmap-primary-v3-2-8d0bedf164bf@clyso.com>
References: <20261210-b4-libceph-upmap-primary-v3-0-8d0bedf164bf@clyso.com>
In-Reply-To: <20261210-b4-libceph-upmap-primary-v3-0-8d0bedf164bf@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796872009; l=2797;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=WRmaEyjivb47KTO+LCaNLDUMoial2MhUdTFYQ+JGY1M=;
 b=547Nk2UwWvUNfInhHkzZd7D6QlsJk1iyeBcg1oVPCFIsUqsqeWpfhq8FXhSgfCba9C54ZrP7C
 PMqcZuLQUJxDBaO4WOBdMb/jKmkn9qYhnkWxyCQl1zs/uvhhlta5MDi
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

osdmap_set_max_osd() replaces osd_state, osd_weight and osd_addr with
arrays of the new size before it allocates the new
osd_primary_affinity.  If that allocation fails, it returns -ENOMEM
with max_osd unchanged, so after a decrease of max_osd the three
arrays are smaller than max_osd says, while the affinity array keeps
the old size.  Everything that checks an OSD id against max_osd then
reads and writes past the end of them, starting with
ceph_pg_to_up_acting_osds() for every request, and the map is left
like that until it is replaced.

Allocate all four arrays before changing the map, so that a failure
leaves it as it was.

Tested by failing the affinity allocation in a "ceph osd setmaxosd 5"
incremental on a map with max_osd 10 and a primary affinity set:
before, osd_state was left with 5 entries while max_osd stayed 10;
after, all arrays keep their 10 entries until the full map replaces
the map.

Fixes: 2cfa34f2d67a ("libceph: primary_affinity infrastructure")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 net/ceph/osdmap.c | 21 ++++++++++++---------
 1 file changed, 12 insertions(+), 9 deletions(-)

diff --git a/net/ceph/osdmap.c b/net/ceph/osdmap.c
index 0d418af9c5f6..32826282d87f 100644
--- a/net/ceph/osdmap.c
+++ b/net/ceph/osdmap.c
@@ -1217,6 +1217,7 @@ static int osdmap_set_max_osd(struct ceph_osdmap *map, u32 max)
 	u32 *state;
 	u32 *weight;
 	struct ceph_entity_addr *addr;
+	u32 *affinity = NULL;
 	u32 to_copy;
 	int i;
 
@@ -1224,13 +1225,22 @@ static int osdmap_set_max_osd(struct ceph_osdmap *map, u32 max)
 	if (max == map->max_osd)
 		return 0;
 
+	/*
+	 * Allocate everything first: the arrays must not be left with
+	 * different sizes, nor smaller than max_osd.
+	 */
 	state = kvmalloc(array_size(max, sizeof(*state)), GFP_NOFS);
 	weight = kvmalloc(array_size(max, sizeof(*weight)), GFP_NOFS);
 	addr = kvmalloc(array_size(max, sizeof(*addr)), GFP_NOFS);
-	if (!state || !weight || !addr) {
+	if (map->osd_primary_affinity)
+		affinity = kvmalloc(array_size(max, sizeof(*affinity)),
+				    GFP_NOFS);
+	if (!state || !weight || !addr ||
+	    (map->osd_primary_affinity && !affinity)) {
 		kvfree(state);
 		kvfree(weight);
 		kvfree(addr);
+		kvfree(affinity);
 		return -ENOMEM;
 	}
 
@@ -1253,14 +1263,7 @@ static int osdmap_set_max_osd(struct ceph_osdmap *map, u32 max)
 		memset(map->osd_addr + i, 0, sizeof(*map->osd_addr));
 	}
 
-	if (map->osd_primary_affinity) {
-		u32 *affinity;
-
-		affinity = kvmalloc(array_size(max, sizeof(*affinity)),
-					 GFP_NOFS);
-		if (!affinity)
-			return -ENOMEM;
-
+	if (affinity) {
 		memcpy(affinity, map->osd_primary_affinity,
 		       to_copy * sizeof(*affinity));
 		kvfree(map->osd_primary_affinity);

-- 
2.53.0

