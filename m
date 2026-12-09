From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Wed, 09 Dec 2026 13:40:44 +0000
Subject: [PATCH 01/25] libceph: check for a new interval for a read sent to
 a replica
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-libceph-ec-direct-reads-pool-migration-v1-1-855629aab191@uk.ibm.com>
References: <20261209-libceph-ec-direct-reads-pool-migration-v1-0-855629aab191@uk.ibm.com>
In-Reply-To: <20261209-libceph-ec-direct-reads-pool-migration-v1-0-855629aab191@uk.ibm.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Jeff Layton <jlayton@kernel.org>, Kees Cook <kees@kernel.org>, 
 "Gustavo A. R. Silva" <gustavoars@kernel.org>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-hardening@vger.kernel.org, 
 Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796823655; l=1388;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=sh0PxET6fep9gzTZohSe1YgRfP8FZ9UZcqj302R59os=;
 b=Cxnk1qZIuy+eLRkxnjvgOI+M6K0YURU6hgN1ETZbpKmNoj7dP+LUpq5reY6EjNaA7As6/qzFI
 9gloqwG1dOiByym9W9kpZYV9tQCPmJwac/6CcOL/J4MzzxR6jJkMib6
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An OSD drops a read that it got as a replica in an earlier interval, and
the client has to send it again.  calc_target() looked for a new
interval only for linger requests; any other request was resent when its
acting set changed.  A read in flight to a replica when, say, the pool's
min_size changed under the same acting set was never resent, and waited
for a reply that would not come.

Check for a new interval for every request that was sent to a replica.

Found and fixed with the help of Claude Code, an AI coding assistant.

Fixes: 117d96a04f00 ("libceph: support for balanced and localized reads")
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 net/ceph/osd_client.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index e86e9cbfdf25..0fe2f298d949 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -1648,7 +1648,8 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 	last_pgid.seed = ceph_stable_mod(pgid.seed, t->pg_num, t->pg_num_mask);
 
 	ceph_pg_to_up_acting_osds(osdc->osdmap, pi, &pgid, &up, &acting);
-	if (any_change &&
+	/* an OSD drops a read that it got as a replica in an earlier interval */
+	if ((any_change || t->used_replica) &&
 	    ceph_is_new_interval(&t->acting,
 				 &acting,
 				 &t->up,

-- 
Git-155)

