From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH 0/2] ceph: fix reconnecting snapshot file handles
Date: Mon, 14 Dec 2026 08:24:43 +0100
Message-Id: <20261214-ceph-snapdir-reconnect-v1-0-963eef9d7855@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQrCMBCE4VcpezZgghTxVcRDupna9bANuyqF0
 nc3rccPZv6VHCZwunUrGb7iMmtDPHXEU9YngpRmSufUxxQvgVGn4JprEQsGnlXB75CGnnHNBWM
 EtXM1jLIc4fvjb/8Mrzbda7RtP0RV/gB6AAAA
X-Change-ID: 20261214-ceph-snapdir-reconnect-2b6ce8adef1e
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797233087; l=2046;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=h8kAbGTbXbVWATnofVeetQ6cFOCOxi+LyYyWLuw/1vM=;
 b=mGwU6NdB8yS4Cj1715xve7UAxtOVzMAbCgwREvtVwEsH/UClCnZK2Vi6AjJUroVnuQG9vRs8/
 eyVzLPEfcC3Dwpj+Vs/owFJAWF8qv0bGkh+BoCSO4l7aN+8qvpaSWwk
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Decoding a CephFS snapshot file handle with open_by_handle_at(), or
through nfsd re-exporting CephFS, goes through exportfs reconnect:
ceph_get_parent() hands back the snapdir as a disconnected dentry and
the names are then looked up under it.  Two bugs on that path crash
the kernel.

Patch 1: when the snapdir inode already has an alias, ceph_lookup()
and ceph_atomic_open() drop the alias d_splice_alias() returned and
leak its reference.  The decode of a dir/.snap handle on a fresh
mount fails with ESTALE, a stat() of dir/.snap racing with it gets
ENOENT, and umount hits "Dentry ... {n=.snap} still in use" and the
BUG in generic_shutdown_super().  An NFS client that keeps the handle
across a server remount triggers it through nfsd.

Patch 2: ceph_mdsc_build_path() drops the empty snapdir component
when the walk ends at a disconnected snapdir, so the MDS looks the
snapshot name up in the head directory.  The decode of a
dir/.snap/<snap> handle then fails with ESTALE or, when the reply
carries a dentry trace, hits BUG_ON(ceph_snap(dir) != dvino.snap) in
ceph_fill_trace() from the reply worker.

Both were found while testing "ceph: do not copy unset bytes into
snapshot file handles" and are independent of it.  Tested on a KASAN
build of the testing branch with a vstart cluster: each failure was
reproduced before and is gone after, with fanotify, NFSv3/v4.2
re-export and open_by_handle_at() cases all clean at umount.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
Xiubo Li (2):
      ceph: return the existing snapdir alias from lookup and atomic_open
      ceph: keep the snapdir component when building a path from a disconnected snapdir

 fs/ceph/dir.c        | 10 +++++++++-
 fs/ceph/file.c       | 13 ++++++++++---
 fs/ceph/mds_client.c | 16 +++++++++++++++-
 3 files changed, 34 insertions(+), 5 deletions(-)
---
base-commit: 27102e1331bc102fb241ecd79091024b605a566d
change-id: 20261214-ceph-snapdir-reconnect-2b6ce8adef1e

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

