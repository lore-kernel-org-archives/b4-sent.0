From: Xiubo Li <xiubo.li@clyso.com>
Date: Mon, 21 Dec 2026 08:31:18 +0100
Subject: [PATCH v4 6/9] ceph: don't leave a session in OPENING when its
 open can't be built
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-ceph-mdsmap-dispatch-stall-v4-6-6c17ad3aa2de@clyso.com>
References: <20261221-ceph-mdsmap-dispatch-stall-v4-0-6c17ad3aa2de@clyso.com>
In-Reply-To: <20261221-ceph-mdsmap-dispatch-stall-v4-0-6c17ad3aa2de@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797838295; l=2200;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=ge2zyAr5nXoiJPfcSm3KWda0F2DmtVe/i+mtF5JUOOc=;
 b=GkArSkIPq6X0j3C2sOp89ZKr8f5snL2HXpJq2hRBZ0VUkGZ8TlwItPthZGQC952FlOxCs1xil
 mhceQV5f7+dARlF+U1YkyBIRiDFFzpav2DP96vgItmZHqcOyqX0+wVk
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__open_session() sets the session to OPENING before it builds the
REQUEST_OPEN.  If the build fails for want of memory, the session stays
OPENING with nothing sent: __do_request() opens only a NEW or CLOSING
session, so every later request for the rank waits on s_waiting
forever, and umount with them.

Build the message first and change the state only once it is ready; a
failed open leaves the session NEW, and the next request opens it.

Tested with two active ranks and a test-only hook failing the next
REQUEST_OPEN build of a client that has no session with rank 1; its
first ls of a directory on rank 1 fails the open, a second one follows:

  +--------+---------------+--------------------+-----------+
  | kernel | session after | second ls          | umount    |
  +--------+---------------+--------------------+-----------+
  | before | opening       | timed out (60 s)   | hung      |
  | after  | open          | 0.05 s             | ok        |
  +--------+---------------+--------------------+-----------+

A cap export recovered before too: the importing MDS sends its own
OPEN.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/mds_client.c | 9 ++++++---
 1 file changed, 6 insertions(+), 3 deletions(-)

diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index fd958048ee03..f8ea0329c989 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -1861,14 +1861,17 @@ static int __open_session(struct ceph_mds_client *mdsc,
 	mstate = ceph_mdsmap_get_state(mdsc->mdsmap, mds);
 	doutc(mdsc->fsc->client, "open_session to mds%d (%s)\n", mds,
 	      ceph_mds_state_name(mstate));
-	session->s_state = CEPH_MDS_SESSION_OPENING;
-	session->s_renew_requested = jiffies;
 
-	/* send connect message */
+	/*
+	 * Build the message first: in OPENING with no open on its way,
+	 * nothing would ever open the session.
+	 */
 	msg = create_session_full_msg(mdsc, CEPH_SESSION_REQUEST_OPEN,
 				      session->s_seq);
 	if (IS_ERR(msg))
 		return PTR_ERR(msg);
+	session->s_state = CEPH_MDS_SESSION_OPENING;
+	session->s_renew_requested = jiffies;
 	ceph_con_send(&session->s_con, msg);
 	return 0;
 }

-- 
2.53.0

