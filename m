From: Christoph Engelbert <me@noctarius.com>
Date: Mon, 07 Dec 2026 13:29:28 +0100
Subject: [PATCH v2 3/4] pnfs/blocklayout: reclaim uncommitted extents after
 a server restart
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-pnfs-layoutcommit-reclaim-nfs-testing-v2-3-431666b0df15@noctarius.com>
References: <20261207-pnfs-layoutcommit-reclaim-nfs-testing-v2-0-431666b0df15@noctarius.com>
In-Reply-To: <20261207-pnfs-layoutcommit-reclaim-nfs-testing-v2-0-431666b0df15@noctarius.com>
To: Trond Myklebust <trondmy@kernel.org>, Anna Schumaker <anna@kernel.org>, 
 Fred Isaman <iisaman@citi.umich.edu>, Andy Adamson <andros@netapp.com>, 
 Alexandros Batsakis <batsakis@netapp.com>, 
 Dean Hildebrand <dhildeb@us.ibm.com>
Cc: linux-nfs@vger.kernel.org, 
 Benjamin Coddington <bcodding@hammerspace.com>, 
 Christoph Hellwig <hch@lst.de>, Chuck Lever <cel@kernel.org>, 
 Christoph Engelbert <me@noctarius.com>, 
 Trond Myklebust <Trond.Myklebust@netapp.com>, 
 Benny Halevy <bhalevy@panasas.com>, Mingyang Guo <guomingyang@nrchpc.ac.cn>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=11437; i=me@noctarius.com;
 h=from:subject:message-id; bh=LVkj6XlpDhI4YWV+8WousdViq0D0dFGw+M21URbIQIA=;
 b=owEBiQJ2/ZANAwAIAVhbnBNI3YM5AcsmYgBrFqaxGkon3PbxGvs6t1DndXvfzk1PA3IEnF+7a
 lSm6yXasJqJAk8EAAEIADkWIQS7rwhH2diBc7a5gYtYW5wTSN2DOQUCaxamsRsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwwLDMACgkQWFucE0jdgzl86A/+JLXGhtjAhL/5Tb3eU4xR+HV3USqQgk7
 oB7wAm4mVwXKcxxjuaVqJq6qhuii1gJ8mL+d7x3cdncFsqyfhpbWhKSu2tdrCdB2/CSA88pOE5K
 ct2LTXWi7N8Yee3YwJWkhWxj1tCDNU8fHGPh80//Gc+mOLG3VuCTvJZP7kS70emr6/O0T8BXV3e
 Y+LMTHhcZqN9uKfYTnRkux3gjPt/lxdP5+qSuBTPUohN4B9dPXwZXvYpBkJ4JvNiPz7v3NOV1r1
 erR7Vuq13Gmv4kVBl/IU43qWzrn4rwLMLon8dnsko8xlVR2wDuU9o8AEjgBVSPyM4rW+kGdCv25
 6A+Rfh07Umt1dA8ru12fl3x+4ZBNiaF+xfDWsbhG3MHel+kNctoxUphb6V16r6Uq0SgJNnOSfYm
 8pXVtT9RomlzEri89mNXsPQcBE/mrG9iKpIGH+r+LXBEtsvHpArPSnPa5y/hHFJOHzu8MaLHZ2k
 aGVTKEOlrNQmfF79QDKs6o1fq+XWII0qZ6NBH+grZZK2sbUMXpOMcHBgLlNU2lktnJQxMzI3csz
 zLc6bwME11QGO0WKXTGaV+1ajY0Kowm8nwj1oTURMgPYAzXiE1+qC0j3W4on6qGGIZt/rKjH2eL
 RLX6b3QChQb83Z2gpQviO+3y5Bw08E/LRVe7kRbJhSVU+JOclHlw=
X-Developer-Key: i=me@noctarius.com; a=openpgp;
 fpr=BBAF0847D9D88173B6B9818B585B9C1348DD8339
X-Endpoint-Received: by B4 Relay for me@noctarius.com/default with auth_id=1712
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Make ext_tree_prepare_commit() honor the reclaim flag of the
LAYOUTCOMMIT arguments, which is set for a LAYOUTCOMMIT with
loca_reclaim set after a server restart. Such a commit encodes the
extents written and not yet committed, as an ordinary commit does, and
also those still tagged EXTENT_COMMITTING: a commit sent before the
restart has not been acknowledged by the restarted server either, and
may be waiting for the recovery the reclaim runs in.

The reclaim tags the extents it encodes EXTENT_RECLAIMING, and
ext_tree_mark_committed() marks only the extents with the tag of its
own commit. The commit sent before the restart can complete at any
time, and when it fails, it must not put back extents that the reclaim
has encoded. A reclaim that does not fit into one LAYOUTCOMMIT must not
mark the extents it has not sent yet either.

