From: Jeff Chang <jeff_chang@compal.com>
Date: Fri, 18 Dec 2026 10:41:48 +0800
Subject: [PATCH net] net: wwan: t7xx: fix FSM command leak in
 t7xx_fsm_append_cmd()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-t7xx-fsm-cmd-leak-v1-1-5e95454fe62b@compal.com>
X-B4-Tracking: v=1; b=H4sIAGudJGsC/yWMwQrCMBAFf6Xs2QU3YCv+inhI01ddtVGyUQKl/
 25qjzMwM5MhKYxOzUwJXzV9xQqyayjcfLyCdahMbu9acdJx7krh0SYO08BP+AdLkNb5XuSAI9X
 unTBq+T/PFJHpskn79HeEvN5oWX6083JyegAAAA==
X-Change-ID: 20261217-t7xx-fsm-cmd-leak-1c162ab115e8
To: Chandrashekar Devegowda <chandrashekar.devegowda@intel.com>, 
 Liu Haijun <haijun.liu@mediatek.com>, 
 Ricardo Martinez <ricardo.martinez@linux.intel.com>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Sergey Ryazanov <ryazanov.s.a@gmail.com>, 
 Johannes Berg <johannes@sipsolutions.net>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Jinjian Song <jinjian.song@fibocom.com>, netdev@vger.kernel.org, 
 YJ Lee <yj_lee@compal.com>, Robert Yu <robert_yu@compal.com>, 
 Jack Wu <JackBB_Wu@compal.com>, stable@vger.kernel.org, 
 Jeff Chang <jeff_chang@compal.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797561707; l=3559;
 i=jeff_chang@compal.com; s=20260722; h=from:subject:message-id;
 bh=O0XUYVUA8hy1n21mH8fVZRedi3pUmrhOFcmXe5zu5qo=;
 b=elxoqrx0Ta2gDNNcAPvbiZstv9wjfypB0FoTM9e5BXZZPDE0jfWKgVd4AvbPNDr0IvFW5gfgZ
 rKaxYESXXb4CB9UfRuRRmzCQvpZrFuQ3rR0YRKTV9CC7kgSQyPwXS7d
X-Developer-Key: i=jeff_chang@compal.com; a=ed25519;
 pk=KJqCINNgf3lbF415rhmyR89p2pRX5Br8eM+cM60pjWY=
X-Endpoint-Received: by B4 Relay for jeff_chang@compal.com/20260722 with auth_id=890
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: YJ Lee <yj_lee@compal.com>

Commit 4f619d518db9 ("net: wwan: t7xx: Fix FSM command timeout issue")
added a kref to struct t7xx_fsm_command, but t7xx_fsm_append_cmd() takes
one reference too many:

	kref_init(&cmd->refcnt);		/* 1 */
	if (flag & FSM_CMD_FLAG_WAIT_FOR_COMPLETION) {
		init_completion(&cmd->done);
		kref_get(&cmd->refcnt);		/* waiter's reference */
	}
	kref_get(&cmd->refcnt);			/* FSM thread's reference */

Only two references are ever dropped: the FSM thread drops one in
fsm_finish_command(), and a waiting caller drops its own after
wait_for_completion_timeout(). The initial reference from kref_init()
has no owner, so every command ends with a refcount of 1 and is never
freed. Each probe, remove, modem interrupt and PM resume leaks one or
more 128-byte objects.

kmemleak reports, for example:

  unreferenced object 0xffff88810b2c7100 (size 128):
    comm "insmod", pid 803, jiffies 4294698509
    backtrace (crc 2974a5ea):
      __kmalloc_cache_noprof+0x534/0x630
      t7xx_fsm_append_cmd+0x60/0x4f0 [mtk_t7xx]
      t7xx_md_init+0x4cb/0x7b0 [mtk_t7xx]
      t7xx_pci_probe+0x48b/0xb50 [mtk_t7xx]
      local_pci_probe+0xce/0x180
      ...
  unreferenced object 0xffff88810e5c1d00 (size 128):
    comm "irq/45-mtk_t7xx", pid 847, jiffies 4294698529
    backtrace (crc 86bdab88):
      __kmalloc_cache_noprof+0x534/0x630
      t7xx_fsm_append_cmd+0x60/0x4f0 [mtk_t7xx]
      t7xx_pci_mhccif_isr+0x168/0x320 [mtk_t7xx]
      t7xx_mhccif_isr_thread+0x190/0x2b0 [mtk_t7xx]
      ...

The leaked objects have poisoned list pointers, so they were dequeued
and completed by the FSM thread but never freed.

Let the initial reference belong to the FSM thread and take an extra
one only for a waiting caller. This keeps the use-after-free protection
from the timeout fix: if the caller times out and drops its reference
first, the object stays alive until fsm_finish_command() drops the last
one.

Reproduced with kmemleak by unbinding and rebinding the driver 20 times
(ModemManager stopped) on an emulated T700 device (QEMU), v7.1-rc6:
35 objects leaked from t7xx_fsm_append_cmd() (12 from t7xx_md_init,
12 from t7xx_pci_mhccif_isr, 11 from t7xx_md_exit) without this patch,
none with it, and no new KASAN or lockdep reports.

Also tested on a Dell laptop with a T7xx modem (14c0:4d75), with the
driver from Ubuntu 6.8.0-147: 6 of 6 commands leaked without this
patch, none with it.

Fixes: 4f619d518db9 ("net: wwan: t7xx: Fix FSM command timeout issue")
Cc: stable@vger.kernel.org
Signed-off-by: YJ Lee <yj_lee@compal.com>
Signed-off-by: Jeff Chang <jeff_chang@compal.com>
---
The kmemleak rebind loop and the bpftrace script used for the laptop
test are available on request.
---
 drivers/net/wwan/t7xx/t7xx_state_monitor.c | 1 -
 1 file changed, 1 deletion(-)

diff --git a/drivers/net/wwan/t7xx/t7xx_state_monitor.c b/drivers/net/wwan/t7xx/t7xx_state_monitor.c
index 52c8f337aa8a..4043d0ff8ef6 100644
--- a/drivers/net/wwan/t7xx/t7xx_state_monitor.c
+++ b/drivers/net/wwan/t7xx/t7xx_state_monitor.c
@@ -500,7 +500,6 @@ int t7xx_fsm_append_cmd(struct t7xx_fsm_ctl *ctl, enum t7xx_fsm_cmd_state cmd_id
 		kref_get(&cmd->refcnt);
 	}
 
-	kref_get(&cmd->refcnt);
 	spin_lock_irqsave(&ctl->command_lock, flags);
 	list_add_tail(&cmd->entry, &ctl->command_queue);
 	spin_unlock_irqrestore(&ctl->command_lock, flags);

---
base-commit: c4d02c5edb1218ccb97c886b0ba2034689c677dc
change-id: 20261217-t7xx-fsm-cmd-leak-1c162ab115e8

Best regards,
--  
Jeff Chang <jeff_chang@compal.com>

