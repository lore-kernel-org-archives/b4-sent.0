From: Xiubo Li <xiubo.li@clyso.com>
Date: Thu, 17 Dec 2026 01:38:00 +0100
Subject: [PATCH v4 3/3] ceph: don't let a mapped write overwrite other
 clients' writes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-ceph-mmap-no-overwrite-v4-3-a672de671598@clyso.com>
References: <20261217-ceph-mmap-no-overwrite-v4-0-a672de671598@clyso.com>
In-Reply-To: <20261217-ceph-mmap-no-overwrite-v4-0-a672de671598@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797467882; l=73571;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=OWzMzNTI6uUczzqRUksrV+XWN1THdKaVCws/KqyyS/A=;
 b=L2pqPzanPc6mnnq9w0EyqArTE+5pHUADYVMQe2sqOZdGxVMwlW441O/h48Wmz9q+4fi17UGIy
 snOsuv7jbRyDsd6gCtT6Sf3YdlCzadShrTewdrkp5Ig4YyRFX2TbRJ9
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A store through a shared mapping dirties the whole folio.  Without Fb
(the filelock in MIX, other clients writing the file), their writes go
straight to the OSDs and may land in the same folio, which is then
stale here: writing it back overwrites them.  E.g. B stores bytes 0-15
through a mapping, C pwrite()s bytes 2048-2063 and fsync()s, and B's
writeback loses C's bytes.

So keep a copy of such a folio when ceph_page_mkwrite() dirties it
without Fb (and without lazy I/O), and write back only what differs
from it: as WRITE ops of the changed ranges when there are few, else
the whole run behind a CMPEXT of the copy, resent as the changed ranges
if the compare fails or the OSD refuses it.  Kept folios are gathered
up to 4 MiB, the requests of all their objects in flight at once; runs
a failed request left unsent are retried, not failed, as long as some
request wrote.  Bytes write() puts into a kept folio are sent whatever
their value; a write() apart from those writes the folio back first.

The copy is what this client last knows of the file: zeroing by
the page cache (punched hole, truncate) zeroes it too, and what a
request wrote is taken into it, so a retry sends only what is not
out yet.  A kept folio written back is dropped from the page cache,
so the mapping then reads what others wrote.  A pinned one (GUP) stays
dirty with its copy until it is unpinned, also after a write error;
its bytes are compared, sent and taken into the copy from one image of
it taken before anything is sent, so the copy holds exactly what the
OSDs got.  Once its data in an older snap context is out, it moves to
the context a folio dirtied now gets, and the snapshot can complete.
-ENOMEM is returned from ->writepages, and a busy folio or one under
writeback is waited for and looked at again, so WB_SYNC_ALL writeback
skips nothing.  The length sent of the last folio comes from the size
read under its lock (the frozen size for a snapshot), and a kept folio
wholly past it is dropped, not sent.  The last inode reference is never
put from the writeback itself: evict() would wait for that writeback.
A kept folio under writeback may be dirtied again when that ends, to be
retried: fsync(), and each caller that writes back a range and waits
for it, writes again then, and sync() waits for such folios first.
The copies are charged to the memory cgroup.

If the memory for the copy cannot be had at the write fault, or the
folio is already pinned then (its content may have changed since it
was read), the folio is written back whole, as before this patch, and
may overwrite disjoint changes of other clients.

Only disjoint bytes are protected: a byte stored through the mapping
with the value the copy holds is taken as unchanged, and of two clients
storing the same byte the later writeback wins.  Encrypted files and
fscache keep the old behaviour.

Tested with three kernel mounts of one fs (A, B, C) on a vstart cluster,
KASAN + lockdep and release kernels, no splats:

  | Test                                 | Before        | After       |
  |--------------------------------------|---------------|-------------|
  | B stores, C pwrite()s, same page (1) | C lost 30/30  | C lost 0/30 |
  | Edge cases (2)                       | 15/15 corrupt | 0/15        |
  | Stripes, B+C store, A pwrite()s (3)  | 6/6 corrupt   | 0/6         |
  | B sees C's write after writeback     | 60/60 ok      | 60/60 ok    |
  | fsx, file open on another client     | 3/3 pass      | 3/3 pass    |
  | Busy folio in fdatasync() (4)        | 3 pages lost  | 0 lost      |
  | -ENOMEM in writeback (4)             | data lost     | retried, ok |
  | Hole punched, C writes into it (4)   | C lost        | C kept      |
  | O_DIRECT read into a pinned page (4) | C lost        | 0 wrong     |
  | Lazy I/O write + fsync (4)           | oops          | ok          |
  | Copies charged to the memcg (4)      | 0 of 64 MiB   | 65 MiB      |
  | EOF moved into kept folio (5)        | tail lost     | kept        |
  | Pin stores C, then B again (5)       | OSD keeps C   | OSD has B   |
  | fsync() after a store via a pin (5)  | not on OSD    | on OSD      |
  | Write fault, pinned, snapshot (5)    | livelock      | ok          |
  | CMPEXT request alloc failure (5)     | double kfree  | none        |
  | write() into kept folio, store (6)   | store lost    | on OSD      |
  | First of 9 diff requests fails (6)   | 24/32 lost    | 0/32 lost   |
  | Write error on a pinned folio (6)    | C overwritten | C kept      |
  | Truncate during writeback (6)        | sent past EOF | not sent    |
  | Last inode ref put in writeback (6)  | flusher hangs | ok          |
  | fdatasync(), wb gets -ENOMEM (6)     | not on OSD    | on OSD      |
  | Pinned, older snapc, write fails (6) | fsync loops   | -EIO        |
  | Lost compare, diff request fails (6) | 128/256 lost  | 0/256 lost  |
  | Two write()s apart, C between (6)    | C overwritten | C kept      |
  | All diff requests fail, 1 object (6) | endless retry | -EIO once   |

  (1) B stores 8 bytes, C pwrite()s 8 other bytes, then B msync()s.
  (2) Alex's case, 2 and 300 changed ranges, 64 pages, at EOF.
  (3) Own 64-byte stripes for 30s; before, ~157K bytes per run wrong.
  (4) "Before" is an earlier version of this patch, with fault
      injection where needed.
  (5) "Before" is v3 of this patch; a delay or failure injected to
      open each window, a test module standing in for a device that
      pins the page and stores into it; 1 run each on KASAN and
      release kernels.  The double kfree (of a stale sparse_ext) was
      on the base without "libceph: zero r_ops slots on request
      allocation".
  (6) "Before" is this version without its last review fixes; same
      method as (5), 1 run each on a KASAN kernel.  "wb" is a
      writeback started before, failing after fdatasync() began.

Only a client storing through a mapping in MIX pays for this: a copy
at each write fault, a compare or partial writes on the OSD, and
reading a dropped folio again at the next store.

Reported-by: Alex Markuze <amarkuze@redhat.com>
Link: https://lore.kernel.org/all/CAOJNxRLYtik3sBZNefmvC=s-VScfhDkYcWqTV=6pvmfQvi8-Wg@mail.gmail.com/
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/addr.c  | 1515 ++++++++++++++++++++++++++++++++++++++++++++++++++++---
 fs/ceph/caps.c  |    2 +-
 fs/ceph/file.c  |   13 +-
 fs/ceph/inode.c |    9 +-
 fs/ceph/io.c    |    2 +-
 fs/ceph/super.h |    7 +
 6 files changed, 1472 insertions(+), 76 deletions(-)

diff --git a/fs/ceph/addr.c b/fs/ceph/addr.c
index 4f9cc784a88d..d7be8f0aedbe 100644
--- a/fs/ceph/addr.c
+++ b/fs/ceph/addr.c
@@ -91,6 +91,10 @@ struct ceph_dirty_range {
 	struct ceph_snap_context *snapc;
 	unsigned int start, end;	/* dirty bytes within the folio */
 	bool whole;			/* dirtied as a whole after all */
+	struct folio *base;		/* see ceph_folio_keep_base() */
+	struct folio *sent;		/* see ceph_kept_snap() */
+	/* of a kept folio: bytes write() put in it, see ceph_kept_mark() */
+	unsigned int wstart, wend;
 	struct rcu_head rcu;
 };
 
@@ -121,10 +125,237 @@ static struct ceph_snap_context *ceph_folio_detach_snapc(struct folio *folio)
 	if (!dr)
 		return priv;
 	snapc = dr->snapc;
+	if (dr->base)
+		folio_put(dr->base);
+	WARN_ON_ONCE(dr->sent);
 	kfree_rcu(dr, rcu);
 	return snapc;
 }
 
