From: Bernd Schubert <bernd@bsbernd.com>
Date: Tue, 08 Dec 2026 01:26:33 +0100
Subject: [PATCH 2/9] fuse-uring: run commands issued without uring_lock
 from task work
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-fuse-fixes-for-7-5-v1-2-eb4f38af7c76@bsbernd.com>
References: <20261208-fuse-fixes-for-7-5-v1-0-eb4f38af7c76@bsbernd.com>
In-Reply-To: <20261208-fuse-fixes-for-7-5-v1-0-eb4f38af7c76@bsbernd.com>
To: fuse-devel@lists.linux.dev, Miklos Szeredi <miklos@szeredi.hu>, 
 Bernd Schubert <bschubert@ddn.com>, Luis Henriques <luis@igalia.com>, 
 Shuah Khan <shuah@kernel.org>, Christian Brauner <brauner@kernel.org>
Cc: Miklos Szeredi <mszeredi@redhat.com>, 
 Joanne Koong <joannelkoong@gmail.com>, 
 Pavel Begunkov <asml.silence@gmail.com>, linux-kselftest@vger.kernel.org, 
 Bernd Schubert <bernd@bsbernd.com>, stable@vger.kernel.org, 
 Lee Seong Hyeon <ihopenre@gmail.com>
X-Mailer: b4 0.17-dev-f0275
X-Developer-Signature: v=1; a=openpgp-sha256; l=3773; i=bernd@bsbernd.com;
 h=from:subject:message-id; bh=o9C8MuJre8x2CNxPBq/pHd568OFtYgZNNTmocrsmIbc=;
 b=owGbwMvMwCFm9Dnz3fRepz+Mp9WSGLLF/Y43yk7iDTjcfmLTnf9Z7DfZv/BUtBd87en8LjCP/
 0CGesr2jlIWBjEOBlkxRZYuiT22U/7xyap9XX8dZg4rE8gQBi5OAZiI6SaG/6X7cmSv/G+690X/
 kEeYxjnWxcvv7mg8dDrlJLND/cpJn98w/I9xM+G1m273i89+he7Wb6UMgucyWLom+O78PYd3wVH
 RU0wA
X-Developer-Key: i=bernd@bsbernd.com; a=openpgp;
 fpr=8A18BC3D94FE0E1D26F5AFD732F369EE978D42FC
X-Endpoint-Received: by B4 Relay for bernd@bsbernd.com/default with auth_id=772
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A FUSE server that set IOSQE_ASYNC on a COMMIT_AND_FETCH SQE had the
commit issued from an io-wq worker, without uring_lock.
fuse_uring_send() completed cmd A after dropping queue->lock, while A
was still on the io-uring cancelable list.

The server could commit the next request on the same entry with cmd B
before A completed. fuse_uring_cancel() runs under uring_lock, which
did not keep it away from the io-wq worker:

  CPU0 (io-wq, IOSQE_ASYNC, cmd A)      CPU1 (server)

  fuse_uring_commit_fetch(A)
    fuse_uring_send(ent, A)
      spin_lock(&queue->lock)
      ent->state = FRRS_USERSPACE
      ent->cmd = NULL
      fuse_uring_add_to_pq(ent)
      spin_unlock(&queue->lock)
                                        fuse_uring_commit_fetch(B)
                                          ent->cmd = B
                                          fuse_uring_ent_avail(ent)
                                            ent->state = FRRS_AVAILABLE
                                        io_uring_release()
                                          fuse_uring_cancel(A)
                                            ent->state == FRRS_AVAILABLE
                                            io_uring_cmd_done(A, -ENOTCONN)
                                            kfree(ent)
      io_uring_cmd_done(A, 0)
        // A completed twice
                                          fuse_uring_cancel(B)
                                            uring_cmd_to_ring_ent(B)
                                            // use-after-free of ent

Solution is to re-enqueue requests to task work, similar to how
ublk_drv handles it.
Generic recommendation is that IOSQE_ASYNC should not be used for FUSE
SQEs, there is no gain: the queues are per core, and an io-wq worker adds
a thread switch per command.

Fixes: b6236c8407cb ("fuse: {io-uring} Prevent mount point hang on fuse-server termination")
Fixes: 198f45eeb9f7 ("fuse-uring: fix moving cancelled entry to ent_in_userspace list")
Cc: stable@vger.kernel.org
Reported-by: Lee Seong Hyeon <ihopenre@gmail.com>
Signed-off-by: Bernd Schubert <bernd@bsbernd.com>
---
 fs/fuse/dev_uring.c | 24 ++++++++++++++++++++++++
 1 file changed, 24 insertions(+)

diff --git a/fs/fuse/dev_uring.c b/fs/fuse/dev_uring.c
index 460776cd69cd..2697607fb906 100644
--- a/fs/fuse/dev_uring.c
+++ b/fs/fuse/dev_uring.c
@@ -1644,6 +1644,21 @@ static int fuse_uring_add_bufpool(struct io_uring_cmd *cmd,
 	return 0;
 }
 
+/* Runs a command that io-wq issued without uring_lock again, under uring_lock */
+static void fuse_uring_cmd_in_task(struct io_tw_req tw_req, io_tw_token_t tw)
+{
+	/* fuse_uring_cmd() checked IO_URING_F_SQE128 before queuing this */
+	unsigned int issue_flags = IO_URING_CMD_TASK_WORK_ISSUE_FLAGS |
+				   IO_URING_F_SQE128;
+	struct io_uring_cmd *cmd = io_uring_cmd_from_tw(tw_req);
+	int ret = -ECANCELED;
+
+	if (!tw.cancel)
+		ret = fuse_uring_cmd(cmd, issue_flags);
+	if (ret != -EIOCBQUEUED)
+		io_uring_cmd_done(cmd, ret, issue_flags);
+}
+
 /*
  * Entry function from io_uring to handle the given passthrough command
  * (op code IORING_OP_URING_CMD)
@@ -1664,6 +1679,15 @@ int fuse_uring_cmd(struct io_uring_cmd *cmd, unsigned int issue_flags)
 	if (!(issue_flags & IO_URING_F_SQE128))
 		return -EINVAL;
 
+	/*
+	 * SQE issues with IOSQE_ASYNC flag, which is not recommended for fuse.
+	 * Avoid code exception and run via task work to acquire io_uring lock.
+	 */
+	if (unlikely(issue_flags & IO_URING_F_UNLOCKED)) {
+		io_uring_cmd_complete_in_task(cmd, fuse_uring_cmd_in_task);
+		return -EIOCBQUEUED;
+	}
+
 	fud = fuse_get_dev(cmd->file);
 	if (IS_ERR(fud)) {
 		pr_info_ratelimited("No fuse device found\n");

-- 
2.55.0

