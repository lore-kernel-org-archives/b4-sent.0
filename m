From: Christopher Lusk <clusk@northecho.dev>
Date: Thu, 17 Dec 2026 08:34:56 -0500
Subject: [PATCH v6 2/4] iomap: add IOMAP_KILLABLE
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-b4-ext4-eintr-v6-2-f54730d2cbb5@northecho.dev>
References: <20261217-b4-ext4-eintr-v6-0-f54730d2cbb5@northecho.dev>
In-Reply-To: <20261217-b4-ext4-eintr-v6-0-f54730d2cbb5@northecho.dev>
To: Christian Brauner <brauner@kernel.org>, Theodore Ts'o <tytso@mit.edu>, 
 Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Konstantin Komarov <almaz.alexandrovich@paragon-software.com>
Cc: Christoph Hellwig <hch@infradead.org>, Michal Hocko <mhocko@suse.com>, 
 Andreas Dilger <adilger.kernel@dilger.ca>, 
 Baokun Li <libaokun@linux.alibaba.com>, Jan Kara <jack@suse.cz>, 
 Ojaswin Mujoo <ojaswin@linux.ibm.com>, 
 "Ritesh Harjani (IBM)" <ritesh.list@gmail.com>, 
 Zhang Yi <yi.zhang@huawei.com>, Carlos Maiolino <cem@kernel.org>, 
 Andreas Gruenbacher <agruenba@redhat.com>, 
 Sungjong Seo <sj1557.seo@samsung.com>, Yuezhang Mo <yuezhang.mo@sony.com>, 
 Zhan Xusheng <zhanxusheng1024@gmail.com>, Jonathan Corbet <corbet@lwn.net>, 
 linux-ext4@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-fsdevel@vger.kernel.org, linux-mm@kvack.org, 
 linux-doc@vger.kernel.org, gfs2@lists.linux.dev, ntfs3@lists.linux.dev, 
 ntfs@lists.linux.dev, exfat@lists.linux.dev, 
 Christopher Lusk <clusk@northecho.dev>, Christoph Hellwig <hch@lst.de>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797514504; l=5352;
 i=clusk@northecho.dev; s=20261128; h=from:subject:message-id;
 bh=If2N7blk+llp5dPC5yYX3SYz0Uby88jSgTEiv7U4/ns=;
 b=kVRtkW4I5pwQW/4rF29J9mtzPbAtTctr0Q+5PGlaL8J1NOUVg5OPo2xngEG1LaIz+Uo/LwgCQ
 LHw1hHh3wFMAl3+j3oXF4xWaZSlndG9+UtXTj7MRn6x0zmn9069EDOM
X-Developer-Key: i=clusk@northecho.dev; a=ed25519;
 pk=ZM3GLuxrIQN40dt+s1cLwHjpuFeiMfiEYnQ/qyYhVGo=
X-Endpoint-Received: by B4 Relay for clusk@northecho.dev/20261128 with auth_id=1681
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add an iter flag for operations that stop when a fatal signal is
pending. Set it for buffered writes and unshares, and let callers of
iomap_zero_range() pass it.

No change in behaviour yet: iomap_write_begin() still stops all three
for a fatal signal.

Suggested-by: Christoph Hellwig <hch@infradead.org>
Signed-off-by: Christopher Lusk <clusk@northecho.dev>
Reviewed-by: Christoph Hellwig <hch@lst.de>
---
 Documentation/filesystems/iomap/design.rst     |  6 ++++++
 Documentation/filesystems/iomap/operations.rst | 10 +++++-----
 fs/iomap/buffered-io.c                         |  6 +++---
 fs/iomap/trace.h                               |  3 ++-
 include/linux/iomap.h                          |  1 +
 5 files changed, 17 insertions(+), 9 deletions(-)

diff --git a/Documentation/filesystems/iomap/design.rst b/Documentation/filesystems/iomap/design.rst
index 508e63ce205c..d720d6f74288 100644
--- a/Documentation/filesystems/iomap/design.rst
+++ b/Documentation/filesystems/iomap/design.rst
@@ -440,6 +440,12 @@ operations:
    after the I/O completes, if it isn't already being used by another
    thread.
 
+ * ``IOMAP_KILLABLE`` is set when a buffered operation may stop with
+   ``-EINTR`` if a fatal signal is pending.
+   ``iomap_file_buffered_write`` and ``iomap_file_unshare`` always set
+   it.
+   Zeroing sets it only if the caller passes it to ``iomap_zero_range``.
+
 If it is necessary to read existing file contents from a `different
 <https://lore.kernel.org/all/20191008071527.29304-9-hch@lst.de/>`_
 device or address range on a device, the filesystem should return that
diff --git a/Documentation/filesystems/iomap/operations.rst b/Documentation/filesystems/iomap/operations.rst
index a5784dee0850..b46c82fc70c2 100644
--- a/Documentation/filesystems/iomap/operations.rst
+++ b/Documentation/filesystems/iomap/operations.rst
@@ -236,8 +236,8 @@ Buffered Writes
 
 The ``iomap_file_buffered_write`` function writes an ``iocb`` to the
 pagecache.
