From: Dickson Wu <dickson.wu@certik.com>
Date: Fri, 11 Dec 2026 18:03:57 +0000
Subject: [PATCH 6.18.y] btrfs: don't stash io_uring encoded data across
 -EAGAIN
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-btrfs-uring-618-v1-1-404ea099ed78@certik.com>
X-B4-Tracking: v=1; b=H4sIAAw7HGsC/12NzQrCMBCEX6Xs2a0mlhB8FekhP9s2IolkU1FK3
 91Ebx7nY+abDZhyIIZLt0GmZ+CQYg3i0IFbTJwJg68Z5EkqIYVAW/LEuOYQZ1RC43lSg5aDdd5
 ZqKtHpim8vsYrqF7o/g3jj/Nqb+RK07WmNUxos4luaYgp+pLSHRs//t3Avn8AwirI6KsAAAA=
X-Change-ID: 20261211-btrfs-uring-618-3f64824bcdcb
To: stable@vger.kernel.org
Cc: Yang Xiuwei <yangxiuwei@kylinos.cn>, David Sterba <dsterba@suse.com>, 
 linux-btrfs@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797012236; l=3264;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=qljiquI2WJ1F7IVe9gK773Xq7EmJPQ4vU0OLQfnOy0Q=;
 b=phzPcIPNSA4VcwzrAhOyX70ntBDW8YhuFwu9w9LElEHx5Z85BpHlK7DwsJeeOBwFhdmpbjZpj
 tOU8JND5dyrC6QCPQOyX5rpRgx50yaV4QhWDEfZxXAK3U4bG2evwp/j
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Yang Xiuwei <yangxiuwei@kylinos.cn>

commit 51562a8cb11628d3a5e105b4c347ec5473e5745f upstream.

Returning -EAGAIN while leaving btrfs_uring_encoded_data in the cmd PDU
leaks if the request is cancelled or the ring exits before reissue.
io_uring does not free driver PDU allocations on cleanup.

Write: io_queue_sqe() always issues with IO_URING_F_NONBLOCK first, so
return -EAGAIN before allocating and free data on every exit.

Read: free on nowait -EAGAIN too; only -EIOCBQUEUED keeps the allocation
for btrfs_uring_read_finished().

Fixes: 34310c442e17 ("btrfs: add io_uring command for encoded reads (ENCODED_READ ioctl)")
Fixes: e32dcdb0af9f ("btrfs: add io_uring interface for encoded writes")
Signed-off-by: Yang Xiuwei <yangxiuwei@kylinos.cn>
Reviewed-by: David Sterba <dsterba@suse.com>
Signed-off-by: David Sterba <dsterba@suse.com>
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Clean cherry pick.

Tested on v6.18.67: x86_64 allmodconfig W=1 build of fs/btrfs/ioctl.o,
base vs patched, no new warnings. Both kernels boot under QEMU/KVM and
pass the built-in btrfs sanity tests. The io_uring encoded read/write
-EAGAIN reissue path was checked in the source, not exercised.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 fs/btrfs/ioctl.c | 20 +++++++++++---------
 1 file changed, 11 insertions(+), 9 deletions(-)

diff --git a/fs/btrfs/ioctl.c b/fs/btrfs/ioctl.c
index 46dbac91b557..888d22b7ad36 100644
--- a/fs/btrfs/ioctl.c
+++ b/fs/btrfs/ioctl.c
@@ -4910,7 +4910,7 @@ static int btrfs_uring_encoded_read(struct io_uring_cmd *cmd, unsigned int issue
 	ret = btrfs_encoded_read(&kiocb, &data->iter, &data->args, &cached_state,
 				 &disk_bytenr, &disk_io_size);
 	if (ret == -EAGAIN)
-		goto out_acct;
+		goto out_free;
 	if (ret < 0 && ret != -EIOCBQUEUED)
 		goto out_free;
 
@@ -4952,8 +4952,10 @@ static int btrfs_uring_encoded_read(struct io_uring_cmd *cmd, unsigned int issue
 		add_rchar(current, ret);
 	inc_syscr(current);
 
-	if (ret != -EIOCBQUEUED && ret != -EAGAIN)
+	if (ret != -EIOCBQUEUED) {
 		kfree(data);
+		bc->data = NULL;
+	}
 
 	return ret;
 }
@@ -4988,6 +4990,11 @@ static int btrfs_uring_encoded_write(struct io_uring_cmd *cmd, unsigned int issu
 		goto out_acct;
 	}
 
+	if (issue_flags & IO_URING_F_NONBLOCK) {
+		ret = -EAGAIN;
+		goto out_acct;
+	}
+
 	if (!data) {
 		data = kzalloc(sizeof(*data), GFP_NOFS);
 		if (!data) {
@@ -5056,11 +5063,6 @@ static int btrfs_uring_encoded_write(struct io_uring_cmd *cmd, unsigned int issu
 		}
 	}
 
-	if (issue_flags & IO_URING_F_NONBLOCK) {
-		ret = -EAGAIN;
-		goto out_acct;
-	}
-
 	pos = data->args.offset;
 	ret = rw_verify_area(WRITE, file, &pos, data->args.len);
 	if (ret < 0)
@@ -5086,8 +5088,8 @@ static int btrfs_uring_encoded_write(struct io_uring_cmd *cmd, unsigned int issu
 		add_wchar(current, ret);
 	inc_syscw(current);
 
-	if (ret != -EAGAIN)
-		kfree(data);
+	kfree(data);
+	bc->data = NULL;
 	return ret;
 }
 

---
base-commit: 18432203ad73e7a43af5a25973d8c8f0746a8121
change-id: 20261211-btrfs-uring-618-3f64824bcdcb

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

