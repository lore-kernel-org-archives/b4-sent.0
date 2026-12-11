From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 11 Dec 2026 07:49:50 +0100
Subject: [PATCH v4 3/6] ceph: report the caps being revoked in a cap
 reconnect
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ceph-append-excl-v4-3-33158ce731d2@clyso.com>
References: <20261211-ceph-append-excl-v4-0-33158ce731d2@clyso.com>
In-Reply-To: <20261211-ceph-append-excl-v4-0-33158ce731d2@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Anthony D'Atri <anthony.datri@gmail.com>, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796971794; l=3837;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=NNlkFtGRXOPpiyW8PVrZ4oYtdIIjuMweH21eBBirqO0=;
 b=g5gLp7Fx0PkJum0SfOBKAD7CT3Pma+kKXhkBw1OUHH5krFlua2dTCGl25TjZYSE3BhuqVI9me
 fGmlSdUe3L0Cmkd6CGtBVLxrRGxvGu4rM0i9A6hSp7AEqpYBKHq++hd
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

reconnect_caps_cb() reports cap->issued to the new MDS as the caps this
client holds.  A cap being revoked has already left cap->issued while
the client may still use it: a write may hold Fw refs, an O_APPEND
write may keep its turn on Fx|Fw|Fb, or the cap message that gives the
cap up (and flushes the new size) may not have been sent yet.  The new
MDS sees no Fw here, and may hand Fx to another writer with a size that
misses this client's write.

Report cap->implemented and the caps that the messages not sent yet
give up as well, as the userspace client does (it reports
cap.implemented).  Reporting a cap that was given up already is
harmless: the MDS revokes it again.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c       | 19 +++++++++++++++++++
 fs/ceph/mds_client.c |  4 ++--
 fs/ceph/super.h      |  2 ++
 3 files changed, 23 insertions(+), 2 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index 0fe826c5eb09..54112b9bd8cd 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -1719,6 +1719,25 @@ static int __cap_unsent_drop(struct ceph_inode_info *ci, struct ceph_cap *cap)
 	return cap->unsent_drop;
 }
 
+/*
+ * The caps to report for @cap in a reconnect.  The MDS takes them as
+ * what this client holds, so they must include the caps being revoked
+ * that it has not given up yet: a write may still be using them, an
+ * O_APPEND write may be keeping its turn (__ceph_append_turn_caps()),
+ * or the message giving them up may not have gone out.  A new MDS that
+ * took cap->issued alone would see no Fw here and could hand Fx to
+ * another writer with a size that misses this client's write.
+ * Reporting a cap that was already given up is harmless: the MDS
+ * revokes it again.  This is what the userspace client reports, too.
+ */
+int __ceph_caps_for_reconnect(struct ceph_inode_info *ci,
+			      struct ceph_cap *cap)
+{
+	lockdep_assert_held(&ci->i_ceph_lock);
+
+	return cap->issued | cap->implemented | __cap_unsent_drop(ci, cap);
+}
+
 static void __cap_msg_done(struct ceph_inode_info *ci)
 {
 	spin_lock(&ci->i_ceph_lock);
diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 1f63ef0736de..b8e97d7ebac6 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -5059,7 +5059,7 @@ static int reconnect_caps_cb(struct inode *inode, int mds, void *arg)
 	if (recon_state->msg_version >= 2) {
 		rec.v2.cap_id = cpu_to_le64(cap->cap_id);
 		rec.v2.wanted = cpu_to_le32(__ceph_caps_wanted(ci));
-		rec.v2.issued = cpu_to_le32(cap->issued);
+		rec.v2.issued = cpu_to_le32(__ceph_caps_for_reconnect(ci, cap));
 		rec.v2.snaprealm = cpu_to_le64(ci->i_snap_realm->ino);
 		rec.v2.pathbase = cpu_to_le64(path_info.vino.ino);
 		rec.v2.flock_len = cpu_to_le32(
@@ -5070,7 +5070,7 @@ static int reconnect_caps_cb(struct inode *inode, int mds, void *arg)
 
 		rec.v1.cap_id = cpu_to_le64(cap->cap_id);
 		rec.v1.wanted = cpu_to_le32(__ceph_caps_wanted(ci));
-		rec.v1.issued = cpu_to_le32(cap->issued);
+		rec.v1.issued = cpu_to_le32(__ceph_caps_for_reconnect(ci, cap));
 		rec.v1.size = cpu_to_le64(i_size_read(inode));
 		ts = inode_get_mtime(inode);
 		ceph_encode_timespec64(&rec.v1.mtime, &ts);
diff --git a/fs/ceph/super.h b/fs/ceph/super.h
index e337bcfb3843..f7c43fd75978 100644
--- a/fs/ceph/super.h
+++ b/fs/ceph/super.h
@@ -951,6 +951,8 @@ extern int __ceph_mark_dirty_caps(struct ceph_inode_info *ci, int mask,
 extern int __ceph_caps_revoking_other(struct ceph_inode_info *ci,
 				      struct ceph_cap *ocap, int mask);
 extern int __ceph_caps_used(struct ceph_inode_info *ci);
+extern int __ceph_caps_for_reconnect(struct ceph_inode_info *ci,
+				     struct ceph_cap *cap);
 
 static inline bool __ceph_is_file_opened(struct ceph_inode_info *ci)
 {

-- 
2.53.0