A failed reclaim puts its extents back without recording a writeback
error. The state manager sends the reclaim again after an error that
leaves the server unasked, and records the error itself when the server
refuses it. Reporting every failure, as ext_tree_mark_committed() does
for an ordinary commit, would fail fsync() and close() for data that
the next pass of recovery commits.

The new size is the end of every write the server has not
acknowledged. bl_lwb cannot give it, since a commit takes it when it is
sent, so keep the end of those writes in bl_lwb_pending as well, and
forget it once a commit succeeds with nothing left uncommitted. A
reclaim takes bl_lwb as an ordinary commit does, so that a later commit
does not report a size from before the restart. A reclaim with neither
extents nor a new size returns -ENODATA instead of an empty commit.

Nothing sets the flag yet; the next patch sends the reclaim.

Signed-off-by: Christoph Engelbert <me@noctarius.com>
---
 fs/nfs/blocklayout/blocklayout.h |  2 +
 fs/nfs/blocklayout/extent_tree.c | 94 ++++++++++++++++++++++++++++++++--------
 2 files changed, 78 insertions(+), 18 deletions(-)

diff --git a/fs/nfs/blocklayout/blocklayout.h b/fs/nfs/blocklayout/blocklayout.h
index 8a0b4e0d7cd3..208461b59cd8 100644
--- a/fs/nfs/blocklayout/blocklayout.h
+++ b/fs/nfs/blocklayout/blocklayout.h
@@ -137,6 +137,7 @@ struct pnfs_block_extent {
 	enum pnfs_block_extent_state be_state;	/* the state of this extent */
 #define EXTENT_WRITTEN		1
 #define EXTENT_COMMITTING	2
+#define EXTENT_RECLAIMING	3	/* in a reclaim after a server restart */
 	unsigned int	be_tag;
 };
 
@@ -147,6 +148,7 @@ struct pnfs_block_layout {
 	spinlock_t		bl_ext_lock;   /* Protects list manipulation */
 	bool			bl_scsi_layout;
 	u64			bl_lwb;
+	u64			bl_lwb_pending;	/* end of unacked writes */
 };
 
 static inline struct pnfs_block_layout *
diff --git a/fs/nfs/blocklayout/extent_tree.c b/fs/nfs/blocklayout/extent_tree.c
index aa657be6cf98..749d2e978a11 100644
--- a/fs/nfs/blocklayout/extent_tree.c
+++ b/fs/nfs/blocklayout/extent_tree.c
@@ -500,6 +500,8 @@ ext_tree_mark_written(struct pnfs_block_layout *bl, sector_t start,
 out:
 	if (bl->bl_lwb < lwb)
 		bl->bl_lwb = lwb;
+	if (bl->bl_lwb_pending < lwb)
+		bl->bl_lwb_pending = lwb;
 	spin_unlock(&bl->bl_ext_lock);
 
 	__ext_put_deviceids(&tmp);
@@ -529,6 +531,37 @@ static void ext_tree_free_commitdata(struct nfs4_layoutcommit_args *arg,
 	}
 }
 
