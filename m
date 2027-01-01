From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Fri, 01 Jan 2027 18:08:17 +0000
Subject: [PATCH v3 2/2] libceph: don't send a paused request when a backoff
 is lifted
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-libceph-backoff-unblock-pause-v3-2-6e43c5bee322@uk.ibm.com>
References: <20270101-libceph-backoff-unblock-pause-v3-0-6e43c5bee322@uk.ibm.com>
In-Reply-To: <20270101-libceph-backoff-unblock-pause-v3-0-6e43c5bee322@uk.ibm.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798826909; l=2308;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=sypM+bZekPVBGDiEsQsfzi6vo/AxCNVshDgLMyNqQf8=;
 b=eenrMpmCg/yp2I6ICKYSBHcsNkEEGcYnDH+ZaEtURnXUCPZQ/kfoPZLFyc/9L+rs5+Et/0uX8
 rkO021i1Oa7DjubLl9jnHtLRPnnnITd5VkOlPO4hsrVI3TEsSyESOWy
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

handle_backoff_unblock() sends every request in the range of the
backoff that was lifted, including paused ones: requests held because
the osdmap has PAUSEWR or PAUSERD, because the cluster or their pool is
full, or because the client's osdmap is older than the epoch barrier.
send_request() then clears the pause and the request goes out.  OSDs
don't check the pause flags, so a write held by "ceph osd set pause" is
applied while the pause is still on, as soon as an OSD lifts a backoff
on its PG (for example when an OSD comes back to a PG that was below
min_size).

Skip paused requests there, as kick_requests() and kick_osd_requests()
already do: they are sent when the osdmap that unpauses them arrives.

A paused RECONNECT of a watch is skipped as well.  On a full pool this
would lose the watch, because the pings still go out, but since the
previous patch a full pool no longer pauses a RECONNECT.  "ceph osd set
pause" does pause it, but also stops the pings.  The epoch barrier only
holds requests of CephFS, which has no watches.

Written with the help of Claude Code, an AI coding assistant.

Reported-by: Alex Markuze <amarkuze@redhat.com>
Link: https://lore.kernel.org/r/20261218161255.4032691-1-amarkuze@redhat.com
Fixes: a02a946dfe96 ("libceph: respect RADOS_BACKOFF backoffs")
Cc: stable@vger.kernel.org # c0fe2994f9a9: libceph: make calc_target() set t->paused, not just clear it
Cc: stable@vger.kernel.org
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 net/ceph/osd_client.c | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index 8712b85d94c4..0170e5a08df3 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -4717,10 +4717,12 @@ static void handle_backoff_unblock(struct ceph_osd *osd,
 			 * Match against @m, not @backoff -- the PG may
 			 * have split on the OSD.
 			 */
-			if (target_contained_by(&req->r_t, m->begin, m->end)) {
+			if (target_contained_by(&req->r_t, m->begin, m->end) &&
+			    !req->r_t.paused) {
 				/*
 				 * If no other installed backoff applies,
-				 * resend.
+				 * resend.  A paused request is sent when the
+				 * osdmap that unpauses it arrives.
 				 */
 				send_request(req);
 			}

-- 
Git-155)

