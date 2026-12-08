From: Bernd Schubert <bernd@bsbernd.com>
Date: Tue, 08 Dec 2026 01:26:40 +0100
Subject: [PATCH 9/9] fuse-uring: reject a commit that arrives before the
 fetch cmd completed
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-fuse-fixes-for-7-5-v1-9-eb4f38af7c76@bsbernd.com>
References: <20261208-fuse-fixes-for-7-5-v1-0-eb4f38af7c76@bsbernd.com>
In-Reply-To: <20261208-fuse-fixes-for-7-5-v1-0-eb4f38af7c76@bsbernd.com>
To: fuse-devel@lists.linux.dev, Miklos Szeredi <miklos@szeredi.hu>, 
 Bernd Schubert <bschubert@ddn.com>, Luis Henriques <luis@igalia.com>, 
 Shuah Khan <shuah@kernel.org>, Christian Brauner <brauner@kernel.org>
Cc: Miklos Szeredi <mszeredi@redhat.com>, 
 Joanne Koong <joannelkoong@gmail.com>, 
 Pavel Begunkov <asml.silence@gmail.com>, linux-kselftest@vger.kernel.org, 
 Bernd Schubert <bernd@bsbernd.com>
X-Mailer: b4 0.17-dev-f0275
X-Developer-Signature: v=1; a=openpgp-sha256; l=3827; i=bernd@bsbernd.com;
 h=from:subject:message-id; bh=IHjOA1jYX1vBteeGfBkQBicbK1sz4t3RnLeQJa7OtF8=;
 b=owGbwMvMwCFm9Dnz3fRepz+Mp9WSGLLF/U7pqzUWy8ssKCycqBuza7+tptzPBYVVGfefqr2/s
 UpqkfWjjlIWBjEOBlkxRZYuiT22U/7xyap9XX8dZg4rE8gQBi5OAZjI/MsM/4w2HRLMTpSOnPZz
 X+qXXadbNpde8VdRMO/uuneu4eE1i7eMDKeV70y9/yBN6IiGvvAy92eh3x/9OaGopja5O3COqPa
 WRdwA
X-Developer-Key: i=bernd@bsbernd.com; a=openpgp;
 fpr=8A18BC3D94FE0E1D26F5AFD732F369EE978D42FC
X-Endpoint-Received: by B4 Relay for bernd@bsbernd.com/default with auth_id=772
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Without this patch fuse_uring_send() moves an entry to FRRS_USERSPACE
and its request to the processing queue before io_uring_cmd_done()
completes the fetch cmd. A fuse server that guesses the unique of the
request can commit it in that window, while the fetch cmd is still on
the io-uring cancelable list.
This should not be a problem in general, but is still unusual an might
provoke issues.

A correct fuse server cannot commit in that window. The server learns
the unique only from the CQE of the fetch cmd, and io-uring posts that
CQE only after fuse_uring_send() returned:
- fuse_uring_send() runs when io-uring issues a commit SQE, or from
  fuse-uring task work. fuse_uring_cmd() moves an SQE that io-wq
  issued to task work first.
- In both cases issue_flags has IO_URING_F_COMPLETE_DEFER. io_queue_sqe()
  in io_uring/io_uring.c sets it at issue, and task work uses
  IO_URING_CMD_TASK_WORK_ISSUE_FLAGS from include/linux/io_uring/cmd.h.
- With that flag __io_uring_cmd_done() in io_uring/uring_cmd.c calls
  io_req_complete_defer(), which only adds the request to a list.
- io_submit_flush_completions() posts the CQEs of that list after the
  issue or the task work handler returned: in io_submit_state_end() in
  io_uring/io_uring.c, and in the task work loops in io_uring/tw.c.

A new state, FRRS_SENDING, keeps the entry off all lists until
io_uring_cmd_done() has returned. fuse_uring_commit_fetch() rejects a
commit on an entry in FRRS_SENDING with -EINVAL. The request stays on
the processing queue, where a later valid commit finds it.

Signed-off-by: Bernd Schubert <bernd@bsbernd.com>
---
 fs/fuse/dev_uring.c   | 22 +++++++++++++++++++---
 fs/fuse/dev_uring_i.h |  5 ++++-
 2 files changed, 23 insertions(+), 4 deletions(-)

diff --git a/fs/fuse/dev_uring.c b/fs/fuse/dev_uring.c
index d6d99f9ba303..b94174ae5dee 100644
--- a/fs/fuse/dev_uring.c
+++ b/fs/fuse/dev_uring.c
@@ -1295,14 +1295,19 @@ static void fuse_uring_send(struct fuse_ring_ent *ent, struct io_uring_cmd *cmd,
 	struct fuse_ring_queue *queue = ent->queue;
 
 	spin_lock(&queue->lock);
-	ent->state = FRRS_USERSPACE;
-	list_move_tail(&ent->list, &queue->ent_in_userspace);
+	ent->state = FRRS_SENDING;
+	list_del_init(&ent->list);
 	ent->cmd = NULL;
 	uring_cmd_clear_ring_ent(cmd, queue);
 	fuse_uring_add_to_pq(ent);
 	spin_unlock(&queue->lock);
 
 	io_uring_cmd_done(cmd, ret, issue_flags);
+
+	spin_lock(&queue->lock);
+	ent->state = FRRS_USERSPACE;
+	list_move_tail(&ent->list, &queue->ent_in_userspace);
+	spin_unlock(&queue->lock);
 }
 
 /* FUSE_URING_CMD_COMMIT_AND_FETCH handler */
@@ -1365,8 +1370,19 @@ static int fuse_uring_commit_fetch(struct io_uring_cmd *cmd, int issue_flags,
 		spin_unlock(&queue->lock);
 		return err;
 	}
-	list_del_init(&req->list);
 	ent = req->ring_entry;
+
+	/*
+	 * The CQE that carries this unique is posted after fuse_uring_send()
+	 * returns. Only a server that guessed the unique sees FRRS_SENDING.
+	 */
+	if (unlikely(ent->state == FRRS_SENDING)) {
+		pr_warn_ratelimited("qid=%d commit_id %llu before its fetch cmd completed\n",
+				    queue->qid, commit_id);
+		spin_unlock(&queue->lock);
+		return -EINVAL;
+	}
+	list_del_init(&req->list);
 	req->ring_entry = NULL;
 
 	err = fuse_ring_ent_set_commit(ent);
diff --git a/fs/fuse/dev_uring_i.h b/fs/fuse/dev_uring_i.h
index ae42315639e3..7152473c1ee7 100644
--- a/fs/fuse/dev_uring_i.h
+++ b/fs/fuse/dev_uring_i.h
@@ -34,7 +34,10 @@ enum fuse_ring_req_state {
 	 */
 	FRRS_FUSE_REQ_PENDING_SEND,
 
-	/* The ring entry is in or on the way to user space */
+	/* The ring entry's fetch cmd is being completed */
+	FRRS_SENDING,
+
+	/* The ring entry is in user space */
 	FRRS_USERSPACE,
 
 	/* The ring entry is in teardown */

-- 
2.55.0

