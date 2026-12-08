From: Bernd Schubert <bernd@bsbernd.com>
Date: Tue, 08 Dec 2026 01:26:32 +0100
Subject: [PATCH 1/9] fuse: ignore max_background updates on an aborted
 connection
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-fuse-fixes-for-7-5-v1-1-eb4f38af7c76@bsbernd.com>
References: <20261208-fuse-fixes-for-7-5-v1-0-eb4f38af7c76@bsbernd.com>
In-Reply-To: <20261208-fuse-fixes-for-7-5-v1-0-eb4f38af7c76@bsbernd.com>
To: fuse-devel@lists.linux.dev, Miklos Szeredi <miklos@szeredi.hu>, 
 Bernd Schubert <bschubert@ddn.com>, Luis Henriques <luis@igalia.com>, 
 Shuah Khan <shuah@kernel.org>, Christian Brauner <brauner@kernel.org>
Cc: Miklos Szeredi <mszeredi@redhat.com>, 
 Joanne Koong <joannelkoong@gmail.com>, 
 Pavel Begunkov <asml.silence@gmail.com>, linux-kselftest@vger.kernel.org, 
 Bernd Schubert <bernd@bsbernd.com>, Lee Seong Hyeon <ihopenre@gmail.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.17-dev-f0275
X-Developer-Signature: v=1; a=openpgp-sha256; l=2303; i=bernd@bsbernd.com;
 h=from:subject:message-id; bh=oumduAGgE4njGDFbGqzgtYDHhau0Sz8Ic75xjegpBCA=;
 b=kA0DAAgWMvNp7peNQvwByyZiAGsXTsegdbyvjSfqF7z5W+qCs5DWiLuzNtShjhO2hJLoSVdf2
 oh1BAAWCAAdFiEEihi8PZT+Dh0m9a/XMvNp7peNQvwFAmsXTscACgkQMvNp7peNQvxPPQD/bPlE
 GmTJXWbV5F30uPMLKmk7+FstmlowOf8WO+shIh4A/03ZvZ4S2ECplNyFal/nb47toP3aaQbeu55
 0ZczknjoK
X-Developer-Key: i=bernd@bsbernd.com; a=openpgp;
 fpr=8A18BC3D94FE0E1D26F5AFD732F369EE978D42FC
X-Endpoint-Received: by B4 Relay for bernd@bsbernd.com/default with auth_id=772
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Lee Seong Hyeon <ihopenre@gmail.com>

fuse_chan_abort() raises fch->max_background to UINT_MAX under bg_lock so
that every queued background request gets flushed and ended. With
fuse-over-io-uring the per-queue background lists are flushed later, from
fuse_uring_abort_end_requests(), after bg_lock has been dropped.

A write to the fusectl max_background file in between lowers the limit
again. fuse_uring_flush_bg() then stops early, and the requests that stay
on queue->fuse_req_bg_queue are never ended:

  WARNING: fs/fuse/dev_uring.c:208 at fuse_uring_abort_end_requests+0x32d/0x450
   fuse_chan_abort+0x9d7/0xdc0
   fuse_conn_abort_write+0x11e/0x180
   vfs_write+0x1d3/0xd10

They keep fch->num_waiting above zero, so unmount blocks forever in
fuse_chan_wait_aborted() with s_umount held, and sync() blocks behind it:

  task:init state:D
   fuse_chan_wait_aborted+0x1f6/0x3a0
   fuse_conn_destroy+0xbc/0x250
   fuse_kill_sb_anon+0x1e8/0x320
   deactivate_locked_super+0x9f/0x120
   cleanup_mnt+0x9a/0x130

  task:init state:D
   super_lock+0x1d4/0x270
   __iterate_supers+0x2c9/0x370
   ksys_sync+0x82/0xf0

The abort clears fch->connected under bg_lock before it lifts the limit.
Check it in fuse_chan_max_background_set() and leave the limit alone once
the connection is gone.

Fixes: 857b0263f30e ("fuse: Allow to queue bg requests through io-uring")
Cc: stable@vger.kernel.org
Signed-off-by: Lee Seong Hyeon <ihopenre@gmail.com>
Reviewed-by: Bernd Schubert <bernd@bsbernd.com>
---
 fs/fuse/dev.c | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/fs/fuse/dev.c b/fs/fuse/dev.c
index b198cc729cba..f12945782e4f 100644
--- a/fs/fuse/dev.c
+++ b/fs/fuse/dev.c
@@ -411,6 +411,15 @@ unsigned int fuse_chan_max_background(struct fuse_chan *fch)
 void fuse_chan_max_background_set(struct fuse_chan *fch, unsigned int val)
 {
 	spin_lock(&fch->bg_lock);
+	/*
+	 * fuse_chan_abort() lifted the limit so that all background requests
+	 * get flushed and ended.  Do not put it back: the io-uring queues are
+	 * flushed outside of the lock that covered that update.
+	 */
+	if (!fch->connected) {
+		spin_unlock(&fch->bg_lock);
+		return;
+	}
 	fch->max_background = val;
 	fch->blocked = fch->num_background >= fch->max_background;
 	if (!fch->blocked)

-- 
2.55.0