+/*
+ * Whether a commit carries the extent: one written and not yet committed,
+ * and for a reclaim after a server restart also one whose commit was in
+ * flight, which the restarted server has not acknowledged either.
+ */
+static bool ext_tree_uncommitted(struct pnfs_block_extent *be, bool reclaim)
+{
+	if (be->be_state != PNFS_BLOCK_INVALID_DATA)
+		return false;
+	return be->be_tag == EXTENT_WRITTEN ||
+	       (reclaim && be->be_tag == EXTENT_COMMITTING);
+}
+
+/*
+ * The last byte a commit reports as written. A commit takes bl_lwb. A
+ * reclaim also reports the end of the writes whose commit the server has
+ * not acknowledged, and keeps it until a commit succeeds. Caller holds
+ * bl_ext_lock.
+ */
+static u64 ext_tree_lastbyte(struct pnfs_block_layout *bl, bool reclaim)
+{
+	u64 lwb = bl->bl_lwb;
+
+	bl->bl_lwb = 0;
+	if (reclaim) {
+		lwb = max(lwb, bl->bl_lwb_pending);
+		bl->bl_lwb_pending = lwb;
+	}
+	return lwb ? lwb - 1 : U64_MAX;
+}
+
 static __be32 *encode_block_extent(struct pnfs_block_extent *be, __be32 *p)
 {
 	p = xdr_encode_opaque_fixed(p, be->be_device->deviceid.data,
@@ -553,6 +586,7 @@ static __be32 *encode_scsi_range(struct pnfs_block_extent *be, __be32 *p)
  * @buffer_size: size of the output buffer
  * @count: output pointer to the number of encoded extents
  * @lastbyte: output pointer to the last written byte
+ * @reclaim: encode for a reclaim after a server restart
  *
  * Return values:
  *   %0: Success, all required extents encoded, outputs are valid
@@ -560,14 +594,14 @@ static __be32 *encode_scsi_range(struct pnfs_block_extent *be, __be32 *p)
  */
 static int
 ext_tree_try_encode_commit(struct pnfs_block_layout *bl, __be32 *p,
-		size_t buffer_size, size_t *count, __u64 *lastbyte)
+		size_t buffer_size, size_t *count, __u64 *lastbyte,
+		bool reclaim)
 {
 	struct pnfs_block_extent *be;
 
 	spin_lock(&bl->bl_ext_lock);
 	for (be = ext_tree_first(&bl->bl_ext_rw); be; be = ext_tree_next(be)) {
-		if (be->be_state != PNFS_BLOCK_INVALID_DATA ||
-		    be->be_tag != EXTENT_WRITTEN)
+		if (!ext_tree_uncommitted(be, reclaim))
 			continue;
 
 		(*count)++;
@@ -577,18 +611,16 @@ ext_tree_try_encode_commit(struct pnfs_block_layout *bl, __be32 *p,
 		}
 	}
 	for (be = ext_tree_first(&bl->bl_ext_rw); be; be = ext_tree_next(be)) {
-		if (be->be_state != PNFS_BLOCK_INVALID_DATA ||
-		    be->be_tag != EXTENT_WRITTEN)
+		if (!ext_tree_uncommitted(be, reclaim))
 			continue;
 
 		if (bl->bl_scsi_layout)
 			p = encode_scsi_range(be, p);
 		else
 			p = encode_block_extent(be, p);
-		be->be_tag = EXTENT_COMMITTING;
+		be->be_tag = reclaim ? EXTENT_RECLAIMING : EXTENT_COMMITTING;
 	}
-	*lastbyte = (bl->bl_lwb != 0) ? bl->bl_lwb - 1 : U64_MAX;
-	bl->bl_lwb = 0;
+	*lastbyte = ext_tree_lastbyte(bl, reclaim);
 	spin_unlock(&bl->bl_ext_lock);
 
 	return 0;
@@ -601,6 +633,7 @@ ext_tree_try_encode_commit(struct pnfs_block_layout *bl, __be32 *p,
  * @buffer_size: size of the output buffer
  * @count: output pointer to the number of encoded extents
  * @lastbyte: output pointer to the last written byte
+ * @reclaim: encode for a reclaim after a server restart
  *
  * Return values:
  *   %0: Success, all required extents encoded, outputs are valid
@@ -608,15 +641,15 @@ ext_tree_try_encode_commit(struct pnfs_block_layout *bl, __be32 *p,
  */
 static int
 ext_tree_encode_commit(struct pnfs_block_layout *bl, __be32 *p,
-		size_t buffer_size, size_t *count, __u64 *lastbyte)
+		size_t buffer_size, size_t *count, __u64 *lastbyte,
+		bool reclaim)
 {
 	struct pnfs_block_extent *be, *be_prev;
 	int ret = 0;
 
 	spin_lock(&bl->bl_ext_lock);
 	for (be = ext_tree_first(&bl->bl_ext_rw); be; be = ext_tree_next(be)) {
-		if (be->be_state != PNFS_BLOCK_INVALID_DATA ||
-		    be->be_tag != EXTENT_WRITTEN)
+		if (!ext_tree_uncommitted(be, reclaim))
 			continue;
 
 		(*count)++;
@@ -630,12 +663,11 @@ ext_tree_encode_commit(struct pnfs_block_layout *bl, __be32 *p,
 			p = encode_scsi_range(be, p);
 		else
 			p = encode_block_extent(be, p);
-		be->be_tag = EXTENT_COMMITTING;
+		be->be_tag = reclaim ? EXTENT_RECLAIMING : EXTENT_COMMITTING;
 		be_prev = be;
 	}
 	if (!ret) {
-		*lastbyte = (bl->bl_lwb != 0) ? bl->bl_lwb - 1 : U64_MAX;
-		bl->bl_lwb = 0;
+		*lastbyte = ext_tree_lastbyte(bl, reclaim);
 	} else {
 		*lastbyte = be_prev->be_f_offset + be_prev->be_length;
 		*lastbyte <<= SECTOR_SHIFT;
@@ -650,8 +682,14 @@ ext_tree_encode_commit(struct pnfs_block_layout *bl, __be32 *p,
  * ext_tree_prepare_commit - encode extents that need to be committed
  * @arg: layout commit data
  *
+ * With @arg->reclaim set, for a LAYOUTCOMMIT with loca_reclaim set after a
+ * server restart, it also encodes the extents of a commit that was in
+ * flight, and reports the end of every write the server has not
+ * acknowledged as the last byte written.
+ *
  * Return values:
  *   %0: Success, all required extents are encoded
+ *   %-ENODATA: A reclaim with neither extents nor a size to reclaim
  *   %-ENOSPC: Some extents are encoded, but not all, due to RPC size limit
  *   %-ENOMEM: Out of memory, extents not encoded
  */
@@ -659,6 +697,7 @@ int
 ext_tree_prepare_commit(struct nfs4_layoutcommit_args *arg)
 {
 	struct pnfs_block_layout *bl = BLK_LO2EXT(NFS_I(arg->inode)->layout);
+	bool reclaim = arg->reclaim;
 	size_t count = 0, buffer_size = PAGE_SIZE;
 	__be32 *start_p;
 	int ret;
@@ -670,7 +709,7 @@ ext_tree_prepare_commit(struct nfs4_layoutcommit_args *arg)
 	arg->layoutupdate_pages = &arg->layoutupdate_page;
 
 	ret = ext_tree_try_encode_commit(bl, start_p + 1, buffer_size,
-			&count, &arg->lastbytewritten);
+			&count, &arg->lastbytewritten, reclaim);
 	if (unlikely(ret)) {
 		ext_tree_free_commitdata(arg, buffer_size);
 
@@ -691,7 +730,7 @@ ext_tree_prepare_commit(struct nfs4_layoutcommit_args *arg)
 		}
 
 		ret = ext_tree_encode_commit(bl, start_p + 1, buffer_size,
-				&count, &arg->lastbytewritten);
+				&count, &arg->lastbytewritten, reclaim);
 	}
 
 	*start_p = cpu_to_be32(count);
@@ -710,6 +749,12 @@ ext_tree_prepare_commit(struct nfs4_layoutcommit_args *arg)
 		}
 	}
 
+	/* Neither an extent nor a size the server has not acknowledged */
+	if (reclaim && !ret && !count && arg->lastbytewritten == U64_MAX) {
+		ext_tree_free_commitdata(arg, arg->layoutupdate_len);
+		return -ENODATA;
+	}
+
 	trace_bl_ext_tree_prepare_commit(ret, count,
 			arg->lastbytewritten, !!ret);
 	return ret;
@@ -721,6 +766,7 @@ ext_tree_mark_committed(struct nfs4_layoutcommit_args *arg, int status)
 	struct pnfs_block_layout *bl = BLK_LO2EXT(NFS_I(arg->inode)->layout);
 	struct rb_root *root = &bl->bl_ext_rw;
 	struct pnfs_block_extent *be;
+	unsigned int tag = arg->reclaim ? EXTENT_RECLAIMING : EXTENT_COMMITTING;
 	bool uncommitted = false;
 
 	dprintk("%s status %d\n", __func__, status);
@@ -730,7 +776,7 @@ ext_tree_mark_committed(struct nfs4_layoutcommit_args *arg, int status)
 	spin_lock(&bl->bl_ext_lock);
 	for (be = ext_tree_first(root); be; be = ext_tree_next(be)) {
 		if (be->be_state != PNFS_BLOCK_INVALID_DATA ||
-		    be->be_tag != EXTENT_COMMITTING)
+		    be->be_tag != tag)
 			continue;
 
 		if (status) {
@@ -750,9 +796,21 @@ ext_tree_mark_committed(struct nfs4_layoutcommit_args *arg, int status)
 		be = ext_try_to_merge_left(root, be);
 		be = ext_try_to_merge_right(root, be);
 	}
+	if (!status) {
+		for (be = ext_tree_first(root); be; be = ext_tree_next(be))
+			if (be->be_state == PNFS_BLOCK_INVALID_DATA &&
+			    be->be_tag)
+				break;
+		if (!be)
+			bl->bl_lwb_pending = 0;
+	}
 	spin_unlock(&bl->bl_ext_lock);
 
-	if (uncommitted) {
+	/*
+	 * A failed reclaim is sent again by the state manager, which records
+	 * the error itself when the server refuses it.
+	 */
+	if (uncommitted && !arg->reclaim) {
 		filemap_set_wb_err(arg->inode->i_mapping, -EIO);
 		errseq_set(&arg->inode->i_sb->s_wb_err, -EIO);
 	}

-- 
Git-157)

