From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH v2 0/3] ceph: writeback and page cache fixes
Date: Sat, 02 Jan 2027 05:35:31 +0100
Message-Id: <20270102-ceph-writeback-fixes-v2-0-1563148144b2@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22Nyw6CMBBFf8V07Rg6MfhY+R+GRRmmMj4o6SBKC
 P9uwbhzeXIfZzTKUVjNcTWayL2ohCYBrleGatdcGKRKbDDD3KLdAXFbwytKx6WjG3h5s0LGiN6
 jt7T1Jk3byEuQlufiy/osr0zd/DU3atEuxGHx9nbu/RSH/4reQgZ7R0xV6SqP+Ynug4YNhYcpp
 mn6AAn6ItXKAAAA
X-Change-ID: 20261217-ceph-writeback-fixes-0e22ff2f1c4f
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798864551; l=2698;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=c7ZQE2N+NlzUyRH/wlYnnyVoGzuo5BsG2eP05EbTDKQ=;
 b=8/t7mu4rLCSTYQvdZoEWmsXHqIIdFChggp9a4KYk0fnijCObQYo0laEcj9nFZyQO+D7zHlUIQ
 JPPEi87wzO+BReEu0AjGFobp7eDgm6xPWaBecQTebvhdHXMlgkeLPpS
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These were found while reviewing "ceph: don't let a mapped write
overwrite other clients' writes", in code that series does not change,
and are independent of it:

Patch 1: writing a folio of an older snap context from write_begin or
page_mkwrite oopsed on a NULL wbc when the OSD request could not be
allocated.

Patch 2: an AIO O_DIRECT read into a shared mapping of a ceph file
dirtied the folio in the messenger worker, waiting for a folio lock that
writeback held until a reply on the same connection: the connection
hung.

Patch 3: a folio faulted or read around while the file was in MIX (no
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
as Fc in use), so other clients wait for it.  Nor does patch 3 cover
data read without Fc from the local cache (fsc): netfs reads it without
asking ceph, so it is not marked.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
Changes in v2:
- Drop patch 1 of v1 (fsync() losing the writeback error): testing has
  the fix already, in 0d669be7d23a ("ceph: preserve data writeback errors
  in fsync()") and 0166b80cb6f5 ("ceph: preserve writeback error on cap
  flush error in ceph_fsync()").
- Rebase onto testing and test again, no code changes.
- Patch 2: describe what ceph_dirty_folio() does on testing now when the
  folio is dirtied after the dirty caps were flushed.
- Link to v1: https://patch.msgid.link/20261219-ceph-writeback-fixes-v1-0-8acecdbadf26@clyso.com

---
Xiubo Li (3):
      ceph: don't pass a NULL wbc to folio_redirty_for_writepage()
      ceph: don't dirty the pages of an AIO direct read in the messenger worker
      ceph: drop a folio read without Fc before a store dirties it

 fs/ceph/addr.c  | 135 ++++++++++++++++++++++++++++++++++++++++++++++++++------
 fs/ceph/file.c  |  84 ++++++++++++++++++++++++++++++++---
 fs/ceph/super.c |   7 +++
 fs/ceph/super.h |   5 +++
 4 files changed, 212 insertions(+), 19 deletions(-)
---
base-commit: bdf85c3de6e273e7b5b17d71076ffaaeeb61f16a
change-id: 20261217-ceph-writeback-fixes-0e22ff2f1c4f

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

