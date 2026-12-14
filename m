From: Xiubo Li <xiubo.li@clyso.com>
Date: Mon, 14 Dec 2026 13:18:10 +0100
Subject: [PATCH v4 2/5] libceph: don't leave the OSD arrays half resized on
 -ENOMEM
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-libceph-upmap-primary-v4-2-a8a00522c8cd@clyso.com>
References: <20261214-b4-libceph-upmap-primary-v4-0-a8a00522c8cd@clyso.com>
In-Reply-To: <20261214-b4-libceph-upmap-primary-v4-0-a8a00522c8cd@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797250693; l=2797;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=1OT0KdudLvmH2TUwUUz+ck8GyDeLHLtFRMiHDsyIrbo=;
 b=TVk25BmQ3LcULKeLgB9HNui/yhMpOcwXkXzJRDRGc4d+H+/us+xKbt8Svi7aBvT1sQ8+7pAIS
 dA+uH/TMu3WCq62Vd4UcX30NRVXdUJO0WkZc+jUoQgyyTWxvE58j1Mq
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
index 9d742d3c77f6..46a674532dc4 100644
--- a/net/ceph/osdmap.c
+++ b/net/ceph/osdmap.c
@@ -1260,6 +1260,7 @@ static int osdmap_set_max_osd(struct ceph_osdmap *map, u32 max)
 	u32 *state;
 	u32 *weight;
 	struct ceph_entity_addr *addr;
+	u32 *affinity = NULL;
 	u32 to_copy;
 	int i;
 
@@ -1267,13 +1268,22 @@ static int osdmap_set_max_osd(struct ceph_osdmap *map, u32 max)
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
 
@@ -1296,14 +1306,7 @@ static int osdmap_set_max_osd(struct ceph_osdmap *map, u32 max)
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