-``IOMAP_WRITE`` or ``IOMAP_WRITE`` | ``IOMAP_NOWAIT`` will be passed as
-the ``flags`` argument to ``begin``.
+``IOMAP_WRITE | IOMAP_KILLABLE`` or ``IOMAP_WRITE | IOMAP_KILLABLE |
+IOMAP_NOWAIT`` will be passed as the ``flags`` argument to ``begin``.
 Callers commonly take ``i_rwsem`` in either shared or exclusive mode
 before calling this function.
 
@@ -280,7 +280,7 @@ Filesystems can call ``iomap_zero_range`` to perform zeroing of the
 pagecache for non-truncation file operations that are not aligned to
 the fsblock size.
 ``IOMAP_ZERO`` will be passed as the ``flags`` argument to
-``begin``.
+``begin``, with ``IOMAP_KILLABLE`` if the caller passes it.
 Callers typically hold ``i_rwsem`` and ``invalidate_lock`` in exclusive
 mode before calling this function.
 
@@ -290,8 +290,8 @@ Unsharing Reflinked File Data
 Filesystems can call ``iomap_file_unshare`` to force a file sharing
 storage with another file to preemptively copy the shared data to newly
 allocate storage.
-``IOMAP_WRITE | IOMAP_UNSHARE`` will be passed as the ``flags`` argument
-to ``begin``.
+``IOMAP_WRITE | IOMAP_UNSHARE | IOMAP_KILLABLE`` will be passed as the
+``flags`` argument to ``begin``.
 Callers typically hold ``i_rwsem`` and ``invalidate_lock`` in exclusive
 mode before calling this function.
 
diff --git a/fs/iomap/buffered-io.c b/fs/iomap/buffered-io.c
index 06d64417b18c..c736777d7ce2 100644
--- a/fs/iomap/buffered-io.c
+++ b/fs/iomap/buffered-io.c
@@ -1300,7 +1300,7 @@ iomap_file_buffered_write(struct kiocb *iocb, struct iov_iter *i,
 		.inode		= iocb->ki_filp->f_mapping->host,
 		.pos		= iocb->ki_pos,
 		.len		= iov_iter_count(i),
-		.flags		= IOMAP_WRITE,
+		.flags		= IOMAP_WRITE | IOMAP_KILLABLE,
 		.private	= private,
 	};
 	ssize_t ret;
@@ -1647,7 +1647,7 @@ iomap_file_unshare(struct inode *inode, loff_t pos, loff_t len,
 	struct iomap_iter iter = {
 		.inode		= inode,
 		.pos		= pos,
-		.flags		= IOMAP_WRITE | IOMAP_UNSHARE,
+		.flags		= IOMAP_WRITE | IOMAP_UNSHARE | IOMAP_KILLABLE,
 	};
 	loff_t size = i_size_read(inode);
 	int ret;
@@ -1786,7 +1786,7 @@ iomap_zero_range(struct inode *inode, loff_t pos, loff_t len, bool *did_zero,
 	int ret;
 	bool range_dirty;
 
-	if (WARN_ON_ONCE(flags))
+	if (WARN_ON_ONCE(flags & ~IOMAP_KILLABLE))
 		return -EINVAL;
 
 	folio_batch_init(&fbatch);
diff --git a/fs/iomap/trace.h b/fs/iomap/trace.h
index d36a77b854aa..9b7f8a8255bb 100644
--- a/fs/iomap/trace.h
+++ b/fs/iomap/trace.h
@@ -104,7 +104,8 @@ DEFINE_RANGE_EVENT(iomap_zero_iter);
 	{ IOMAP_UNSHARE,	"UNSHARE" }, \
 	{ IOMAP_DAX,		"DAX" }, \
 	{ IOMAP_ATOMIC,		"ATOMIC" }, \
-	{ IOMAP_DONTCACHE,	"DONTCACHE" }
+	{ IOMAP_DONTCACHE,	"DONTCACHE" }, \
+	{ IOMAP_KILLABLE,	"KILLABLE" }
 
 #define IOMAP_F_FLAGS_STRINGS \
 	{ IOMAP_F_NEW,		"NEW" }, \
diff --git a/include/linux/iomap.h b/include/linux/iomap.h
index 6d1146890911..bea9cfd54b3a 100644
--- a/include/linux/iomap.h
+++ b/include/linux/iomap.h
@@ -212,6 +212,7 @@ struct iomap_write_ops {
 #endif /* CONFIG_FS_DAX */
 #define IOMAP_ATOMIC		(1 << 9) /* torn-write protection */
 #define IOMAP_DONTCACHE		(1 << 10)
+#define IOMAP_KILLABLE		(1 << 11) /* stop for a fatal signal */
 
 /*
  * Return the existing mapping at pos, or reserve space starting at pos for up

-- 
2.56.1

