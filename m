From: bob <bobmcd@tuta.io>
Date: Thu, 03 Dec 2026 01:25:58 +0530
Subject: [PATCH] ksmbd: update fp->conn under fp->f_lock in the durable
 unbind and rebind paths
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-fix-k1-ksmbd-fp-conn-flock-v1-1-8b9a9957e6c1@tuta.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXM3QrCMAxA4VcZuTbQZDB/XkW8cGmqsdqOVmUw9
 u5WvfzgcBaoWkwrHLoFir6tWk4NtOlArud0UTTfDOx4IHY9BpsxEsb6GD2GCSWnhOGeJWLY73o
 h2rJ3DG0wFW31b348/V1f403l+T3Cun4APa8PP34AAAA=
X-Change-ID: 20261203-fix-k1-ksmbd-fp-conn-flock-f983c1172d02
To: Namjae Jeon <linkinjeon@kernel.org>, 
 Sergey Senozhatsky <senozhatsky@chromium.org>, Tom Talpey <tom@talpey.com>, 
 ChenXiaoSong <chenxiaosong@chenxiaosong.com>
Cc: linux-cifs@vger.kernel.org, bob <bobmcd@tuta.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796241358; l=3561;
 i=bobmcd@tuta.io; s=bobkernel; h=from:subject:message-id;
 bh=39YSVyhXqGDi5o2XK1KM/cXToGYz3FOqxqDOwq8EN4U=;
 b=F6GIE5rapCWtsu8M0JQ+xUcrpLnj0ojQ7i1rZOGHVXzfJ+mFX8xiUj/6af3aD1jetrn+AdPxi
 oKmywI1PchXB6Z1JeiSM1ouf4c8ChLYVD9c57SmmUVYLUrxjn5pdsmM
X-Developer-Key: i=bobmcd@tuta.io; a=ed25519;
 pk=1I3MOmmgXLU7ne0uZsAkBoECke8R/Utq8jOgu673kT8=
X-Endpoint-Received: by B4 Relay for bobmcd@tuta.io/bobkernel with auth_id=1726
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ksmbd_app_instance_id_matches() dereferences fp->conn twice while
holding only fp->f_lock and a reference on fp:

	spin_lock(&fp->f_lock);
	matches = ... && fp->conn && ... &&
		  memcmp(fp->conn->ClientGUID, ...);
	spin_unlock(&fp->f_lock);

It relies on fp->conn being stable (and the connection alive) while
f_lock is held, which is how ksmbd_reopen_durable_fd() already updates
the field (global_ft.lock plus f_lock).

Commit 864bbcd5dc5e ("ksmbd: rebind completed CREATE replays without
draining the old channel") dropped f_lock around the "fp->conn = NULL"
store in session_fd_check(), and added ksmbd_rebind_replay_fd() which
replaces fp->conn under global_ft.lock only. Both then drop the old
connection reference. If the last reference goes,
__ksmbd_conn_release_work() frees the connection with kfree_sensitive()
(not RCU-deferred), so the matcher can read freed memory in memcmp(),
or see fp->conn become NULL between its two loads.

Scenario: durable handles and multichannel enabled. A client opens a file
with an AppInstanceId on channel C1, then C1 drops while the session and
handle stay alive (fp->conn still holds the last reference to C1). The
client logs off on another channel, or replays the CREATE, which makes
session_fd_check() or ksmbd_rebind_replay_fd() put the last reference
to C1, while a second client sends a CREATE with the same AppInstanceId
and ksmbd_app_instance_id_matches() runs on the same fp.

Take fp->f_lock around the stores of fp->conn in both functions, nested
inside global_ft.lock as in ksmbd_reopen_durable_fd(), so that the
reader sees either the old connection, which stays alive until the
writer has dropped f_lock and puts its reference, or NULL. The old
reference is still put after all locks are released. No f_lock holder
takes global_ft.lock, so the lock order is unchanged.

This issue was found by manual code review with the help of an AI coding
assistant (Claude Opus 5.5), which also drafted this patch. It has been
compile-tested with W=1 and smatch on x86_64 allmodconfig (no new
warnings). It has not been runtime-tested (no KASAN run) and no
reproducer was built.

Fixes: 864bbcd5dc5e ("ksmbd: rebind completed CREATE replays without draining the old channel")
Signed-off-by: bob <bobmcd@tuta.io>
---
ksmbd: update fp->conn under fp->f_lock in the durable unbind and rebind paths
---
 fs/smb/server/vfs_cache.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/fs/smb/server/vfs_cache.c b/fs/smb/server/vfs_cache.c
index c846023e5ada..ed9b20a4f49a 100644
--- a/fs/smb/server/vfs_cache.c
+++ b/fs/smb/server/vfs_cache.c
@@ -2082,9 +2082,11 @@ static bool session_fd_check(struct ksmbd_tree_connect *tcon,
 		op->session_id = 0;
 	}
 	write_lock(&global_ft.lock);
+	spin_lock(&fp->f_lock);
 	fp->conn = NULL;
 	fp->tcon = NULL;
 	fp->volatile_id = KSMBD_NO_FID;
+	spin_unlock(&fp->f_lock);
 
 	if (fp->durable_timeout)
 		fp->durable_scavenger_timeout =
@@ -2308,8 +2310,10 @@ int ksmbd_rebind_replay_fd(struct ksmbd_work *work, struct ksmbd_file *fp)
 		goto out;
 
 	write_lock(&global_ft.lock);
+	spin_lock(&fp->f_lock);
 	old_conn = fp->conn;
 	fp->conn = ksmbd_conn_get(work->conn);
+	spin_unlock(&fp->f_lock);
 	atomic_inc(&fp->conn->stats.open_files_count);
 	atomic_dec(&old_conn->stats.open_files_count);
 	write_unlock(&global_ft.lock);

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261203-fix-k1-ksmbd-fp-conn-flock-f983c1172d02

Best regards,
--  
bob <bobmcd@tuta.io>

