From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH v3 0/2] ceph: fix MDS requests left on a wait list
Date: Wed, 23 Dec 2026 10:01:03 +0100
Message-Id: <20261223-b4-ceph-fix-abort-request-uaf-new-v3-0-72a73b04e011@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42Oyw6CMBQFf4V07TWlvIor/8O4aMtFapRiCygh/
 LstxoQly0lOZs5MHFqNjpyimVgctdOm9ZAcIqIa0d4QdOWZMMpyylkBMgWFXQO1/oCQxvZg8TW
 g62EQNbT4BlHymqu8EpQi8Z7Ooh+vjcv1x26Qd1R9EIdFo11v7LSeGOOw+/f4jt4YQwxljimnV
 SYo42f1mJw5KvMkoTeyrbHcY2TeKDMsEpVLlmV0a1yW5QstAUboNgEAAA==
X-Change-ID: 20260827-b4-ceph-fix-abort-request-uaf-new-a98f8c6da00e
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>, Sage Weil <sage@newdream.net>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798016526; l=4205;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=oEZ4l7RlXj3vk3Zn4Hnz8608vkZLtoiNkEAL951I4MU=;
 b=wdNgnORncbbkAvL6zkN9P7A3mpmNNnOkpMPyRvMiss/c7e407dGLMCJzp0RcysViEViUTqAAS
 R0Hz5kcbWy0AdSW0umPeosrvUoE3TcsAz6uoFcA/GzRrJ+bHrqCXt6r
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An MDS request aborted while it is parked on a wait list (r_wait) can
be unregistered and freed while it is still linked, and the next
__wake_requests() walk of that list then uses it after free.  A
forwarded request that is still parked can also be added to a wait
list a second time.

Patch 1 makes handle_forward() take a request off r_wait before
resending it, as the other paths that resend a request do.  Patch 2
takes a request off r_wait whenever it is unregistered, and unregisters
an aborted request that is still parked once its waiter is done with
it; a request in flight stays registered for its unsafe and safe
replies.

The use-after-free, as first seen (trimmed):

 refcount_t: addition on 0; use-after-free.
 WARNING: lib/refcount.c:25 at refcount_warn_saturate+0x6a/0x90
 Workqueue: ceph-msgr ceph_con_workfn [libceph]
 RIP: 0010:refcount_warn_saturate+0x6a/0x90
 Call Trace:
  <TASK>
  __wake_requests+0x3af/0x3d0 [ceph]
  mds_dispatch+0xad/0x240 [ceph]
  ceph_con_process_message+0x88/0x1c0 [libceph]
  ceph_con_v1_try_read+0x316/0x6f0 [libceph]
  ceph_con_workfn+0x1f4/0x500 [libceph]
  process_one_work+0x234/0x600
  worker_thread+0x1e5/0x3c0
  kthread+0xf5/0x130
  ret_from_fork+0x24a/0x360
  ret_from_fork_asm+0x1a/0x30
  </TASK>

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
Changes in v3:
- Do not unregister an aborted request that has reached the MDS
  (Alex).  v2 did, and a mkdir killed after its unsafe reply was not
  replayed after an MDS failover with the journal paused: the
  directory was lost.  Unregister only a request still parked on a
  wait list.  Unregistering every request without an unsafe reply was
  tested too: it loses a mkdir killed just before its unsafe reply in
  the same way, and leaks the caps the MDS issued in a late reply (a
  killed readdir of 300 entries: 2 caps held, 302 issued).
- Take the request off r_wait in __unregister_request(), not only in
  the abort path.  A forward sequence overflow aborts a parked request
  without the abort path, and a further forward then unregistered it
  while still on the wait list (WARN + KASAN use-after-free, on base
  and with the abort-path-only unlink).
- Unregister a parked request whatever aborted it, not only when the
  wait itself failed: a forward sequence overflow and an interrupted
  file lock wait complete the waiter with 0 and left the request
  parked and registered.
- New patch 1: handle_forward() resent a forwarded request without
  taking it off r_wait, so a parked request was added to a wait list
  twice ("list_add double add", and a BUG with
  CONFIG_BUG_ON_DATA_CORRUPTION).  Patch 2 relies on it.
- Drop the handle_reply() change of v2: the abort path no longer
  unregisters a request that has reached the MDS, so it cannot race
  with the trace fill any more.
- Link to v2: https://patch.msgid.link/20260829-b4-ceph-fix-abort-request-uaf-new-v2-1-b5e73c6b2550@clyso.com

Changes in v2:
- Closed a race between the new abort-path unregister and
  handle_reply()'s trace fill: the fill path links
  r_unsafe_target_item onto the inode's unsafe list without
  mdsc->mutex, so the abort path can list_del_init() the item before
  it is ever linked (a no-op), after which the fill links it and no
  one is left to unlink it -- the item then dangles past the request's
  lifetime and the next link on that inode trips DEBUG_LIST ("list_add
  corruption") (reproduced under victim-kill + failover stress).  Take
  mdsc->mutex around the link and only link when the request is not
  aborted and is still registered in the request tree.
- Link to v1: https://patch.msgid.link/20260828-b4-ceph-fix-abort-request-uaf-new-v1-1-96e480d5a028@clyso.com

---
Xiubo Li (2):
      ceph: take a forwarded request off its wait list before resending it
      ceph: unregister aborted requests in ceph_mdsc_wait_request()

 fs/ceph/mds_client.c | 23 ++++++++++++++++++++++-
 1 file changed, 22 insertions(+), 1 deletion(-)
---
base-commit: 52117d176e394dade7c2ef9d39db3d623f0d92cc
change-id: 20260827-b4-ceph-fix-abort-request-uaf-new-a98f8c6da00e

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

