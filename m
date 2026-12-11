From: Dickson Wu <dickson.wu@certik.com>
Date: Fri, 11 Dec 2026 06:07:30 +0000
Subject: [PATCH 6.1.y 1/2] btrfs: zstd: fix lost wakeup when waiting for a
 workspace
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-btrfs-tipc-61b-v1-1-e04d65f24c25@certik.com>
References: <20261211-btrfs-tipc-61b-v1-0-e04d65f24c25@certik.com>
In-Reply-To: <20261211-btrfs-tipc-61b-v1-0-e04d65f24c25@certik.com>
To: stable@vger.kernel.org
Cc: FAN YE <fy15309206903@gmail.com>, David Sterba <dsterba@suse.com>, 
 Qu Wenruo <wqu@suse.com>, linux-btrfs@vger.kernel.org, 
 David Laight <david.laight.linux@gmail.com>, 
 Jakub Kicinski <kuba@kernel.org>, Jon Maloy <jmaloy@redhat.com>, 
 netdev@vger.kernel.org, tipc-discussion@lists.sourceforge.net
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796969249; l=2745;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=Z0hLzoa3TMCG5Bzuc3K7ii7JYYKmm6t9cBQwI08g9Aw=;
 b=Px3hjxXqYaX9qV3twqgEiIORka9lpb1Lzh7Cpcbp15FJq4AdavVezJNvyLwXTGuccIfgzjzwA
 QEnClFNgqU5AorG+DS3IOxjV275XLU7g3U5mFzPuB+dAQoY0blpon5Q
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: FAN YE <fy15309206903@gmail.com>

commit 2acb9f3d1cc8f65dc81ed55e238cbf8e5b60bff7 upstream.

A writer can sleep forever in zstd_get_workspace() even though a workspace
is free.  When zstd_alloc_workspace() fails, the task is queued on
zwsm->wait and schedules unconditionally, never re-testing the pool.
zstd_put_workspace() publishes the workspace and then calls cond_wake_up(),
which only wakes when a sleeper is already visible, so a workspace returned
between the failed allocation and prepare_to_wait() wakes nobody.  The
window is wide: zstd_alloc_workspace() goes through kvmalloc() and may
enter reclaim.

Only a max level workspace triggers the wakeup and one is deliberately kept
allocated as the fallback every waiter waits for, so once its wakeup is
lost the writer stays in TASK_UNINTERRUPTIBLE until some other task happens
to return one.  Re-check the pool after prepare_to_wait() has published the
waiter, and use the workspace if one turned up.

Fixes: 3f93aef535c8 ("btrfs: add zstd compression level support")
Assisted-by: Claude:claude-opus-5
Reviewed-by: Qu Wenruo <wqu@suse.com>
Signed-off-by: FAN YE <fy15309206903@gmail.com>
Signed-off-by: David Sterba <dsterba@suse.com>
[ adapted to 6.1.y: use the global zstd workspace manager API ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
6.1.y has a single global zstd workspace manager (wsm) and
zstd_find_workspace() takes only the level, so the re-check uses those.
The logic is the upstream one.

Tested on v6.1.194:
- x86_64 allmodconfig W=1 build of fs/btrfs/zstd.o, base vs patched,
  no new warnings
- base and patched kernels under QEMU/KVM: btrfs sanity tests, then a
  loop-mounted btrfs image with forced zstd level 3, four concurrent
  writers, contents verified after remount. The lost-wakeup race was
  not reproduced.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

 fs/btrfs/zstd.c | 11 ++++++++++-
 1 file changed, 10 insertions(+), 1 deletion(-)

diff --git a/fs/btrfs/zstd.c b/fs/btrfs/zstd.c
index 35a0224d4eb7..9dde3ed74d9c 100644
--- a/fs/btrfs/zstd.c
+++ b/fs/btrfs/zstd.c
@@ -286,8 +286,17 @@ struct list_head *zstd_get_workspace(unsigned int level)
 		DEFINE_WAIT(wait);
 
 		prepare_to_wait(&wsm.wait, &wait, TASK_UNINTERRUPTIBLE);
-		schedule();
+		/*
+		 * Re-check after being queued: zstd_put_workspace() only wakes
+		 * a queue that already has a sleeper, so a workspace returned
+		 * since the failed allocation woke nobody.
+		 */
+		ws = zstd_find_workspace(level);
+		if (!ws)
+			schedule();
 		finish_wait(&wsm.wait, &wait);
+		if (ws)
+			return ws;
 
 		goto again;
 	}

-- 
2.43.0

