From: Xiubo Li <xiubo.li@clyso.com>
Date: Mon, 14 Dec 2026 08:24:45 +0100
Subject: [PATCH 2/2] ceph: keep the snapdir component when building a path
 from a disconnected snapdir
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-ceph-snapdir-reconnect-v1-2-963eef9d7855@clyso.com>
References: <20261214-ceph-snapdir-reconnect-v1-0-963eef9d7855@clyso.com>
In-Reply-To: <20261214-ceph-snapdir-reconnect-v1-0-963eef9d7855@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797233087; l=2857;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=bCNFRtKPigBBbNOD/PLHX4OTaD31lhHwfMcuoTNhIr8=;
 b=1kogko/ke8CMcgrimcV4WhyLL0EQP/qwZsvcYxG57+qpuu9DuRMp+2Dx5l9IK3LglPRxFU4mz
 Pe1PqFL4FrxCfG7a5ZbQIJtC9V5CGcjHzf0DmfrCnrDYGApD28HL1TR
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When open_by_handle_at() decodes the file handle of a snapshot (nfsd
uses the same exportfs code), exportfs reconnects it: ceph_get_parent()
returns the snapdir of the snapped directory, usually as a disconnected
dentry from d_obtain_alias(), and the snapshot name is then looked up
in that dentry.

ceph_mdsc_build_path() stops at the first IS_ROOT dentry.  For a
connected snapdir the loop skips the snapdir and emits an empty
component for it, so d/.snap/s1 is sent as "/s1" relative to d.  For a
disconnected snapdir the loop stops right after "s1", and since the
snapdir has the same ino as d, the MDS gets "s1" relative to d and looks
up the name in the head directory instead of its snapdir.

The lookup then fails with -ENOENT, and exportfs returns -ESTALE.  When
the MDS adds a null dentry trace to that reply, its dir is the head
inode while req->r_parent is the snapdir: ceph_fill_trace() warns
"reply dir mismatch" and then hits BUG_ON(ceph_snap(dir) != dvino.snap).

Emit the empty component when the walk ends at a snapdir dentry, so the
path is the same whether the snapdir is connected or not.

Reproducer: take the file handle of dir/.snap/snap with
name_to_handle_at(), then open_by_handle_at() it on a fresh mount.

Tested on a KASAN build of ceph-client testing against a vstart
cluster: without this patch the decode on a fresh mount hit the
BUG_ON in two runs and failed with ESTALE in a third; with it the
path is sent as "/<snap>" relative to the dir, the handle opens on a
fresh mount, also after .snap was decoded first, and nfsd re-exports
the snapshot across a server remount, all with a clean umount.

Fixes: 570df4e9c23f ("ceph: snapshot nfs re-export")
Cc: stable@vger.kernel.org
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/mds_client.c | 16 +++++++++++++++-
 1 file changed, 15 insertions(+), 1 deletion(-)

diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 1f63ef0736de..d023ddab25b5 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -3055,8 +3055,22 @@ char *ceph_mdsc_build_path(struct ceph_mds_client *mdsc, struct dentry *dentry,
 		cur = parent;
 
 		/* Are we at the root? */
-		if (IS_ROOT(cur))
+		if (IS_ROOT(cur)) {
+			/*
+			 * A disconnected snapdir dentry (from
+			 * ceph_get_parent() during an NFS or
+			 * open_by_handle_at() reconnect) is the root of its
+			 * tree.  It has the same ino as its directory, so
+			 * the path below it must still start with the empty
+			 * component that names the snapdir, as it does when
+			 * the snapdir is connected.
+			 */
+			inode = d_inode(cur);
+			if (for_wire && cur != dentry && inode &&
+			    ceph_snap(inode) == CEPH_SNAPDIR && --pos >= 0)
+				path[pos] = '/';
 			break;
+		}
 
 		/* Are we out of buffer? */
 		if (--pos < 0)

-- 
2.53.0

