From: Xiubo Li <xiubo.li@clyso.com>
Date: Wed, 23 Dec 2026 10:01:04 +0100
Subject: [PATCH v3 1/2] ceph: take a forwarded request off its wait list
 before resending it
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-b4-ceph-fix-abort-request-uaf-new-v3-1-72a73b04e011@clyso.com>
References: <20261223-b4-ceph-fix-abort-request-uaf-new-v3-0-72a73b04e011@clyso.com>
In-Reply-To: <20261223-b4-ceph-fix-abort-request-uaf-new-v3-0-72a73b04e011@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>, Sage Weil <sage@newdream.net>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798016526; l=2020;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=zdcux0jAt3OR1Q5JbBZFL00Fx0TJVPgI8OX59ep4CRI=;
 b=4FmHYVuxczujP6NzPtPok+AivnZlhqC6D0zSEFcJSOIgr0vUjZYNsZnUKc1kFSuoLnH0l18T2
 lre3ksdXis3Cn7iQhH7cvyS9cx+A/XW8/nPaDjkEKY+TVKHIrpoHAvR
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

handle_forward() resends a forwarded request with __do_request(), but
unlike __wake_requests() and kick_requests() it does not take the
request off r_wait first.  The request can still be parked there when
the forward is handled:

- the forward was queued while the session was being torn down, and
  the request was kicked and parked waiting for a new MDS map before
  the forward was handled;
- the forward is a further one, with a higher sequence, for a request
  that is already parked.

__do_request() then either parks the request again, adding an r_wait
that is still linked to a list once more, or sends it with r_wait
still linked, and the next wake-up of that list sends it again.

Take the request off r_wait first, as the other two callers do.

Tested with fault injection (a test-only module parameter that feeds a
forward with sequence 1 to a mkdir parked waiting for an MDS map while
the file system is failed) on a KASAN and DEBUG_LIST kernel with
CONFIG_BUG_ON_DATA_CORRUPTION, against a vstart cluster with one active
and two standby MDS daemons:

  base     "list_add double add" and "kernel BUG at lib/list_debug.c:35"
           in __do_request() called from handle_forward(); the mkdir
           hangs in D state
  patched  clean; the mkdir completes once the file system is back

Fixes: 2f2dc053404f ("ceph: MDS client")
Cc: stable@vger.kernel.org
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/mds_client.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 3a208accd422..74f694425a69 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -4476,6 +4476,8 @@ static void handle_forward(struct ceph_mds_client *mdsc,
 		req->r_num_fwd = fwd_seq;
 		req->r_resend_mds = next_mds;
 		put_request_session(req);
+		/* it may be parked, waiting for a map or a session */
+		list_del_init(&req->r_wait);
 		__do_request(mdsc, req);
 	}
 	mutex_unlock(&mdsc->mutex);

-- 
2.53.0

