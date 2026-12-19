From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH 0/4] ceph: writeback and page cache fixes
Date: Sat, 19 Dec 2026 08:53:55 +0100
Message-Id: <20261219-ceph-writeback-fixes-v1-0-8acecdbadf26@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXM0QqCUBCE4VeRvW7Bs0RBryJd6Dqbm2By1koQ3
 71TXX4M/2wUyI6gS7VRxsvDH1NBOlSkQzvdwN4Xk9RySpLOrJgHfmdf0LU6svmK4BoiZmJJj0Y
 lnTN+Qymb69/x7O7Q5ftF+/4Bbqsw0HgAAAA=
X-Change-ID: 20261217-ceph-writeback-fixes-0e22ff2f1c4f
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797666847; l=2352;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=cxQ8/RsAZlvazj41HyF5O52Khg5FdVynzk2U0Iqo7ss=;
 b=0pNFzjkU5j11YFuAP8Btr8+poo3zqG3NkGJkQhoE1NIafGNQpBgEb/Jnjy4i5AZ0dHkqwFHgJ
 6bsgKyFwvGJCIAqr9udVyKHx37yhSAA+OUvelc9+Jj7vAZ2JNHe8AJX
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These were found while reviewing "ceph: don't let a mapped write
overwrite other clients' writes", in code that series does not change,
and are independent of it:

Patch 1: fsync() (without datasync) returned 0 after a failed
writeback, and so did an fsync() restarted after a signal.

Patch 2: writing a folio of an older snap context from write_begin or
page_mkwrite oopsed on a NULL wbc when the OSD request could not be
allocated.

Patch 3: an AIO O_DIRECT read into a shared mapping of a ceph file
dirtied the folio in the messenger worker, waiting for a folio lock that
writeback held until a reply on the same connection: the connection
hung.

Patch 4: a folio faulted or read around while the file was in MIX (no
Fc) stayed cached after the client got Fc and Fb, and a store or
write() into it wrote the stale rest of the folio over other clients'
writes.

Each was reproduced on testing and checked with the fix, on a vstart
cluster with KASAN + lockdep and release kernels; see the patches.

Not fixed here: when the client loses Fc, writepages_finish() and the
invalidation for the revoke drop a folio pinned for DMA (an O_DIRECT
read into a shared mapping), and what is read into it after that is
lost.  Keeping it in the page cache makes the client never ack the Fc
revoke while the pin lasts (__ceph_caps_used() counts any cached page
as Fc in use), so other clients wait for it.  Nor does patch 4 cover
data read without Fc from the local cache (fsc): netfs reads it without
asking ceph, so it is not marked.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
Xiubo Li (4):
      ceph: don't lose the writeback error in fsync()
      ceph: don't pass a NULL wbc to folio_redirty_for_writepage()
      ceph: don't dirty the pages of an AIO direct read in the messenger worker
      ceph: drop a folio read without Fc before a store dirties it

 fs/ceph/addr.c  | 135 ++++++++++++++++++++++++++++++++++++++++++++++++++------
 fs/ceph/caps.c  |  20 ++++++---
 fs/ceph/file.c  |  84 ++++++++++++++++++++++++++++++++---
 fs/ceph/super.c |   7 +++
 fs/ceph/super.h |   5 +++
 5 files changed, 226 insertions(+), 25 deletions(-)
---
base-commit: 52117d176e394dade7c2ef9d39db3d623f0d92cc
change-id: 20261217-ceph-writeback-fixes-0e22ff2f1c4f

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

