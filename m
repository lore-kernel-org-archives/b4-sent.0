From: Bin Luo <luob87709@gmail.com>
To: Namjae Jeon <linkinjeon@kernel.org>
Cc: Sergey Senozhatsky <senozhatsky@chromium.org>, 
 Tom Talpey <tom@talpey.com>, ChenXiaoSong <chenxiaosong@chenxiaosong.com>, 
 linux-cifs@vger.kernel.org, linux-kernel@vger.kernel.org
Subject: [PATCH v2] ksmbd: fix deadlock between startup_lock and
 ipc_timer_work
Date: Wed, 09 Dec 2026 16:48:12 +0800
Message-ID: <20261209084812.364-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796806092; l=3624;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=sTwTifWLOvkNLJVRm0e8OhTsbsvrVFKVCcfTFLLnPM4=;
 b=HcFTOBpM9tPvh1t+RTNZX10baO7t9ByRbMi8XbJ14rGMaSKFYHcPomsGJCEVIP5pqZSXNVpub
 COI9Kp+XAIhBTHrdj1YYliu+gN6ixTandvBsxCGW6bp2V2iYKKeaYB8
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

ksmbd_ipc_soft_reset() acquires startup_lock and then calls
cancel_delayed_work_sync(&ipc_timer_work) while holding it. However,
ipc_timer_heartbeat() calls __ipc_heartbeat(), which acquires
startup_lock when a heartbeat request fails. This creates an AB-BA
deadlock between startup_lock and ipc_timer_work:

  CPU0                                CPU1
  ----                                ----
  ksmbd_ipc_soft_reset()              ipc_timer_heartbeat()
    mutex_lock(&startup_lock)           __ipc_heartbeat()
                                          mutex_lock(&startup_lock)
    cancel_delayed_work_sync(&ipc_timer_work)

This is reproducible via Generic Netlink startup followed by a hard
reset through /sys/class/ksmbd-control/kill_server while the heartbeat
worker is executing, triggering lockdep's circular locking warning:

  WARNING: possible circular locking dependency detected
  init/1 is trying to acquire lock:
  ((work_completion)(&(&ipc_timer_work)->work)) at: __flush_work+0x52a/0xc40
  but task is already holding lock:
  (startup_lock) at: ksmbd_ipc_soft_reset+0x17/0x40
  which lock already depends on the new lock.
  -> #1 (startup_lock):
         ipc_timer_heartbeat+0x301/0x440
  -> #0 ((work_completion)(&(&ipc_timer_work)->work)):
         cancel_delayed_work_sync+0x85/0xb0
         ksmbd_ipc_soft_reset+0x2d/0x40
         kill_server_store+0x62/0x230

Fix this by ensuring server_conf.state is set to SERVER_STATE_RESETTING
(when still configurable) and clearing ksmbd_tools_pid under
startup_lock, then dropping startup_lock before calling
cancel_delayed_work_sync(&ipc_timer_work). Because handle_startup_event()
checks ksmbd_server_configurable() under startup_lock, no concurrent
startup event can reschedule ipc_timer_work while the reset is in
progress.

Also re-check ksmbd_server_running() under startup_lock in
__ipc_heartbeat() after a failed heartbeat request and return 0 when
the server is no longer running, so an in-flight heartbeat that fails
because ksmbd_ipc_soft_reset() just zeroed ksmbd_tools_pid does not log
a spurious timeout error or queue a stale SERVER_CTRL_TYPE_RESET work
item.

Fixes: 0626e6641f6b ("cifsd: add server handler for central processing and tranport layers")
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
Changes in v2:
- Re-check ksmbd_server_running() under startup_lock in __ipc_heartbeat()
  after a failed heartbeat request so an in-flight heartbeat racing with
  ksmbd_ipc_soft_reset() returns 0 instead of queueing a stale
  SERVER_CTRL_TYPE_RESET work item (reported by Sashiko AI review).

 fs/smb/server/transport_ipc.c | 8 +++++++-
 1 file changed, 7 insertions(+), 1 deletion(-)

diff --git a/fs/smb/server/transport_ipc.c b/fs/smb/server/transport_ipc.c
index e8dfc42a1d08..894f0f5a9b0e 100644
--- a/fs/smb/server/transport_ipc.c
+++ b/fs/smb/server/transport_ipc.c
@@ -995,6 +995,10 @@ static int __ipc_heartbeat(void)
 	}
 
 	mutex_lock(&startup_lock);
+	if (!ksmbd_server_running()) {
+		mutex_unlock(&startup_lock);
+		return 0;
+	}
 	WRITE_ONCE(server_conf.state, SERVER_STATE_RESETTING);
 	server_conf.ipc_last_active = 0;
 	ksmbd_tools_pid = 0;
@@ -1028,9 +1032,11 @@ void ksmbd_ipc_release(void)
 void ksmbd_ipc_soft_reset(void)
 {
 	mutex_lock(&startup_lock);
+	if (ksmbd_server_configurable())
+		WRITE_ONCE(server_conf.state, SERVER_STATE_RESETTING);
 	ksmbd_tools_pid = 0;
-	cancel_delayed_work_sync(&ipc_timer_work);
 	mutex_unlock(&startup_lock);
+	cancel_delayed_work_sync(&ipc_timer_work);
 }
 
 int ksmbd_ipc_init(void)
-- 
2.43.0


