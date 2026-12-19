From: Xiubo Li <xiubo.li@clyso.com>
Date: Sat, 19 Dec 2026 08:53:56 +0100
Subject: [PATCH 1/4] ceph: don't lose the writeback error in fsync()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-ceph-writeback-fixes-v1-1-8acecdbadf26@clyso.com>
References: <20261219-ceph-writeback-fixes-v1-0-8acecdbadf26@clyso.com>
In-Reply-To: <20261219-ceph-writeback-fixes-v1-0-8acecdbadf26@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797666847; l=3346;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=LD4S+PbcnQjJePm6JidomLLNlPjecdAZv/hWyOwcbjo=;
 b=enA4KK6KxVQkahwr706OWEAVssFlIJUmFqkYw67Suv2K0Lc0XLZPluVYSEf9zipnCcCVr/W6K
 UPvrm3qLXQTD+YeiySR4iZYMw4YUioJvv2Om5906xgQFxVYrssQC1tM
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

file_write_and_wait_range() reports a writeback error and advances the
file's errseq cursor past it.  ceph_fsync() then stores the result of
ceph_wait_on_async_create() over it, so unless fsync() was asked for
datasync, a failed writeback is reported as success: the error has
been consumed and the file_check_and_advance_wb_err() at the end finds
nothing.

The same happens later in the function: a signal in the wait for the
cap flush stores -ERESTARTSYS over the writeback error, and the
restarted fsync() returns 0.

Report a writeback error over any other error: the one of
file_write_and_wait_range() if there is one, otherwise the one that
file_check_and_advance_wb_err() finds at the end, which may come from
a writeback that failed while fsync() waited.

Tested on a vstart cluster (testing on a KASAN kernel, this patch on
KASAN and release kernels): write a page into each of two files, set a
quota of 1 byte on the data pool, mount option abort_on_full so the
writeback fails with -ENOSPC:

                   fsync()   fdatasync()   signal 1   signal 2
  testing          0         -ENOSPC       0          -ENOSPC
  with this patch  -ENOSPC   -ENOSPC       -ENOSPC    -ENOSPC

signal 1 and 2: fsync() of a chmod()ed file waits for the cap flush,
the MDS being stopped, and gets a signal there; the MDS is resumed and
fsync() restarted.  In 1 the file is dirty, in 2 it is clean and is
written to through another fd while fsync() waits, and that writeback
fails before the signal.

Fixes: f4b97866223b ("ceph: track and report error of async metadata operation")
Fixes: 891f3f5a6a06 ("ceph: add infrastructure for waiting for async create to complete")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c | 20 ++++++++++++++------
 1 file changed, 14 insertions(+), 6 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index 83d98c6d27d5..08c885419e42 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -2695,19 +2695,27 @@ int ceph_fsync(struct file *file, loff_t start, loff_t end, int datasync)
 	struct ceph_inode_info *ci = ceph_inode(inode);
 	struct ceph_client *cl = ceph_inode_to_client(inode);
 	u64 flush_tid;
-	int ret, err;
+	int ret, err, wb_err;
 	int dirty;
 
 	doutc(cl, "%p %llx.%llx%s\n", inode, ceph_vinop(inode),
 	      datasync ? " datasync" : "");
 
-	ret = file_write_and_wait_range(file, start, end);
+	/*
+	 * A writeback error is consumed when it is returned: report it
+	 * over any other error, or a restart after a signal returns 0.
+	 */
+	wb_err = file_write_and_wait_range(file, start, end);
+	ret = wb_err;
 	if (datasync)
 		goto out;
 
-	ret = ceph_wait_on_async_create(inode);
-	if (ret)
+	err = ceph_wait_on_async_create(inode);
+	if (err) {
+		if (!ret)
+			ret = err;
 		goto out;
+	}
 
 	dirty = try_flush_caps(inode, &flush_tid);
 	doutc(cl, "dirty caps are %s\n", ceph_cap_string(dirty));
@@ -2724,11 +2732,11 @@ int ceph_fsync(struct file *file, loff_t start, loff_t end, int datasync)
 					caps_are_flushed(inode, flush_tid));
 	}
 
-	if (err < 0)
+	if (err < 0 && !ret)
 		ret = err;
 
 	err = file_check_and_advance_wb_err(file);
-	if (err < 0)
+	if (err < 0 && !wb_err)
 		ret = err;
 out:
 	doutc(cl, "%p %llx.%llx%s result=%d\n", inode, ceph_vinop(inode),

-- 
2.53.0