+/*
+ * A store through a shared mapping may dirty a folio without the buffer
+ * cap (Fb), when other clients have the file open for writing too (the
+ * MDS has its filelock in MIX).  Other clients may then write to the
+ * file, in this folio too, without this client knowing: its folio is
+ * stale, and writing it back whole would overwrite what they wrote,
+ * even after their write completed.
+ *
+ * So keep a copy of the folio as it was when it got dirty (it then gets
+ * write-protected again before it is written back, so a later store
+ * comes back here), and write back only what this client changed in it:
+ * ceph_write_kept().
+ *
+ * The copy is what this client last knew of the file, for the bytes it
+ * did not change: whatever else changes the folio changes the copy too
+ * (ceph_folio_zero_kept()), and the copy takes what is written back
+ * (ceph_kept_written()).  A write() into the folio once Fb is back is
+ * noted as changed whatever its value (ceph_kept_mark()).
+ *
+ * With the folio locked, after it has just been dirtied, as a whole.  If
+ * the memory for the copy cannot be had, the folio goes out whole, as
+ * it always did.
+ */
+static void ceph_folio_keep_base(struct folio *folio)
+{
+	struct ceph_dirty_range *dr;
+	struct folio *base;
+	unsigned int nofs;
+
+	if (WARN_ON_ONCE(__ceph_dirty_range(folio->private) ||
+			 !folio->private))
+		return;
+
+	/* charged to the task that dirties the folio, like the folio itself */
+	nofs = memalloc_nofs_save();
+	base = folio_alloc(GFP_KERNEL_ACCOUNT, folio_order(folio));
+	dr = kmalloc_obj(*dr, GFP_KERNEL_ACCOUNT);
+	memalloc_nofs_restore(nofs);
+	if (!base || !dr) {
+		if (base)
+			folio_put(base);
+		kfree(dr);
+		return;
+	}
+	folio_copy(base, folio);
+	dr->snapc = folio_get_private(folio);
+	dr->start = 0;
+	dr->end = folio_size(folio);
+	dr->whole = true;
+	dr->base = base;
+	dr->sent = NULL;
+	dr->wstart = 0;
+	dr->wend = 0;
+	folio_change_private(folio,
+			     (void *)((unsigned long)dr | CEPH_FOLIO_DIRTY_RANGE));
+}
+
+/* With the folio locked */
+static struct folio *ceph_folio_base(const struct folio *folio)
+{
+	struct ceph_dirty_range *dr = __ceph_dirty_range(folio->private);
+
+	return dr ? dr->base : NULL;
+}
+
+/*
+ * Bytes @off~@len of the locked kept @folio were written by write(): they
+ * go out as changed whatever their value, even if it is what the copy
+ * holds (other clients may have written there since).  Noted beside the
+ * copy, not in it: a later store may give a byte any value.
+ */
+static void ceph_kept_mark(struct ceph_dirty_range *dr, unsigned int off,
+			   unsigned int len)
+{
+	if (dr->wstart >= dr->wend) {
+		dr->wstart = off;
+		dr->wend = off + len;
+	} else {
+		dr->wstart = min(dr->wstart, off);
+		dr->wend = max(dr->wend, off + len);
+	}
+}
+
+/* Whether byte @off of the locked kept folio of @dr counts as changed */
+static inline bool ceph_kept_marked(const struct ceph_dirty_range *dr,
+				    size_t off)
+{
+	return off >= dr->wstart && off < dr->wend;
+}
+
+/*
+ * Before the locked kept @folio is compared with its copy and sent.  A
+ * pinned page (GUP) of it may be written to without the folio lock, at
+ * any time: while its changes are looked for, while a request reads it,
+ * after that.  So the bytes of a pinned folio that are compared, sent and
+ * taken into the copy all come from one image of it, taken here: what
+ * the copy takes is then exactly what the OSDs got.  What is stored
+ * through the pin after this differs from the image, and goes out the
+ * next time (ceph_kept_pending()).  A folio that is not pinned cannot
+ * change: it is locked, and write-protected since it was cleaned.
+ *
+ * -ENOMEM if the image cannot be had: nothing may be sent of the folio
+ * then, for what the OSDs got would not be known.
+ */
+static int ceph_kept_snap(struct folio *folio)
+{
+	struct ceph_dirty_range *dr = __ceph_dirty_range(folio->private);
+	struct folio *snap;
+
+	if (!folio_maybe_dma_pinned(folio))
+		return 0;
+	snap = folio_alloc(GFP_NOFS, folio_order(folio));
+	if (!snap)
+		return -ENOMEM;
+	folio_copy(snap, folio);
+	dr->sent = snap;
+	return 0;
+}
+
+/* The image of the locked kept @folio that is compared and sent */
+static struct folio *ceph_kept_src(struct folio *folio)
+{
+	struct ceph_dirty_range *dr = __ceph_dirty_range(folio->private);
+
+	return dr->sent ?: folio;
+}
+
+static void ceph_kept_snap_put(struct folio *folio)
+{
+	struct ceph_dirty_range *dr = __ceph_dirty_range(folio->private);
+
+	if (dr->sent) {
+		folio_put(dr->sent);
+		dr->sent = NULL;
+	}
+}
+
+/* Bytes @off~@len of the folio of @dr are on the OSDs now */
+static void ceph_kept_unmark(struct ceph_dirty_range *dr, size_t off,
+			     size_t len)
+{
+	if (dr->wstart >= dr->wend || off >= dr->wend ||
+	    off + len <= dr->wstart)
+		return;
+	if (off <= dr->wstart)
+		dr->wstart = min_t(size_t, off + len, dr->wend);
+	else if (off + len >= dr->wend)
+		dr->wend = off;
+	/* else written in the middle only: all of it goes out again */
+}
+
+/*
+ * Bytes @off~@len of the run of folios @folios[@first..] (from the start
+ * of the run) are on the OSDs now: take them into the copies, so that
+ * they are not sent again should the folios have to be written back
+ * again (after an error in another request, or as they are pinned).
+ * From the image that was sent: ceph_kept_snap().
+ */
+static void ceph_kept_written(struct folio **folios, int first,
+			      size_t off, size_t len)
+{
+	int f = first;
+
+	while (len) {
+		struct folio *folio = folios[f];
+		size_t fsize = folio_size(folio), n;
+
+		if (off >= fsize) {
+			off -= fsize;
+			f++;
+			continue;
+		}
+		n = min(len, fsize - off);
+		memcpy_folio(ceph_folio_base(folio), off, ceph_kept_src(folio),
+			     off, n);
+		ceph_kept_unmark(__ceph_dirty_range(folio->private), off, n);
+		off = 0;
+		len -= n;
+		f++;
+	}
+}
+
+/*
+ * Whether the first @len bytes of the locked kept @folio still hold
+ * changes of this client that are not on the OSDs (not in the copy).
+ */
+static bool ceph_kept_pending(struct folio *folio, size_t len)
+{
+	struct ceph_dirty_range *dr = __ceph_dirty_range(folio->private);
+	struct folio *base = dr->base;
+	size_t off = 0;
+	bool diff = dr->wstart < dr->wend && dr->wstart < len;
+
+	while (off < len && !diff) {
+		size_t n = min_t(size_t, len - off, PAGE_SIZE);
+		const u8 *cur = kmap_local_folio(folio, off);
+		const u8 *b = kmap_local_folio(base, off);
+
+		diff = memcmp(cur, b, n);
+		kunmap_local(b);
+		kunmap_local(cur);
+		off += n;
+	}
+	return diff;
+}
+
+/*
+ * Bytes @off~@len of the locked @folio were zeroed in the page cache, as
+ * the file was there (a hole punched, or a truncate): zero them in the
+ * copy kept of it too, or ceph_write_kept() would take them for bytes
+ * this client changed, and write zeros over what other clients may have
+ * written there since.
+ */
+void ceph_folio_zero_kept(struct folio *folio, size_t off, size_t len)
+{
+	struct folio *base = ceph_folio_base(folio);
+
+	if (base) {
+		folio_zero_range(base, off, len);
+		/* what the file holds there now */
+		ceph_kept_unmark(__ceph_dirty_range(folio->private), off, len);
+	}
+}
+
 /*
  * Drop the dirty state of a folio that will not be written back, with
  * the folio locked: its snap context and dirty range, its Fb cap ref and
@@ -205,6 +436,9 @@ static void ceph_folio_note_write(struct inode *inode, struct folio *folio,
 		if (dr) {
 			dr->start = min(dr->start, start);
 			dr->end = max(dr->end, end);
+			/* written, whatever the value: see ceph_kept_mark() */
+			if (dr->base)
+				ceph_kept_mark(dr, start, copied);
 		}
 		return;
 	}
@@ -226,6 +460,10 @@ static void ceph_folio_note_write(struct inode *inode, struct folio *folio,
 	dr->start = start;
 	dr->end = end;
 	dr->whole = false;
+	dr->base = NULL;
+	dr->sent = NULL;
+	dr->wstart = 0;
+	dr->wend = 0;
 	folio_change_private(folio,
 			     (void *)((unsigned long)dr | CEPH_FOLIO_DIRTY_RANGE));
 }
