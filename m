From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Mon, 21 Dec 2026 15:58:54 +0000
Subject: [PATCH] libceph: don't send a paused request when a backoff is
 lifted
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-libceph-backoff-unblock-pause-v1-1-60f6ea7ca0c7@uk.ibm.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMQQ7CIBAAwK80e3YTgdoEv2I8AC52bQOEFWPS9
 O+iHucyGwhVJoHzsEGlFwvn1KEOA4TZpTsh37pBH/WktLK4sg9UZvQuLDlGbMmvOSxYXBPCONq
 TMZMfyVjoR6kU+f37L9e/pfkHhec3hX3/AIZ3dsOBAAAA
X-Change-ID: 20261219-libceph-backoff-unblock-pause-f495336b4e39
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797868962; l=2813;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=9G+iE0kZRBinyADI4Qwodxt+xWoYWMS84nHrCq05swo=;
 b=xf4P/w3nLu1X4H3kEOMbhlY/isUMsijYx6drmN+cip2SvjAkQ4Dtx0tpnsGWD9X981tXmBSST
 AE44igyrrwFD3T5u2QkKRf+n3AJrIUscheRqdXM8c442vNxgB3y0v1n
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
on its PG (for example once the PG is active again after falling below
min_size).

Skip paused requests there, as kick_requests() and kick_osd_requests()
already do: they are sent when the osdmap that unpauses them arrives.

Written with the help of Claude Code, an AI coding assistant.

Reported-by: Alex Markuze <amarkuze@redhat.com>
Link: https://lore.kernel.org/r/20261218161255.4032691-1-amarkuze@redhat.com
Fixes: a02a946dfe96 ("libceph: respect RADOS_BACKOFF backoffs")
Cc: stable@vger.kernel.org
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
Alex Markuze found this in review of the EC direct reads and pool
migration series: handle_backoff_unblock() sends the requests in the
lifted backoff's range even when they are paused.

Tested on the ceph-client testing branch (52117d176e39) in a QEMU guest
against a Ceph main cluster: an RBD image whose data pool has one PG,
two of the PG's three OSDs stopped so that the PG is peered but not
active and a read of it is backed off, then "ceph osd set pause" and a
write to the PG, held by the pause, then the OSDs started again.
Without the patch the write completes while the client's osdmap still
has the pause flags, as soon as the OSD lifts the backoff, and the
object holds the new data.  With it the write completes only after
"ceph osd unset pause".
---
 net/ceph/osd_client.c | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index 683695e38ffb..3de4da9f2aef 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -4672,10 +4672,12 @@ static void handle_backoff_unblock(struct ceph_osd *osd,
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

---
base-commit: 52117d176e394dade7c2ef9d39db3d623f0d92cc
change-id: 20261219-libceph-backoff-unblock-pause-f495336b4e39

Best regards,
--  
Alex Ainscow <aainscow@uk.ibm.com>

