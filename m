From: Samridh <samridh@modal.com>
Date: Sun, 13 Dec 2026 22:57:36 -0500
Subject: [PATCH] fuse: advance the file position of async direct I/O
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-samridh-fuse-async-dio-pos-v1-1-290d1ea29082@modal.com>
X-B4-Tracking: v=1; b=H4sIADBpH2sC/yXMwQqDMAwA0F+RnA2YKrL5K+Kha9OZwVpp5piI/
 263Hd/l7aCchRWGaofMb1FJsYDqCtxs451RfDGYxvRkqEW1zyx+xrAqo9UtOvSScEmKPVFjLlf
 bBRegBEvmIJ9fPk5/63p7sHt9RziOE92uYYV+AAAA
X-Change-ID: 20261213-samridh-fuse-async-dio-pos-6110289a4fcf
To: Miklos Szeredi <miklos@szeredi.hu>
Cc: fuse-devel@lists.linux.dev, linux-fsdevel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Hang Zhengyang <hang.zhengyang1010@gmail.com>, 
 Jens Axboe <axboe@kernel.dk>, io-uring@vger.kernel.org, 
 stable@vger.kernel.org, Samridh <samridh@modal.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797220669; l=3755;
 i=samridh@modal.com; s=20261208; h=from:subject:message-id;
 bh=0Plj/gQtCEuIqQQz5I68KF5p4Iv7BFDMqUmBF501g0Y=;
 b=reQrQ2Oej4Pz6UpHSQb7soAKHOmt1hhbgfAgHPlr/4OpmMujaw6i6RL1kTVAgT6LVcQIy5Eb3
 9PVErzJnKtCC+vC9uRyQv/fGvBmwuoip/XSwj0/y0wmcPNSxSdFSTYO
X-Developer-Key: i=samridh@modal.com; a=ed25519;
 pk=I3ItLRmIPxYynrapgTe5NRG+jJC28D50c6S+4At2r4I=
X-Endpoint-Received: by B4 Relay for samridh@modal.com/20261208 with auth_id=1789
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

fuse_direct_read_iter() and fuse_direct_write_iter() don't advance
iocb->ki_pos for an async kiocb. fuse_aio_complete() also calls
->ki_complete() without updating it. The block layer and iomap advance
ki_pos before completing a request.

io_uring reads and writes at offset -1 take the new file position from
ki_pos. On virtiofs with cache=never, two 4 KiB io_uring writes at the
end of a 64 KiB file leave it at 68 KiB instead of 72 KiB. The second
write lands on top of the first.

Advance ki_pos by the number of bytes transferred in both paths.

I wrote this patch with help from an AI coding assistant (Claude Code),
then reviewed and tested it.

Fixes: bcba24ccdc82 ("fuse: enable asynchronous processing direct IO")
Fixes: 23c94e1cdcbf ("fuse: Switch to using async direct IO for FOPEN_DIRECT_IO")
Cc: stable@vger.kernel.org
Signed-off-by: Samridh <samridh@modal.com>
---
Hang Zhengyang's patch [1] fixes the io_uring side. Each patch applies
without the other. This one alone fixes extending writes and the
async_dio=0 path. Queued requests also need [1].

I tested with a program that compares io_uring reads and writes at
offset -1 with read(2) and write(2). On a libfuse passthrough with
direct_io, 30 of 34 cases fail on mainline. With this patch alone none
fail when async_dio is off and 22 fail when it is on. With this patch
and [1] none fail, and the same holds on virtiofs.

[1] https://lore.kernel.org/io-uring/20261206093438.2059689-1-hang.zhengyang1010@gmail.com/
---
 fs/fuse/file.c | 19 +++++++++++++++++--
 1 file changed, 17 insertions(+), 2 deletions(-)

diff --git a/fs/fuse/file.c b/fs/fuse/file.c
index c64b2a8b5e04..7d55413b8bca 100644
--- a/fs/fuse/file.c
+++ b/fs/fuse/file.c
@@ -659,6 +659,17 @@ static ssize_t fuse_get_res_by_io(struct fuse_io_priv *io)
 	return io->bytes < 0 ? io->size : io->bytes;
 }
 
+/*
+ * The submitter doesn't advance ki_pos for a queued request, so do it here,
+ * like the other direct I/O implementations do before ->ki_complete().
+ */
+static void fuse_aio_ki_complete(struct fuse_io_priv *io, ssize_t res)
+{
+	if (res > 0)
+		io->iocb->ki_pos = io->offset + res;
+	io->iocb->ki_complete(io->iocb, res);
+}
+
 static void fuse_aio_invalidate_worker(struct work_struct *work)
 {
 	struct fuse_io_priv *io = container_of(work, struct fuse_io_priv, work);
@@ -668,7 +679,7 @@ static void fuse_aio_invalidate_worker(struct work_struct *work)
 	pgoff_t end = (io->offset + res - 1) >> PAGE_SHIFT;
 
 	invalidate_inode_pages2_range(mapping, start, end);
-	io->iocb->ki_complete(io->iocb, res);
+	fuse_aio_ki_complete(io, res);
 	kref_put(&io->refcnt, fuse_io_release);
 }
 
@@ -728,7 +739,7 @@ static void fuse_aio_complete(struct fuse_io_priv *io, int err, ssize_t pos)
 			return;
 		}
 
-		io->iocb->ki_complete(io->iocb, res);
+		fuse_aio_ki_complete(io, res);
 	}
 
 	kref_put(&io->refcnt, fuse_io_release);
@@ -1834,6 +1845,8 @@ static ssize_t fuse_direct_read_iter(struct kiocb *iocb, struct iov_iter *to)
 
 	if (!is_sync_kiocb(iocb)) {
 		res = __fuse_direct_IO(iocb, to, true);
+		if (res > 0)
+			iocb->ki_pos += res;
 	} else {
 		struct fuse_io_priv io = FUSE_IO_PRIV_SYNC(iocb);
 
@@ -1858,6 +1871,8 @@ static ssize_t fuse_direct_write_iter(struct kiocb *iocb, struct iov_iter *from)
 		task_io_account_write(res);
 		if (!is_sync_kiocb(iocb)) {
 			res = __fuse_direct_IO(iocb, from, exclusive);
+			if (res > 0)
+				iocb->ki_pos = pos + res;
 		} else {
 			struct fuse_io_priv io = FUSE_IO_PRIV_SYNC(iocb);
 

---
base-commit: a316cba8eb36442d3a7a9d077cae2ff0d23d5942
change-id: 20261213-samridh-fuse-async-dio-pos-6110289a4fcf

Best regards,
--  
Samridh <samridh@modal.com>