@@ -310,6 +548,7 @@ static void ceph_invalidate_folio(struct folio *folio, size_t offset,
 
 		doutc(cl, "%llx.%llx idx %lu partial dirty page %zu~%zu\n",
 		      ceph_vinop(inode), folio->index, offset, length);
+		ceph_folio_zero_kept(folio, offset, length);
 		/*
 		 * A truncate (or a hole punched up to the end of the folio)
 		 * drops the tail: keep the dirty range inside what is left,
@@ -949,6 +1188,13 @@ struct ceph_writeback_ctl
 	struct folio_batch fbatch;
 	unsigned int processed_in_fbatch;
 
+	/* first error of a folio written synchronously, see ceph_write_kept() */
+	int err;
+	/* a pinned kept folio failed and stays dirty, see ceph_writepages_start() */
+	bool pinned_err;
+	/* kept folios gathered across folio batches, see ceph_write_kept() */
+	struct ceph_merge_batch *mb;
+
 	bool from_pool;
 	struct page **pages;
 	struct page **data_pages;
@@ -1048,6 +1294,840 @@ static u64 get_writepages_data_length(struct inode *inode,
 	return ret;
 }
 
+/* The OSD fails a CMPEXT with -MAX_ERRNO - <offset of the first mismatch> */
+#define CEPH_CMPEXT_MISMATCH(err)	((err) <= -MAX_ERRNO)
+/* ... or refuses it: an OSD without it, or caps without read access */
+static inline bool ceph_cmpext_refused(int err)
+{
+	return err == -EOPNOTSUPP || err == -EACCES || err == -EPERM;
+}
+
+/*
+ * For this long after a compare was lost on an inode, send only the
+ * changed bytes of its folios right away, see ceph_write_kept().
+ */
+#define CEPH_KEPT_CONFLICT_HOLD		HZ
+
+/* A CMPEXT and a WRITE per run of folios */
+#define CEPH_MERGE_EXTS_PER_REQ		(CEPH_OSD_MAX_OPS / 2)
+#define CEPH_MERGE_MAX_EXTS		(4 * CEPH_MERGE_EXTS_PER_REQ)
+#define CEPH_MERGE_MAX_FOLIOS		1024
+/* ... and bytes, nor more than the wsize mount option */
+#define CEPH_MERGE_MAX_BYTES		SZ_4M
+/* Pages of the folios and their copies that fit in a ceph_kept_buf */
+#define CEPH_KEPT_BUF_PAGES		32
+
+/* Requests with the changed bytes in flight at once */
+#define CEPH_DIFF_INFLIGHT		8
+
+/*
+ * A run of folios that ceph_folio_keep_base() kept a copy of, contiguous
+ * in the file and in one object.  The runs of a batch may be in several
+ * objects, written at once.
+ */
+struct ceph_merge_ext {
+	u64 off;			/* file offset */
+	u64 objnum;			/* the object it is in */
+	u64 objoff;			/* offset in the object */
+	size_t len;
+	int first, nr;			/* its folios: folios[first, first + nr) */
+	int pg;				/* its first page in pages[] */
+	/*
+	 * 0 once all it changed is on the OSDs, else the error of a request
+	 * that carried some of it, or 1 if none (not sent, or no request),
+	 * or CEPH_EXT_UNSENT: not sent as another request failed
+	 */
+	int err;
+};
+
+#define CEPH_EXT_UNSENT		2
+
+/* Bytes of a run of folios that differ from the copy */
+struct ceph_diff_run {
+	u32 off;			/* from the start of the run of folios */
+	u32 len;
+};
+
+/* Scratch space of ceph_write_kept(), too big for the stack */
+struct ceph_kept_buf {
+	/* the folios' pages, then their copies' */
+	struct page *pages[2 * CEPH_KEPT_BUF_PAGES];
+	struct ceph_diff_run runs[2 * CEPH_MERGE_MAX_EXTS];
+	int ext_of[2 * CEPH_MERGE_MAX_EXTS];
+};
+
+/* Folios to write back together, see ceph_process_folio_batch() */
+struct ceph_merge_batch {
+	struct folio *folios[CEPH_MERGE_MAX_FOLIOS];
+	struct ceph_merge_ext ext[CEPH_MERGE_MAX_EXTS];
+	struct ceph_kept_buf buf;
+	size_t bytes, max_bytes;
+	int nr_folios, nr_exts;
+};
+
+/*
+ * Find the bytes of @ext's folios (of the images to send of them, see
+ * ceph_kept_snap()) that differ from the copies kept of them.  Store the
+ * ranges in @runs, unless it is NULL, and return how many there are, or
+ * @max + 1 if there are more than @max.
+ */
+static int ceph_ext_diff(const struct ceph_merge_ext *ext,
+			 struct folio **folios, struct ceph_diff_run *runs,
+			 int max)
+{
+	bool open = false;
+	size_t o = 0;
+	int nr = 0, f;
+
+	for (f = ext->first; f < ext->first + ext->nr; f++) {
+		const struct ceph_dirty_range *dr =
+			__ceph_dirty_range(folios[f]->private);
+		struct folio *folio = ceph_kept_src(folios[f]);
+		struct folio *base = dr->base;
+		size_t flen = min_t(size_t, folio_size(folio), ext->len - o);
+		size_t p;
+
+		for (p = 0; p < flen; p += PAGE_SIZE) {
+			size_t plen = min_t(size_t, PAGE_SIZE, flen - p);
+			const u8 *cur = kmap_local_folio(folio, p);
+			const u8 *b = kmap_local_folio(base, p);
+			size_t i = 0;
+
+			while (i < plen) {
+				bool diff;
+
+				/* skip what is unchanged a word at a time */
+				while (!open && IS_ALIGNED(i, sizeof(long)) &&
+				       i + sizeof(long) <= plen &&
+				       (p + i >= dr->wend ||
+					p + i + sizeof(long) <= dr->wstart) &&
+				       *(const unsigned long *)(cur + i) ==
+				       *(const unsigned long *)(b + i))
+					i += sizeof(long);
+				if (i == plen)
+					break;
+
+				diff = cur[i] != b[i] ||
+				       ceph_kept_marked(dr, p + i);
+				if (diff && !open) {
+					if (nr == max) {
+						kunmap_local(b);
+						kunmap_local(cur);
+						return max + 1;
+					}
+					if (runs) {
+						runs[nr].off = o + p + i;
+						runs[nr].len = 0;
+					}
+					nr++;
+					open = true;
+				} else if (!diff) {
+					open = false;
+				}
+				if (open && runs)
+					runs[nr - 1].len++;
+				i++;
+			}
+			kunmap_local(b);
+			kunmap_local(cur);
+		}
+		o += flen;
+	}
+	return nr;
+}
+
+/*
+ * Find the changed ranges of @ext[0..@n) into @runs, at most @max of
+ * them, and note in @ext_of which run of folios each one is in.  Returns
+ * how many there are, or @max + 1 if there are more (@max stored then).
+ */
+static int ceph_diff_runs(struct ceph_merge_ext *ext, int n,
+			  struct folio **folios, struct ceph_diff_run *runs,
+			  int *ext_of, int max)
+{
+	int i, k, nr, total = 0;
+
+	for (i = 0; i < n; i++) {
+		bool over;
+
+		nr = ceph_ext_diff(&ext[i], folios, runs + total, max - total);
+		over = nr > max - total;
+		if (over)
+			nr = max - total;
+		for (k = 0; k < nr; k++)
+			ext_of[total + k] = i;
+		total += nr;
+		if (over)
+			return max + 1;
+	}
+	return total;
+}
+
+/* Account a write request of the kept paths, as ordinary writeback does */
+static void ceph_kept_write_metrics(struct inode *inode,
+				    struct ceph_osd_request *req, size_t bytes,
+				    int err)
+{
+	struct ceph_mds_client *mdsc = ceph_inode_to_fs_client(inode)->mdsc;
+
+	ceph_update_write_metrics(&mdsc->metric, req->r_start_latency,
+				  req->r_end_latency, bytes, err);
+	if (err >= 0 && bytes)
+		ceph_subvolume_metrics_record_io(mdsc, ceph_inode(inode), true,
+						 bytes, req->r_start_latency,
+						 req->r_end_latency);
+}
+
+/*
+ * Send only the @total ranges @runs of @ext that this client changed, as
+ * ceph_diff_runs() found them, each as a WRITE op, straight from the
+ * folios' @pages.  The bytes it did not change are left as other clients
+ * wrote them.  Every request carries this client's own changes only, so
+ * they need no order among themselves.  What a request wrote is taken
+ * into the copies once it completes.
+ */
+static int ceph_send_diff(struct inode *inode, struct folio **folios,
+			  struct page **pages, struct ceph_merge_ext *ext,
+			  int n, const struct ceph_diff_run *runs,
+			  const int *ext_of, int total,
+			  struct ceph_snap_context *snapc,
+			  struct ceph_writeback_ctl *ceph_wbc)
+{
+	struct ceph_inode_info *ci = ceph_inode(inode);
+	struct ceph_fs_client *fsc = ceph_inode_to_fs_client(inode);
+	struct ceph_osd_client *osdc = &fsc->client->osdc;
+	struct ceph_osd_request *reqs[CEPH_DIFF_INFLIGHT] = {};
+	size_t bytes[CEPH_DIFF_INFLIGHT] = {};
+	int first[CEPH_DIFF_INFLIGHT], last[CEPH_DIFF_INFLIGHT];
+	int i, r, nreq = 0, unsent = total, err = 0;
+	bool wrote = false;
+
+	for (r = 0; r <= total; nreq++) {
+		int slot = nreq % CEPH_DIFF_INFLIGHT;
+		int ops = 1;
+		struct ceph_osd_request *req;
+		u64 wlen, tsize;
+		u32 tseq, hint;
+		int k;
+
+		/* reap the request in this slot, or all of them at the end */
+		for (i = r < total ? slot : 0;
+		     i < (r < total ? slot + 1 : CEPH_DIFF_INFLIGHT); i++) {
+			int err2;
+
+			if (!reqs[i])
+				continue;
+			err2 = ceph_osdc_wait_request(osdc, reqs[i]);
+			ceph_kept_write_metrics(inode, reqs[i], bytes[i], err2);
+			ceph_osdc_put_request(reqs[i]);
+			reqs[i] = NULL;
+			if (err2 < 0) {
+				if (!err)
+					err = err2;
+				for (k = first[i]; k < last[i]; k++)
+					if (ext[ext_of[k]].err > 0)
+						ext[ext_of[k]].err = err2;
+				continue;
+			}
+			for (k = first[i]; k < last[i]; k++)
+				ceph_kept_written(folios, ext[ext_of[k]].first,
+						  runs[k].off, runs[k].len);
+			wrote = true;
+		}
+		if (r == total)
+			break;
+		if (err) {
+			unsent = r;
+			r = total;	/* reap what is in flight */
+			continue;
+		}
+		/* the runs of one object go in a request, the hint last */
+		hint = READ_ONCE(fsc->mount_options->alloc_hint_flags);
+		while (r + ops < total && ops + !!hint < CEPH_OSD_MAX_OPS &&
+		       ext[ext_of[r + ops]].objnum == ext[ext_of[r]].objnum)
+			ops++;
+
+		/*
+		 * The ops' lengths are set here: a run may cross a stripe
+		 * unit within the object, which ceph_osdc_new_request()
+		 * would cut the first op at.  A run never crosses an
+		 * object: ceph_merge_batch_add() and the folios, which are
+		 * not larger than a page here, keep to one.
+		 */
+		wlen = runs[r].len;
+		req = ceph_osdc_new_request(osdc, &ci->i_layout,
+					    ceph_vino(inode),
+					    ext[ext_of[r]].off + runs[r].off,
+					    &wlen, 0, ops + !!hint, CEPH_OSD_OP_WRITE,
+					    CEPH_OSD_FLAG_WRITE, snapc,
+					    ceph_wbc->truncate_seq,
+					    ceph_wbc->truncate_size, false);
+		if (IS_ERR(req)) {
+			err = PTR_ERR(req);
+			unsent = r;
+			r = total;	/* reap what is in flight */
+			continue;
+		}
+		tsize = req->r_ops[0].extent.truncate_size;
+		tseq = req->r_ops[0].extent.truncate_seq;
+		bytes[slot] = 0;
+		first[slot] = r;
+		for (k = 0; k < ops; k++, r++) {
+			const struct ceph_merge_ext *e = &ext[ext_of[r]];
+
+			osd_req_op_extent_init(req, k, CEPH_OSD_OP_WRITE,
+					       e->objoff + runs[r].off,
+					       runs[r].len, tsize, tseq);
+			osd_req_op_extent_osd_data_pages(req, k,
+					pages + e->pg + (runs[r].off >> PAGE_SHIFT),
+					runs[r].len, offset_in_page(runs[r].off),
+					false, false);
+			bytes[slot] += runs[r].len;
+		}
+		last[slot] = r;
+		if (hint)
+			osd_req_op_alloc_hint_init(req, ops, 0, 0, hint);
+		req->r_mtime = inode_get_mtime(inode);
+		ceph_osdc_start_request(osdc, req);
+		reqs[slot] = req;
+	}
+	/*
+	 * The runs of @ext not sent are not out; the others are.  Not sent
+	 * as another request failed, they are tried again: the error is not
+	 * theirs, and their folios may be in other, healthy objects.  Also
+	 * where a failed request had runs of the same @ext (one object, its
+	 * runs in several requests): the error goes per @ext, and a retry
+	 * resends only what is not out.  The writeback still returns it.
+	 * But only if some request wrote: if none did, the error may be
+	 * for all (blocklisted, out of space), and a retry would fail the
+	 * same way forever.
+	 */
+	for (r = unsent; r < total; r++)
+		if (ext[ext_of[r]].err > 0 || wrote)
+			ext[ext_of[r]].err = err == -ENOMEM ||
+					     err == -ERESTARTSYS ?
+					     err : CEPH_EXT_UNSENT;
+	for (i = 0; i < n; i++)
+		if (ext[i].err == 1)
+			ext[i].err = 0;
+	return err;
+}
+
+static int ceph_write_diff(struct inode *inode, struct folio **folios,
+			   struct page **pages, struct ceph_merge_ext *ext,
+			   int n, struct ceph_snap_context *snapc,
+			   struct ceph_writeback_ctl *ceph_wbc)
+{
+	struct ceph_diff_run *runs;
+	int *ext_of;
+	int i, total = 0, err;
+
+	for (i = 0; i < n; i++)
+		total += ceph_ext_diff(&ext[i], folios, NULL, INT_MAX);
+	if (!total) {
+		for (i = 0; i < n; i++)
+			if (ext[i].err > 0)
+				ext[i].err = 0;
+		return 0;
+	}
+	runs = kvmalloc_array(total, sizeof(*runs), GFP_NOFS);
+	ext_of = kvmalloc_array(total, sizeof(*ext_of), GFP_NOFS);
+	if (!runs || !ext_of) {
+		kvfree(ext_of);
+		kvfree(runs);
+		return -ENOMEM;
+	}
+	/* the same this time: the images compared do not change */
+	total = min(total, ceph_diff_runs(ext, n, folios, runs, ext_of,
+					  total));
+	err = ceph_send_diff(inode, folios, pages, ext, n, runs, ext_of,
+			     total, snapc, ceph_wbc);
+	kvfree(ext_of);
+	kvfree(runs);
+	return err;
+}
+
+/*
+ * Write back the runs @ext[0..@n) of the locked @folios, which
+ * ceph_folio_keep_base() kept a copy of when they got dirty.  See there.
+ * The runs may be in several objects: the requests, one or more for each
+ * object, are all in flight at once.
+ *
+ * Send the folios whole, each run after a compare of the object's bytes
+ * against the copy, in the same request: the OSD writes a request only
+ * if no other client wrote there since.  The requests are all in flight
+ * at once.
+ *
+ * A request that lost its compare goes again with only the bytes this
+ * client changed: the bytes it did not change are left as other clients
+ * wrote them meanwhile.  That is what a merge of the folio with what is
+ * there now would write, in one more round trip, and without a read.
+ * Whole folios go out when nobody else writes, though: writes that do
+ * not cover whole blocks are more work for the OSD.  For a while after a
+ * lost compare, the changed bytes are sent right away.
+ *
+ * A byte this client set to the value it had in the copy, after another
+ * client changed it, is taken as not changed: that store is ordered
+ * before the other client's write.
+ *
+ * @buf is scratch space; NULL to allocate it here.
+ *
+ * Returns 0 or a negative error.
+ */
+static int ceph_write_kept(struct inode *inode, struct folio **folios,
+			   struct ceph_merge_ext *ext, int n,
+			   struct ceph_kept_buf *buf,
+			   struct ceph_snap_context *snapc,
+			   struct ceph_writeback_ctl *ceph_wbc)
+{
+	struct ceph_inode_info *ci = ceph_inode(inode);
+	struct ceph_fs_client *fsc = ceph_inode_to_fs_client(inode);
+	struct ceph_client *cl = fsc->client;
+	struct ceph_osd_client *osdc = &fsc->client->osdc;
+	/* a request per object, of up to CEPH_MERGE_EXTS_PER_REQ runs */
+	struct ceph_osd_request *reqs[CEPH_MERGE_MAX_EXTS];
+	int qfirst[CEPH_MERGE_MAX_EXTS], qnr[CEPH_MERGE_MAX_EXTS], nreq = 0;
+	struct ceph_kept_buf *own_buf = NULL;
+	struct page **pages, **bpages;
+	unsigned long conflict = READ_ONCE(ci->i_kept_conflict);
+	bool own_pages = false;
+	int i, q, f, npages = 0, nlost = 0, err = 0, err2;
+	u32 hint;
+
+	for (i = 0; i < n; i++)
+		ext[i].err = 1;
+	if (!buf) {
+		own_buf = kmalloc_obj(*own_buf, GFP_NOFS);
+		if (!own_buf)
+			return -ENOMEM;
+		buf = own_buf;
+	}
+	for (i = 0; i < n; i++)
+		for (f = ext[i].first; f < ext[i].first + ext[i].nr; f++)
+			npages += folio_nr_pages(folios[f]);
+	if (npages <= CEPH_KEPT_BUF_PAGES) {
+		/* no allocation for order-0 folios gathered in a batch */
+		pages = buf->pages;
+		bpages = buf->pages + npages;
+	} else {
+		own_pages = true;
+		pages = kmalloc_array(npages, sizeof(*pages), GFP_NOFS);
+		bpages = kmalloc_array(npages, sizeof(*bpages), GFP_NOFS);
+		if (!pages || !bpages) {
+			err = -ENOMEM;
+			goto out;
+		}
+	}
+	npages = 0;
+	for (i = 0; i < n; i++) {
+		ext[i].pg = npages;
+		for (f = ext[i].first; f < ext[i].first + ext[i].nr; f++) {
+			struct folio *base = ceph_folio_base(folios[f]);
+			struct folio *src;
+			int pg;
+
+			/* nothing goes out without an image of each pinned one */
+			err = ceph_kept_snap(folios[f]);
+			if (err)
+				goto out;
+			src = ceph_kept_src(folios[f]);
+
+			for (pg = 0; pg < folio_nr_pages(folios[f]); pg++) {
+				pages[npages] = folio_page(src, pg);
+				bpages[npages++] = folio_page(base, pg);
+			}
+		}
+	}
+
+	if (!time_in_range(jiffies, conflict,
+			   conflict + CEPH_KEPT_CONFLICT_HOLD)) {
+		int total = ceph_diff_runs(ext, n, folios, buf->runs,
+					   buf->ext_of, 2 * n);
+
+		if (total <= 2 * n) {
+			err = total ? ceph_send_diff(inode, folios, pages, ext,
+						     n, buf->runs, buf->ext_of,
+						     total, snapc,
+						     ceph_wbc) : 0;
+			goto out;
+		}
+	}
+	if (time_in_range(jiffies, conflict,
+			  conflict + CEPH_KEPT_CONFLICT_HOLD)) {
+		err = ceph_write_diff(inode, folios, pages, ext, n, snapc,
+				      ceph_wbc);
+		goto out;
+	}
+
+	/* the allocation hint, as ordinary writeback sends it, goes last */
+	hint = READ_ONCE(fsc->mount_options->alloc_hint_flags);
+	for (i = 0; i < n; i++) {
+		if (nreq && ext[qfirst[nreq - 1]].objnum == ext[i].objnum &&
+		    2 * (qnr[nreq - 1] + 1) + !!hint <= CEPH_OSD_MAX_OPS) {
+			qnr[nreq - 1]++;
+			continue;
+		}
+		qfirst[nreq] = i;
+		qnr[nreq++] = 1;
+	}
+	for (q = 0; q < nreq; q++) {
+		struct ceph_merge_ext *qe = &ext[qfirst[q]];
+		int m = qnr[q];
+		struct ceph_osd_request *req;
+		u64 wlen = qe[0].len, tsize;
+		u32 tseq;
+
+		req = ceph_osdc_new_request(osdc, &ci->i_layout,
+					    ceph_vino(inode), qe[0].off, &wlen,
+					    1, 2 * m + !!hint, CEPH_OSD_OP_WRITE,
+					    CEPH_OSD_FLAG_WRITE, snapc,
+					    ceph_wbc->truncate_seq,
+					    ceph_wbc->truncate_size, false);
+		if (IS_ERR(req)) {
+			reqs[q] = NULL;
+			err = PTR_ERR(req);
+			for (i = 0; i < m; i++)
+				qe[i].err = err;
+			continue;
+		}
+		/* lengths set here, as in ceph_send_diff() */
+		tsize = req->r_ops[1].extent.truncate_size;
+		tseq = req->r_ops[1].extent.truncate_seq;
+		for (i = 0; i < m; i++) {
+			const struct ceph_merge_ext *e = &qe[i];
+
+			osd_req_op_extent_init(req, 2 * i, CEPH_OSD_OP_CMPEXT,
+					       e->objoff, e->len, tsize, tseq);
+			osd_req_op_extent_osd_data_pages(req, 2 * i,
+							 bpages + e->pg, e->len,
+							 0, false, false);
+			osd_req_op_extent_init(req, 2 * i + 1,
+					       CEPH_OSD_OP_WRITE,
+					       e->objoff, e->len,
+					       tsize, tseq);
+			osd_req_op_extent_osd_data_pages(req, 2 * i + 1,
+							 pages + e->pg, e->len,
+							 0, false, false);
+		}
+		if (hint)
+			osd_req_op_alloc_hint_init(req, 2 * m, 0, 0, hint);
+		req->r_mtime = inode_get_mtime(inode);
+		ceph_osdc_start_request(osdc, req);
+		reqs[q] = req;
+	}
+
+	for (q = 0; q < nreq; q++) {
+		struct ceph_merge_ext *qe = &ext[qfirst[q]];
+		int m = qnr[q];
+		size_t bytes = 0;
+
+		if (!reqs[q])
+			continue;
+		err2 = ceph_osdc_wait_request(osdc, reqs[q]);
+		for (i = 0; i < m; i++)
+			bytes += qe[i].len;
+		/* a lost or refused compare: the write that follows counts */
+		if (!CEPH_CMPEXT_MISMATCH(err2) && !ceph_cmpext_refused(err2))
+			ceph_kept_write_metrics(inode, reqs[q], bytes, err2);
+		ceph_osdc_put_request(reqs[q]);
+		if (!err2) {
+			for (i = 0; i < m; i++) {
+				ceph_kept_written(folios, qe[i].first, 0,
+						  qe[i].len);
+				qe[i].err = 0;
+			}
+		} else if (CEPH_CMPEXT_MISMATCH(err2) ||
+			   ceph_cmpext_refused(err2)) {
+			/*
+			 * Lost the compare, or the OSD takes no compare
+			 * (from this client): send what this client changed.
+			 */
+			nlost++;
+			WRITE_ONCE(ci->i_kept_conflict, jiffies);
+			err2 = ceph_write_diff(inode, folios, pages, qe, m,
+					       snapc, ceph_wbc);
+		}
+		/* runs not sent are retried, see ceph_send_diff() */
+		for (i = 0; err2 < 0 && i < m; i++)
+			if (qe[i].err > 0 && qe[i].err != CEPH_EXT_UNSENT)
+				qe[i].err = err2;
+		if (!err)
+			err = err2;
+	}
+	doutc(cl, "%llx.%llx %llu~%zu %d runs of folios, %d requests lost the compare\n",
+	      ceph_vinop(inode), ext[0].off, ext[0].len, n, nlost);
+out:
+	for (i = 0; i < n; i++) {
+		if (!err)
+			ext[i].err = 0;
+		for (f = ext[i].first; f < ext[i].first + ext[i].nr; f++)
+			ceph_kept_snap_put(folios[f]);
+	}
+	if (own_pages) {
+		kfree(bpages);
+		kfree(pages);
+	}
+	kfree(own_buf);
+	return err;
+}
+
+/*
+ * A kept folio written back is dropped from the page cache, so that the
+ * next access reads what other clients wrote to it meanwhile: the bytes
+ * this client did not change are stale by its very being kept.  Even if
+ * the cache cap was granted since (writepages_finish() drops a folio
+ * only without it), as it does not make those bytes current.  With the
+ * folio locked; it is left in place if it got dirty again (an error to
+ * retry, or pinned, see ceph_folio_write_done()), or if a pinned page
+ * (GUP) may still be written to: the store would be lost with the folio.
+ */
+static void ceph_drop_kept_folio(struct inode *inode, struct folio *folio)
+{
+	if (!folio_test_dirty(folio) && !folio_maybe_dma_pinned(folio))
+		generic_error_remove_folio(inode->i_mapping, folio);
+}
+
+/*
+ * Add the locked @folio, cleaned for writeback, to @mb.  False if it does
+ * not fit: too many runs, folios or bytes.
+ */
+static bool ceph_merge_batch_add(struct inode *inode,
+				 struct ceph_merge_batch *mb,
+				 struct folio *folio, loff_t i_size)
+{
+	struct ceph_inode_info *ci = ceph_inode(inode);
+	struct ceph_merge_ext *last = NULL;
+	u64 off = folio_pos(folio), objnum, objoff;
+	size_t len = min_t(u64, folio_size(folio), i_size - off);
+	u32 xlen;
+
+	if (mb->nr_folios == CEPH_MERGE_MAX_FOLIOS ||
+	    (mb->nr_folios && mb->bytes + len > mb->max_bytes))
+		return false;
+	ceph_calc_file_object_mapping(&ci->i_layout, off, len,
+				      &objnum, &objoff, &xlen);
+	if (mb->nr_exts) {
+		last = &mb->ext[mb->nr_exts - 1];
+		if (last->objnum != objnum || last->off + last->len != off ||
+		    last->objoff + last->len != objoff)
+			last = NULL;
+	}
+	if (last) {
+		last->len += len;
+		last->nr++;
+	} else {
+		if (mb->nr_exts == CEPH_MERGE_MAX_EXTS)
+			return false;
+		mb->ext[mb->nr_exts++] = (struct ceph_merge_ext) {
+			.off = off, .objnum = objnum, .objoff = objoff,
+			.len = len, .first = mb->nr_folios, .nr = 1,
+		};
+	}
+	mb->bytes += len;
+	mb->folios[mb->nr_folios++] = folio;
+	return true;
+}
+
+/*
+ * The snap context a folio dirtied now gets, as ceph_dirty_folio() picks
+ * it.  With i_ceph_lock held.
+ */
+static struct ceph_snap_context *__ceph_dirtying_snapc(struct ceph_inode_info *ci)
+{
+	if (__ceph_have_pending_cap_snap(ci))
+		return list_last_entry(&ci->i_cap_snaps, struct ceph_cap_snap,
+				       ci_item)->context;
+	return ci->i_head_snapc;
+}
+
+/*
+ * All the locked kept @folio held in snap context @snapc, an older one
+ * than a folio dirtied now gets, is out, but it is pinned (GUP): it stays
+ * dirty for what is stored through the pin, and that is newer than the
+ * snapshot.  Move it to the context a folio dirtied now gets (as
+ * ceph_dirty_folio() accounts it), so that @snapc can retire: its cap
+ * snap waits for its dirty folios.  Its data is out, so a later write of
+ * the folio cannot reach the OSDs before it.
+ */
+static void ceph_kept_move_snapc(struct inode *inode, struct folio *folio,
+				 struct ceph_snap_context *snapc)
+{
+	struct ceph_inode_info *ci = ceph_inode(inode);
+	struct ceph_mds_client *mdsc = ceph_sb_to_mdsc(inode->i_sb);
+	struct ceph_dirty_range *dr = __ceph_dirty_range(folio->private);
+	struct ceph_snap_context *now;
+	bool rwsem = false;
+
+	spin_lock(&ci->i_ceph_lock);
+	if (!__ceph_have_pending_cap_snap(ci) && !ci->i_head_snapc) {
+		/*
+		 * The head gets its snap context from the realm, under
+		 * snap_rwsem: not waited for with folios locked.  Without
+		 * it the folio stays in @snapc, written again later.
+		 */
+		spin_unlock(&ci->i_ceph_lock);
+		if (!down_read_trylock(&mdsc->snap_rwsem))
+			return;
+		rwsem = true;
+		spin_lock(&ci->i_ceph_lock);
+		if (!__ceph_have_pending_cap_snap(ci) && !ci->i_head_snapc) {
+			struct ceph_snap_realm *realm = ci->i_snap_realm;
+			struct ceph_snap_context *rsnapc;
+
+			/* none once the last cap is gone: stays in @snapc */
+			if (realm) {
+				rsnapc = realm->cached_context;
+				ci->i_head_snapc = ceph_get_snap_context(rsnapc);
+			}
+		}
+	}
+	now = __ceph_dirtying_snapc(ci);
+	if (!now || now == snapc) {
+		spin_unlock(&ci->i_ceph_lock);
+		if (rwsem)
+			up_read(&mdsc->snap_rwsem);
+		return;
+	}
+	if (__ceph_have_pending_cap_snap(ci))
+		list_last_entry(&ci->i_cap_snaps, struct ceph_cap_snap,
+				ci_item)->dirty_pages++;
+	else
+		ci->i_wrbuffer_ref_head++;
+	/* the reference of @snapc is put below, and leaves it non-zero */
+	ci->i_wrbuffer_ref++;
+	WRITE_ONCE(dr->snapc, ceph_get_snap_context(now));
+	spin_unlock(&ci->i_ceph_lock);
+	if (rwsem)
+		up_read(&mdsc->snap_rwsem);
+
+	doutc(ceph_inode_to_client(inode),
+	      "%llx.%llx pinned folio %lu snapc %lld -> %lld\n",
+	      ceph_vinop(inode), folio->index, snapc->seq, now->seq);
+	ceph_put_wrbuffer_cap_refs(ci, 1, snapc);
+	ceph_put_snap_context(snapc);
+}
+
+/*
+ * Finish the writeback of the locked @folio, of snap context @snapc,
+ * with result @err (0 or a negative error).
+ */
+static int ceph_folio_write_done(struct inode *inode,
+				 struct writeback_control *wbc,
+				 struct folio *folio,
+				 struct ceph_snap_context *snapc, int err)
+{
+	struct ceph_inode_info *ci = ceph_inode(inode);
+	struct ceph_fs_client *fsc = ceph_inode_to_fs_client(inode);
+	struct ceph_client *cl = fsc->client;
+	struct ceph_snap_context *oldest;
+	struct writeback_control tmp_wbc = {};
+	/*
+	 * -ENOMEM: no memory for what ceph_write_kept() needs; -EAGAIN: a
+	 * kept folio not sent, see ceph_merge_batch_flush()
+	 */
+	bool retry = err == -ERESTARTSYS ||
+		     ((err == -ENOMEM || err == -EAGAIN) &&
+		      ceph_folio_base(folio));
+
+	if (!wbc)
+		wbc = &tmp_wbc;
+	if (err < 0 && !retry) {
+		if (err == -EBLOCKLISTED)
+			fsc->blocklisted = true;
+		doutc(cl, "%llx.%llx setting mapping error %d %p\n",
+		      ceph_vinop(inode), err, folio);
+		mapping_set_error(&inode->i_data, err);
+		ceph_set_error_write(ci);
+		wbc->pages_skipped++;
+	}
+	/*
+	 * Killed by SIGKILL, no memory for the copies ceph_write_kept()
+	 * needs, or not sent as another request of the batch failed
+	 * (-EAGAIN): try again later.  Or a kept folio is out (or failed),
+	 * but a pinned page (GUP) of it may still be written to: it stays
+	 * dirty, with its copy, for what is stored there to go out the same
+	 * way.  Left clean, the store would dirty it without a copy (no
+	 * ceph_page_mkwrite()), and it would go out whole, over what other
+	 * clients wrote meanwhile.  It is written back again, with what
+	 * changed since, till unpinned: in the current snap context once it
+	 * is out, see ceph_kept_move_snapc().
+	 */
+	if (retry ||
+	    (ceph_folio_base(folio) && folio_maybe_dma_pinned(folio))) {
+		doutc(cl, "%llx.%llx interrupted page %p: %d\n",
+		      ceph_vinop(inode), folio, err);
+		/* dirty again with what it had: see ceph_fsync() */
+		if (retry)
+			atomic_inc(&ci->i_kept_retry);
+		if (!err) {
+			ceph_kept_move_snapc(inode, folio, snapc);
+			ceph_clear_error_write(ci);
+		}
+		folio_redirty_for_writepage(wbc, folio);
+		folio_end_writeback(folio);
+		if (atomic_long_dec_return(&fsc->writeback_count) <
+				CONGESTION_OFF_THRESH(fsc->mount_options->congestion_kb))
+			fsc->write_congested = false;
+		return err;
+	}
+	if (!err) {
+		doutc(cl, "%llx.%llx cleaned page %p\n",
+		      ceph_vinop(inode), folio);
+		ceph_clear_error_write(ci);
+		err = 0;  /* vfs expects us to return 0 */
+	}
+	oldest = ceph_folio_detach_snapc(folio);
+	WARN_ON_ONCE(oldest != snapc);
+	folio_end_writeback(folio);
+	ceph_put_wrbuffer_cap_refs(ci, 1, snapc);
+	ceph_put_snap_context(snapc);  /* page's reference */
+
+	if (atomic64_dec_return(&fsc->mdsc->dirty_folios) <= 0) {
+		wake_up_all(&fsc->mdsc->flush_end_wq);
+		WARN_ON(atomic64_read(&fsc->mdsc->dirty_folios) < 0);
+	}
+
+	if (atomic_long_dec_return(&fsc->writeback_count) <
+	    CONGESTION_OFF_THRESH(fsc->mount_options->congestion_kb))
+		fsc->write_congested = false;
+
+	return err;
+}
+
+/*
+ * A kept folio under writeback may be dirtied again when that ends, with
+ * what it had before, to be retried (see ceph_folio_write_done()).  Not
+ * dirty when the range is looked at, it is only waited for: write again
+ * then, till no such retry came up meanwhile.  For every caller that
+ * needs what was written to the range before on the OSDs.
+ */
+int ceph_write_and_wait_range(struct inode *inode, loff_t start, loff_t end)
+{
+	struct ceph_inode_info *ci = ceph_inode(inode);
+	int ret, retried;
+
+	do {
+		retried = atomic_read(&ci->i_kept_retry);
+		ret = filemap_write_and_wait_range(inode->i_mapping, start,
+						   end);
+	} while (!ret && atomic_read(&ci->i_kept_retry) != retried);
+	return ret;
+}
+
+/* The same, with the writeback errors reported to @file */
+int ceph_file_write_and_wait_range(struct file *file, loff_t start,
+				   loff_t end)
+{
+	struct ceph_inode_info *ci = ceph_inode(file->f_mapping->host);
+	int ret, retried;
+
+	do {
+		retried = atomic_read(&ci->i_kept_retry);
+		ret = file_write_and_wait_range(file, start, end);
+	} while (!ret && atomic_read(&ci->i_kept_retry) != retried);
+	return ret;
+}
+
 /*
  * Write a folio, but leave it locked.
  *
@@ -1078,8 +2158,13 @@ static int write_folio_nounlock(struct folio *folio,
 	doutc(cl, "%llx.%llx folio %p idx %lu\n", ceph_vinop(inode), folio,
 	      folio->index);
 
-	if (ceph_inode_is_shutdown(inode))
+	if (ceph_inode_is_shutdown(inode)) {
+		struct writeback_control tmp_wbc = {};
+
+		/* left dirty, dropped with its accounting with the inode */
+		folio_redirty_for_writepage(wbc ?: &tmp_wbc, folio);
 		return -EIO;
+	}
 
 	/* verify this is a writeable snap context */
 	snapc = ceph_folio_snap_context(folio);
@@ -1134,6 +2219,29 @@ static int write_folio_nounlock(struct folio *folio,
 	    CONGESTION_ON_THRESH(fsc->mount_options->congestion_kb))
 		fsc->write_congested = true;
 
+	if (ceph_folio_base(folio)) {
+		struct ceph_merge_ext ext = {
+			.off = page_off, .len = len, .first = 0, .nr = 1,
+		};
+		u32 xlen;
+
+		/* kept whole, see ceph_folio_keep_base() */
+		WARN_ON_ONCE(start);
+		ceph_calc_file_object_mapping(&ci->i_layout, page_off, len,
+					      &ext.objnum, &ext.objoff, &xlen);
+		folio_start_writeback(folio);
+		atomic_inc(&ci->i_kept_wb);
+		err = ceph_write_kept(inode, &folio, &ext, 1, NULL, snapc,
+				      &ceph_wbc);
+		/* done if all this client changed is out after all */
+		if (err < 0 && (!ext.err || !ceph_kept_pending(folio, len)))
+			err = 0;
+		err = ceph_folio_write_done(inode, wbc, folio, snapc, err);
+		atomic_dec(&ci->i_kept_wb);
+		ceph_drop_kept_folio(inode, folio);
+		return err;
+	}
+
 	req = ceph_osdc_new_request(osdc, &ci->i_layout, ceph_vino(inode),
 				    page_off, &wlen, 0,
 				    alloc_hint_flags ? 2 : 1,
@@ -1196,51 +2304,7 @@ static int write_folio_nounlock(struct folio *folio,
 						 req->r_end_latency);
 	fscrypt_free_bounce_page(bounce_page);
 	ceph_osdc_put_request(req);
-	if (err == 0)
-		err = len;
-
-	if (err < 0) {
-		struct writeback_control tmp_wbc;
-		if (!wbc)
-			wbc = &tmp_wbc;
-		if (err == -ERESTARTSYS) {
-			/* killed by SIGKILL */
-			doutc(cl, "%llx.%llx interrupted page %p\n",
-			      ceph_vinop(inode), folio);
-			folio_redirty_for_writepage(wbc, folio);
-			folio_end_writeback(folio);
-			if (atomic_long_dec_return(&fsc->writeback_count) <
-					CONGESTION_OFF_THRESH(fsc->mount_options->congestion_kb))
-				fsc->write_congested = false;
-			return err;
-		}
-		if (err == -EBLOCKLISTED)
-			fsc->blocklisted = true;
-		doutc(cl, "%llx.%llx setting mapping error %d %p\n",
-		      ceph_vinop(inode), err, folio);
-		mapping_set_error(&inode->i_data, err);
-		wbc->pages_skipped++;
-	} else {
-		doutc(cl, "%llx.%llx cleaned page %p\n",
-		      ceph_vinop(inode), folio);
-		err = 0;  /* vfs expects us to return 0 */
-	}
-	oldest = ceph_folio_detach_snapc(folio);
-	WARN_ON_ONCE(oldest != snapc);
-	folio_end_writeback(folio);
-	ceph_put_wrbuffer_cap_refs(ci, 1, snapc);
-	ceph_put_snap_context(snapc);  /* page's reference */
-
-	if (atomic64_dec_return(&fsc->mdsc->dirty_folios) <= 0) {
-		wake_up_all(&fsc->mdsc->flush_end_wq);
-		WARN_ON(atomic64_read(&fsc->mdsc->dirty_folios) < 0);
-	}
-
-	if (atomic_long_dec_return(&fsc->writeback_count) <
-	    CONGESTION_OFF_THRESH(fsc->mount_options->congestion_kb))
-		fsc->write_congested = false;
-
-	return err;
+	return ceph_folio_write_done(inode, wbc, folio, snapc, err);
 }
 
 /*
@@ -1442,6 +2506,9 @@ void ceph_init_writeback_ctl(struct address_space *mapping,
 	ceph_wbc->offset = 0;
 	ceph_wbc->len = 0;
 	ceph_wbc->from_pool = false;
+	ceph_wbc->err = 0;
+	ceph_wbc->pinned_err = false;
+	ceph_wbc->mb = NULL;
 
 	ceph_folio_batch_init(ceph_wbc);
 
@@ -1712,6 +2779,74 @@ static inline int move_dirty_folio_in_page_array(struct address_space *mapping,
 	return 0;
 }
 
+/* Write back the folios gathered in @mb, then unlock and release them. */
+static void ceph_merge_batch_flush(struct inode *inode,
+				   struct writeback_control *wbc,
+				   struct ceph_writeback_ctl *ceph_wbc,
+				   struct ceph_merge_batch *mb)
+{
+	int i, e = 0, err;
+
+	if (!mb->nr_folios)
+		return;
+	err = ceph_write_kept(inode, mb->folios, mb->ext, mb->nr_exts,
+			      &mb->buf, ceph_wbc->snapc, ceph_wbc);
+	for (i = 0; i < mb->nr_folios; i++) {
+		struct folio *folio = mb->folios[i];
+		const struct ceph_merge_ext *ext;
+		size_t len;
+		int rc;
+
+		if (i == mb->ext[e].first + mb->ext[e].nr)
+			e++;
+		ext = &mb->ext[e];
+		/* as much as was sent of it */
+		len = min_t(u64, folio_size(folio),
+			    ext->off + ext->len - folio_pos(folio));
+		/*
+		 * The error is this folio's only if its run is not all out
+		 * and some change of it is not: other requests may have
+		 * failed.  The error of its own request if it has one.
+		 * Redirtied on an error worth a retry: tell the caller.
+		 */
+		if (!ext->err || !ceph_kept_pending(folio, len))
+			rc = 0;
+		else if (ext->err == CEPH_EXT_UNSENT)
+			rc = -EAGAIN;
+		else
+			rc = ext->err < 0 ? ext->err : err;
+		rc = ceph_folio_write_done(inode, wbc, folio,
+					   ceph_folio_snap_context(folio), rc);
+		atomic_dec(&ceph_inode(inode)->i_kept_wb);
+		if (rc < 0 && rc != -EAGAIN && rc != -ENOMEM &&
+		    rc != -ERESTARTSYS && folio_test_dirty(folio))
+			ceph_wbc->pinned_err = true;
+		/* not sent: what failed is the request that made it so */
+		if (rc == -EAGAIN)
+			rc = err;
+		if (rc < 0 && !ceph_wbc->err)
+			ceph_wbc->err = rc;
+		ceph_drop_kept_folio(inode, folio);
+		folio_unlock(folio);
+		folio_put(folio);
+	}
+	mb->nr_folios = 0;
+	mb->nr_exts = 0;
+	mb->bytes = 0;
+}
+
+/* Send what is left gathered in the writeback's merge batch, and free it */
+static void ceph_merge_batch_finish(struct inode *inode,
+				    struct writeback_control *wbc,
+				    struct ceph_writeback_ctl *ceph_wbc)
+{
+	if (!ceph_wbc->mb)
+		return;
+	ceph_merge_batch_flush(inode, wbc, ceph_wbc, ceph_wbc->mb);
+	kvfree(ceph_wbc->mb);
+	ceph_wbc->mb = NULL;
+}
+
 static
 void ceph_process_folio_batch(struct address_space *mapping,
 			      struct writeback_control *wbc,
@@ -1720,8 +2855,10 @@ void ceph_process_folio_batch(struct address_space *mapping,
 	struct inode *inode = mapping->host;
 	struct ceph_fs_client *fsc = ceph_inode_to_fs_client(inode);
 	struct ceph_client *cl = fsc->client;
+	struct ceph_merge_batch *mb = ceph_wbc->mb;
 	struct folio *folio = NULL;
 	u64 start, end;
+	loff_t isize;
 	unsigned i;
 	int rc;
 
@@ -1737,18 +2874,49 @@ void ceph_process_folio_batch(struct address_space *mapping,
 			folio_test_dirty(folio),
 			folio_test_locked(folio));
 
+wait:
 		if (folio_test_writeback(folio) ||
 		    folio_test_private_2(folio) /* [DEPRECATED] */) {
 			doutc(cl, "waiting on writeback %p\n", folio);
+			/* not with the folios gathered locked */
+			if (mb)
+				ceph_merge_batch_flush(inode, wbc, ceph_wbc, mb);
 			folio_wait_writeback(folio);
 			folio_wait_private_2(folio); /* [DEPRECATED] */
-			continue;
+			/*
+			 * Then look at it again: it may have got dirty again
+			 * before its writeback ended (a kept folio that is
+			 * pinned, see ceph_folio_write_done()), with bytes
+			 * that writeback did not send, and a WB_SYNC_ALL
+			 * writeback must not return without them.
+			 */
 		}
 
-		if (ceph_wbc->locked_pages == 0)
+		if (ceph_wbc->locked_pages == 0 && !(mb && mb->nr_folios)) {
 			folio_lock(folio);
-		else if (!folio_trylock(folio))
-			break;
+		} else if (!folio_trylock(folio)) {
+			if (ceph_wbc->locked_pages)
+				break;
+			/*
+			 * Only the folios gathered in @mb are locked: send
+			 * them first, then wait for this one.  Breaking out
+			 * here would skip it in this pass, as the caller
+			 * goes on past the rest of the batch when nothing
+			 * is left locked, and a WB_SYNC_ALL writeback would
+			 * return with it still dirty.
+			 */
+			ceph_merge_batch_flush(inode, wbc, ceph_wbc, mb);
+			folio_lock(folio);
+		}
+
+		/* under writeback again since the wait: wait for it again */
+		if (folio_test_writeback(folio) ||
+		    folio_test_private_2(folio) /* [DEPRECATED] */) {
+			folio_unlock(folio);
+			if (ceph_wbc->locked_pages)
+				break;
+			goto wait;
+		}
 
 		rc = ceph_check_folio_before_write(mapping, wbc,
 						   ceph_wbc, folio);
@@ -1762,6 +2930,79 @@ void ceph_process_folio_batch(struct address_space *mapping,
 			break;
 		}
 
+		/*
+		 * Of a folio dirtied through a shared mapping without Fb,
+		 * only the bytes changed go out, see ceph_write_kept(),
+		 * together with others like it in the same object: first
+		 * send what was gathered for a plain write so far.
+		 */
+		if (ceph_folio_base(folio)) {
+			if (ceph_wbc->locked_pages) {
+				folio_unlock(folio);
+				break;
+			}
+			if (!folio_clear_dirty_for_io(folio)) {
+				folio_unlock(folio);
+				folio_put(folio);
+				ceph_wbc->fbatch.folios[i] = NULL;
+				continue;
+			}
+			wbc->nr_to_write -= folio_nr_pages(folio);
+			if (!mb) {
+				mb = ceph_wbc->mb = kvzalloc(sizeof(*mb), GFP_NOFS);
+				if (mb)
+					mb->max_bytes =
+						min_t(size_t, CEPH_MERGE_MAX_BYTES,
+						      fsc->mount_options->wsize);
+			}
+			if (!mb) {
+				/* on its own then */
+				rc = write_folio_nounlock(folio, wbc);
+				if (rc < 0) {
+					doutc(cl, "%llx.%llx folio %p: %d\n",
+					      ceph_vinop(inode), folio, rc);
+					if (!ceph_wbc->err)
+						ceph_wbc->err = rc;
+				}
+				folio_unlock(folio);
+				folio_put(folio);
+				ceph_wbc->fbatch.folios[i] = NULL;
+				continue;
+			}
+			/*
+			 * As far as EOF now that the folio is locked: a write
+			 * may have moved it into the folio since this pass
+			 * began, and the folio gets cleaned as a whole.
+			 */
+			isize = ceph_wbc->size_stable ? ceph_wbc->i_size :
+							i_size_read(inode);
+			/*
+			 * Or a truncate moved EOF in front of it since it was
+			 * checked (the page cache is truncated after i_size
+			 * is set): nothing of it is to be written then.
+			 */
+			if (folio_pos(folio) >= isize) {
+				ceph_folio_drop_dirty(inode, folio);
+				folio_unlock(folio);
+				folio_put(folio);
+				ceph_wbc->fbatch.folios[i] = NULL;
+				continue;
+			}
+			if (!ceph_merge_batch_add(inode, mb, folio, isize)) {
+				ceph_merge_batch_flush(inode, wbc, ceph_wbc, mb);
+				WARN_ON_ONCE(!ceph_merge_batch_add(inode, mb, folio,
+								   isize));
+			}
+			folio_start_writeback(folio);
+			atomic_inc(&ceph_inode(inode)->i_kept_wb);
+			if (is_write_congestion_happened(fsc))
+				fsc->write_congested = true;
+			ceph_wbc->fbatch.folios[i] = NULL;
+			continue;
+		}
+		if (mb)
+			ceph_merge_batch_flush(inode, wbc, ceph_wbc, mb);
+
 		/*
 		 * Nor may it need an extent beyond the request's ops: check
 		 * that before the folio is cleaned, as redirtying it would
@@ -1823,6 +3064,7 @@ void ceph_process_folio_batch(struct address_space *mapping,
 		ceph_wbc->len += end - start;
 	}
 
+	/* kept folios gathered stay locked for the next folio batch */
 	ceph_wbc->processed_in_fbatch = i;
 }
 
@@ -2107,6 +3349,28 @@ void ceph_wait_until_current_writes_complete(struct address_space *mapping,
 /*
  * initiate async writeback
  */
+/*
+ * Put a reference to @inode from its own writeback: if it is the last,
+ * have it put from the inode work instead (its eviction would wait for
+ * this writeback to end).
+ */
+static void ceph_iput_from_writeback(struct inode *inode)
+{
+	struct ceph_inode_info *ci = ceph_inode(inode);
+
+	/*
+	 * The work puts the reference it is queued with.  If it is queued
+	 * already, it holds one of its own until it runs: ours is not the
+	 * last then, unless it ran meanwhile, and then it can be queued.
+	 */
+	while (!iput_if_not_last(inode)) {
+		if (queue_work(ceph_inode_to_fs_client(inode)->inode_wq,
+			       &ci->i_work))
+			return;
+		cond_resched();
+	}
+}
+
 static int ceph_writepages_start(struct address_space *mapping,
 				 struct writeback_control *wbc)
 {
@@ -2114,6 +3378,7 @@ static int ceph_writepages_start(struct address_space *mapping,
 	struct ceph_fs_client *fsc = ceph_inode_to_fs_client(inode);
 	struct ceph_client *cl = fsc->client;
 	struct ceph_writeback_ctl ceph_wbc;
+	struct inode *held;
 	int rc = 0;
 
 	if (wbc->sync_mode == WB_SYNC_NONE && fsc->write_congested)
@@ -2141,6 +3406,14 @@ static int ceph_writepages_start(struct address_space *mapping,
 		return -EIO;
 	}
 
+	/*
+	 * Kept folios complete here, not in an OSD callback: putting their
+	 * Fb cap refs may put what holds the inode.  Hold it meanwhile,
+	 * for its eviction would wait for this writeback.  (Not held if
+	 * it is being freed: nothing holds a cap ref then.)
+	 */
+	held = igrab(inode);
+
 	ceph_init_writeback_ctl(mapping, wbc, &ceph_wbc);
 
 	if (!ceph_inc_osd_stopping_blocker(fsc->mdsc)) {
@@ -2157,6 +3430,18 @@ static int ceph_writepages_start(struct address_space *mapping,
 		goto dec_osd_stopping_blocker;
 	}
 
+	/*
+	 * A kept folio under writeback elsewhere may be redirtied when that
+	 * ends, with what it had before (an error to retry, or pinned, see
+	 * ceph_folio_write_done()); it is not tagged below, and waiting
+	 * for its writeback would not write it.  Wait for it first.  (For
+	 * sync(2) and syncfs(2); ceph_fsync() writes again instead, as this
+	 * is not called if nothing is dirty.)
+	 */
+	if (wbc->sync_mode == WB_SYNC_ALL &&
+	    atomic_read(&ceph_inode(inode)->i_kept_wb))
+		filemap_fdatawait_range_keep_errors(mapping, 0, LLONG_MAX);
+
 	if (wbc->sync_mode == WB_SYNC_ALL || wbc->tagged_writepages)
 		tag_pages_for_writeback(mapping, ceph_wbc.index, ceph_wbc.end);
 
@@ -2212,23 +3497,36 @@ static int ceph_writepages_start(struct address_space *mapping,
 			goto process_folio_batch;
 		}
 
+release_folios:
 		/*
 		 * We stop writing back only if we are not doing
 		 * integrity sync. In case of integrity sync we have to
 		 * keep going until we have written all the pages
 		 * we tagged for writeback prior to entering this loop.
+		 * (Kept folios count too, even if only gathered so far.)
+		 * Nor once killed: the rest would only be redirtied.
 		 */
-		if (wbc->nr_to_write <= 0 && wbc->sync_mode == WB_SYNC_NONE)
+		if ((wbc->nr_to_write <= 0 && wbc->sync_mode == WB_SYNC_NONE) ||
+		    ceph_wbc.err == -ERESTARTSYS)
 			ceph_wbc.done = true;
 
-release_folios:
 		doutc(cl, "folio_batch release on %d folios (%p)\n",
 		      (int)ceph_wbc.fbatch.nr,
 		      ceph_wbc.fbatch.nr ? ceph_wbc.fbatch.folios[0] : NULL);
 		folio_batch_release(&ceph_wbc.fbatch);
 	}
 
-	if (ceph_wbc.should_loop && !ceph_wbc.done) {
+	/*
+	 * The kept folios gathered are under writeback: send them before
+	 * waiting for this snap context's writes below.
+	 */
+	ceph_merge_batch_finish(inode, wbc, &ceph_wbc);
+
+	/*
+	 * Not after a pinned kept folio failed, though: it stays dirty in
+	 * its snap context, and writing it again would fail again.
+	 */
+	if (ceph_wbc.should_loop && !ceph_wbc.done && !ceph_wbc.pinned_err) {
 		/* more to do; loop back to beginning of file */
 		doutc(cl, "looping back to beginning of file\n");
 		/* OK even when start_index == 0 */
@@ -2247,10 +3545,16 @@ static int ceph_writepages_start(struct address_space *mapping,
 		mapping->writeback_index = ceph_wbc.index;
 
 dec_osd_stopping_blocker:
+	ceph_merge_batch_finish(inode, wbc, &ceph_wbc);
 	ceph_dec_osd_stopping_blocker(fsc->mdsc);
 
 out:
+	/* e.g. -ENOMEM: a WB_SYNC_ALL writeback is tried again then */
+	if (!rc)
+		rc = ceph_wbc.err;
 	ceph_put_snap_context(ceph_wbc.last_snapc);
+	if (held)
+		ceph_iput_from_writeback(held);
 	doutc(cl, "%llx.%llx dend - startone, rc = %d\n", ceph_vinop(inode),
 	      rc);
 
@@ -2321,9 +3625,42 @@ ceph_find_incompatible(struct folio *folio)
 		doutc(cl, " %llx.%llx folio %p snapc %p not current, but oldest\n",
 		      ceph_vinop(inode), folio, snapc);
 		if (folio_clear_dirty_for_io(folio)) {
+			struct ceph_snap_context *was = ceph_get_snap_context(snapc);
 			int r = write_folio_nounlock(folio, NULL);
-			if (r < 0)
+			bool now;
+
+			if (r < 0) {
+				ceph_put_snap_context(was);
 				return ERR_PTR(r);
+			}
+			/*
+			 * Dropped from the page cache, being stale (see
+			 * ceph_drop_kept_folio()): the caller has to
+			 * read the folio again before it is written to.
+			 */
+			if (folio->mapping != inode->i_mapping) {
+				ceph_put_snap_context(was);
+				return ERR_PTR(-EAGAIN);
+			}
+			/*
+			 * A pinned kept folio is dirty again once out: in the
+			 * snap context a folio dirtied now gets, see
+			 * ceph_kept_move_snapc(), and it is writeable.  If it
+			 * is still dirty in @snapc otherwise, do not try again
+			 * with the folio locked, which an unpin may need: the
+			 * caller waits for it unlocked.
+			 */
+			if (folio_test_dirty(folio) &&
+			    ceph_folio_snap_context(folio) == was) {
+				spin_lock(&ci->i_ceph_lock);
+				now = __ceph_dirtying_snapc(ci) == was;
+				spin_unlock(&ci->i_ceph_lock);
+				if (!now)
+					return was;
+				ceph_put_snap_context(was);
+				break;
+			}
+			ceph_put_snap_context(was);
 		}
 	}
 	return NULL;
@@ -2347,6 +3684,8 @@ static int __ceph_check_write_begin(struct file *file, struct folio **foliop)
 		folio_unlock(*foliop);
 		folio_put(*foliop);
 		*foliop = NULL;
+		if (snapc == ERR_PTR(-EAGAIN))
+			return 0;	/* grab it again */
 		if (IS_ERR(snapc))
 			return PTR_ERR(snapc);
 
@@ -2376,7 +3715,7 @@ static int ceph_writeback_partial_folio(struct folio *folio)
 	loff_t end = start + folio_size(folio) - 1;
 
 	folio_unlock(folio);
-	return filemap_write_and_wait_range(mapping, start, end);
+	return ceph_write_and_wait_range(mapping->host, start, end);
 }
 
 static int ceph_netfs_check_write_begin(struct file *file, uoff_t pos, unsigned int len,
@@ -2475,6 +3814,25 @@ static bool ceph_folio_write_leaves_gap(const struct folio *folio,
 	return start + len < dr->start || start > dr->end;
 }
 
+/*
+ * Would a write of [@pos, @pos + @len) into the kept @folio leave bytes
+ * between it and what write() put there before?  Those are noted as one
+ * range (ceph_kept_mark()), which would grow over them, and writeback
+ * would send them as changed: they may be stale here, other clients'
+ * data that this one never wrote.
+ */
+static bool ceph_kept_write_leaves_gap(const struct folio *folio,
+				       loff_t pos, size_t len)
+{
+	struct ceph_dirty_range *dr = __ceph_dirty_range(folio->private);
+	size_t start = offset_in_folio(folio, pos);
+
+	if (!folio_test_dirty(folio) || !dr || !dr->base ||
+	    dr->wstart >= dr->wend)
+		return false;
+	return start + len < dr->wstart || start > dr->wend;
+}
+
 /*
  * We are only allowed to write into/dirty the page if the page is
  * clean, or already dirty within the same snap context.
@@ -2510,20 +3868,22 @@ static int ceph_write_begin(const struct kiocb *iocb,
 		}
 		noread = r > 0;
 		folio = *foliop;
-		if (!lazy || !ceph_folio_write_leaves_gap(folio, pos, len))
+		if ((!lazy || !ceph_folio_write_leaves_gap(folio, pos, len)) &&
+		    !ceph_kept_write_leaves_gap(folio, pos, len))
 			break;
 
 		/*
-		 * A lazy I/O write apart from the folio's dirty range:
-		 * write the folio back first, so that its range never
-		 * spans bytes this client did not write.
+		 * A lazy I/O write apart from the folio's dirty range, or a
+		 * write apart from what write() put in a kept folio: write
+		 * the folio back first, so that its range never spans bytes
+		 * this client did not write.
 		 */
 		fpos = folio_pos(folio);
 		fend = fpos + folio_size(folio) - 1;
 		folio_unlock(folio);
 		folio_put(folio);
 		*foliop = NULL;
-		r = filemap_write_and_wait_range(mapping, fpos, fend);
+		r = ceph_write_and_wait_range(inode, fpos, fend);
 		if (r < 0) {
 			kfree(dr);
 			return r;
@@ -2590,7 +3950,8 @@ static int ceph_write_end(const struct kiocb *iocb,
 	 * next to the dirty range may still stop short of it: say nothing
 	 * was copied, and the write is retried (and checked) again.
 	 */
-	if (lazy && ceph_folio_write_leaves_gap(folio, pos, copied)) {
+	if ((lazy && ceph_folio_write_leaves_gap(folio, pos, copied)) ||
+	    ceph_kept_write_leaves_gap(folio, pos, copied)) {
 		copied = 0;
 		goto out;
 	}
@@ -2779,8 +4140,8 @@ static vm_fault_t ceph_filemap_fault(struct vm_fault *vmf)
 			 * Write it back and retry -- handing a folio that only
 			 * LAZYIO covers to a non-lazy vma is not an option.
 			 */
-			err = filemap_write_and_wait_range(mapping, off,
-							   off + PAGE_SIZE - 1);
+			err = ceph_write_and_wait_range(inode, off,
+							off + PAGE_SIZE - 1);
 			if (!err)
 				err = invalidate_inode_pages2_range(mapping,
 						vmf->pgoff, vmf->pgoff);
@@ -2890,6 +4251,7 @@ static vm_fault_t ceph_page_mkwrite(struct vm_fault *vmf)
 	loff_t size = i_size_read(inode);
 	size_t len;
 	int want, got, err;
+	bool keep_base;
 	sigset_t oldset;
 	vm_fault_t ret = VM_FAULT_SIGBUS;
 
@@ -2960,6 +4322,15 @@ static vm_fault_t ceph_page_mkwrite(struct vm_fault *vmf)
 		goto retry_caps;
 	}
 
+	/*
+	 * Neither Fb nor lazy I/O: other clients may write to the file
+	 * meanwhile, see ceph_folio_keep_base().  (Not for encrypted
+	 * files, which go out in whole crypto blocks, nor with fscache,
+	 * which caches what is written back.)
+	 */
+	keep_base = !(got & (CEPH_CAP_FILE_BUFFER | CEPH_CAP_FILE_LAZYIO)) &&
+		    !IS_ENCRYPTED(inode) && !ceph_is_cache_enabled(inode);
+
 	/* Update time before taking folio lock */
 	file_update_time(vma->vm_file);
 	inode_inc_iversion_raw(inode);
@@ -2977,17 +4348,33 @@ static vm_fault_t ceph_page_mkwrite(struct vm_fault *vmf)
 
 		snapc = ceph_find_incompatible(folio);
 		if (!snapc) {
+			bool was_dirty = folio_test_dirty(folio);
+
 			/* success.  we'll keep the folio locked. */
 			folio_mark_dirty(folio);
 			ceph_folio_dirty_whole(folio);
+			/*
+			 * Not of a folio pinned already (GUP): what was
+			 * stored through the pin since it was cleaned is
+			 * in it, and would be taken for unchanged.
+			 */
+			if (!was_dirty && keep_base &&
+			    !folio_maybe_dma_pinned(folio))
+				ceph_folio_keep_base(folio);
 			ret = VM_FAULT_LOCKED;
 			break;
 		}
 
 		folio_unlock(folio);
 
+		if (snapc == ERR_PTR(-EAGAIN)) {
+			/* dropped: fault the current data in again */
+			ret = VM_FAULT_NOPAGE;
+			break;
+		}
 		if (IS_ERR(snapc)) {
-			ret = VM_FAULT_SIGBUS;
+			/* -ENOMEM from ceph_write_kept(): not a SIGBUS */
+			ret = vmf_error(PTR_ERR(snapc));
 			break;
 		}
 
diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index 83d98c6d27d5..9e6a64a3dcb3 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -2701,7 +2701,7 @@ int ceph_fsync(struct file *file, loff_t start, loff_t end, int datasync)
 	doutc(cl, "%p %llx.%llx%s\n", inode, ceph_vinop(inode),
 	      datasync ? " datasync" : "");
 
-	ret = file_write_and_wait_range(file, start, end);
+	ret = ceph_file_write_and_wait_range(file, start, end);
 	if (datasync)
 		goto out;
 
diff --git a/fs/ceph/file.c b/fs/ceph/file.c
index b3e6da844762..3191c236688b 100644
--- a/fs/ceph/file.c
+++ b/fs/ceph/file.c
@@ -1100,8 +1100,7 @@ ssize_t __ceph_sync_read(struct inode *inode, loff_t *ki_pos,
 	 * but it will at least behave sensibly when they are
 	 * in sequence.
 	 */
-	ret = filemap_write_and_wait_range(inode->i_mapping,
-					   off, off + len - 1);
+	ret = ceph_write_and_wait_range(inode, off, off + len - 1);
 	if (ret < 0)
 		return ret;
 
@@ -1800,8 +1799,7 @@ ceph_sync_write(struct kiocb *iocb, struct iov_iter *from, loff_t pos,
 	doutc(cl, "on file %p %lld~%u snapc %p seq %lld\n", file, pos,
 	      (unsigned)count, snapc, snapc->seq);
 
-	ret = filemap_write_and_wait_range(inode->i_mapping,
-					   pos, pos + count - 1);
+	ret = ceph_write_and_wait_range(inode, pos, pos + count - 1);
 	if (ret < 0)
 		return ret;
 
@@ -2709,6 +2707,7 @@ static inline void ceph_zero_partial_page(struct inode *inode,
 
 	folio_wait_writeback(folio);
 	folio_zero_range(folio, offset_in_folio(folio, offset), size);
+	ceph_folio_zero_kept(folio, offset_in_folio(folio, offset), size);
 	folio_unlock(folio);
 	folio_put(folio);
 }
@@ -3201,12 +3200,14 @@ static ssize_t __ceph_copy_file_range(struct file *src_file, loff_t src_off,
 		return -ENOMEM;
 
 	/* Start by sync'ing the source and destination files */
-	ret = file_write_and_wait_range(src_file, src_off, (src_off + len));
+	ret = ceph_file_write_and_wait_range(src_file, src_off,
+					     src_off + len);
 	if (ret < 0) {
 		doutc(cl, "failed to write src file (%zd)\n", ret);
 		goto out;
 	}
-	ret = file_write_and_wait_range(dst_file, dst_off, (dst_off + len));
+	ret = ceph_file_write_and_wait_range(dst_file, dst_off,
+					     dst_off + len);
 	if (ret < 0) {
 		doutc(cl, "failed to write dst file (%zd)\n", ret);
 		goto out;
diff --git a/fs/ceph/inode.c b/fs/ceph/inode.c
index ab5d556dc3f8..26528fdad99e 100644
--- a/fs/ceph/inode.c
+++ b/fs/ceph/inode.c
@@ -682,6 +682,9 @@ struct inode *ceph_alloc_inode(struct super_block *sb)
 	INIT_LIST_HEAD(&ci->i_cap_flush_list);
 	init_waitqueue_head(&ci->i_cap_wq);
 	ci->i_hold_caps_max = 0;
+	ci->i_kept_conflict = jiffies - 2 * HZ;
+	atomic_set(&ci->i_kept_wb, 0);
+	atomic_set(&ci->i_kept_retry, 0);
 	INIT_LIST_HEAD(&ci->i_cap_delay_list);
 	INIT_LIST_HEAD(&ci->i_cap_snaps);
 	ci->i_head_snapc = NULL;
@@ -2444,8 +2447,7 @@ void __ceph_do_pending_vmtruncate(struct inode *inode)
 		spin_unlock(&ci->i_ceph_lock);
 		doutc(cl, "%p %llx.%llx flushing snaps first\n", inode,
 		      ceph_vinop(inode));
-		filemap_write_and_wait_range(&inode->i_data, 0,
-					     inode->i_sb->s_maxbytes);
+		ceph_write_and_wait_range(inode, 0, inode->i_sb->s_maxbytes);
 		goto retry;
 	}
 
@@ -2591,8 +2593,7 @@ static int fill_fscrypt_truncate(struct inode *inode,
 	if (issued & (CEPH_CAP_FILE_BUFFER)) {
 		loff_t lend = orig_pos + CEPH_FSCRYPT_BLOCK_SIZE - 1;
 
-		ret = filemap_write_and_wait_range(inode->i_mapping,
-						   orig_pos, lend);
+		ret = ceph_write_and_wait_range(inode, orig_pos, lend);
 		if (ret < 0)
 			goto out;
 	}
diff --git a/fs/ceph/io.c b/fs/ceph/io.c
index 2d10f49c93a9..eaab0bf31094 100644
--- a/fs/ceph/io.c
+++ b/fs/ceph/io.c
@@ -148,7 +148,7 @@ static void ceph_block_buffered(struct ceph_inode_info *ci, struct inode *inode)
 
 	if (!is_odirect) {
 		/* FIXME: unmap_mapping_range? */
-		filemap_write_and_wait(inode->i_mapping);
+		ceph_write_and_wait_range(inode, 0, LLONG_MAX);
 	}
 }
 
diff --git a/fs/ceph/super.h b/fs/ceph/super.h
index ea6f0af6c86b..c58f7165763b 100644
--- a/fs/ceph/super.h
+++ b/fs/ceph/super.h
@@ -478,6 +478,9 @@ struct ceph_inode_info {
 	struct list_head i_cap_flush_list;
 	wait_queue_head_t i_cap_wq;      /* threads waiting on a capability */
 	unsigned long i_hold_caps_max; /* jiffies */
+	unsigned long i_kept_conflict; /* jiffies, see ceph_write_kept() */
+	atomic_t i_kept_wb;	/* kept folios under writeback */
+	atomic_t i_kept_retry;	/* kept folios dirtied again for a retry */
 	struct list_head i_cap_delay_list;  /* for delayed cap release to mds */
 	struct list_head i_cap_snaps;   /* snapped state pending flush to mds */
 	struct ceph_snap_context *i_head_snapc;  /* set if wr_buffer_head > 0 or
@@ -1469,6 +1472,10 @@ int ceph_mmap_prepare(struct vm_area_desc *desc);
 extern int ceph_pool_perm_check(struct inode *inode, int need);
 extern void ceph_pool_perm_destroy(struct ceph_mds_client* mdsc);
 int ceph_purge_inode_cap(struct inode *inode, struct ceph_cap *cap, bool *invalidate);
+void ceph_folio_zero_kept(struct folio *folio, size_t off, size_t len);
+int ceph_write_and_wait_range(struct inode *inode, loff_t start, loff_t end);
+int ceph_file_write_and_wait_range(struct file *file, loff_t start,
+				   loff_t end);
 
 #ifdef CONFIG_CEPH_FS_INLINE_DATA
 extern int ceph_uninline_data(struct file *file);

-- 
2.53.0

