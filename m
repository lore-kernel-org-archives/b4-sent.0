From: "Bin Luo (University of Electronic Science and Technology of China)" <luob87709@gmail.com>
To: David Heidelberg <david@ixit.cz>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Simon Horman <horms@kernel.org>
Cc: Krzysztof Kozlowski <krzk@kernel.org>, oe-linux-nfc@lists.linux.dev, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH net v2 3/3] nfc: digital: stop works and drain commands
 before nfc_remove_device()
Date: Fri, 04 Dec 2026 14:06:59 +0800
Message-ID: <20261204060656.503-4-luob87709@gmail.com>
In-Reply-To: <20261204060656.503-1-luob87709@gmail.com>
References: <20261204060656.503-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796364416; l=3011;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=v5KfW0UNSQFRZ8yi8UuJ0xJZO/7+hqO1jJC3C4bTMuU=;
 b=b4VUI8BX+BDF4fMai5kYpq44rkZF5jYGxOVS5G6iGpQ14yuDWbOD+Z3ft6j/lEWTV1xW1qaLe
 PtJO+AI0harD6yXl3fZc4uJquZZ8AvEWpzkgvwShm+w3csgO0dQYmt8
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nfc_digital_unregister_device() currently calls nfc_unregister_device()
before cancelling poll_work, cmd_work, and cmd_complete_work and before
draining ddev->cmd_queue.

nfc_unregister_device() calls nfc_llcp_unregister_device(), which
tears down and releases struct nfc_llcp_local (dropping its reference
and scheduling local_release_work() to kfree(local)).  Afterwards,
still-running cmd_complete_work or the cmd_queue drain loop invokes
cmd->cmd_cb(ddev, cmd->cb_context, ...) -> nfc_llcp_recv(local, ...),
passing a struct nfc_llcp_local pointer that has already been
unregistered and may already be freed.  In addition,
digital_wq_cmd_complete() can re-schedule cmd_work after
cancel_work_sync(&ddev->cmd_work) returns.

Mirror nci_unregister_device(): call nfc_unregister_rfkill() first to
set dev->shutting_down and prevent new core operations, permanently
stop poll_work, cmd_work, and cmd_complete_work with
disable_delayed_work_sync()/disable_work_sync(), drain cmd_queue while
LLCP is still registered, and finally call nfc_remove_device().

Discovered by AI-assisted code review after observing nfc_llcp_recv()
callbacks running after nfc_llcp_unregister_device() during nfcsim
module unload; regression-tested in QEMU KVM (KASAN, LOCKDEP,
DEBUG_OBJECTS) across 200 nfcsim load/unload cycles and against
tools/testing/selftests/nci/nci_dev (8/8 passed).

Fixes: 4b10884eb428 ("NFC: Digital Protocol stack implementation")
Fixes: 82e57952869f ("NFC: digital: Call pending command callbacks at device unregister")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo (University of Electronic Science and Technology of China) <luob87709@gmail.com>
---
Changes in v2:
- Resend cleanly via b4 web relay (v1 patch was line-wrapped by Gmail)
  and include all three NFC teardown fixes as a threaded series.

 net/nfc/digital_core.c | 10 ++++++----
 1 file changed, 6 insertions(+), 4 deletions(-)

diff --git a/net/nfc/digital_core.c b/net/nfc/digital_core.c
index 1823622..7b8d72f 100644
--- a/net/nfc/digital_core.c
+++ b/net/nfc/digital_core.c
@@ -836,15 +836,15 @@ void nfc_digital_unregister_device(struct nfc_digital_dev *ddev)
 {
 	struct digital_cmd *cmd, *n;
 
-	nfc_unregister_device(ddev->nfc_dev);
+	nfc_unregister_rfkill(ddev->nfc_dev);
 
 	mutex_lock(&ddev->poll_lock);
 	ddev->poll_tech_count = 0;
 	mutex_unlock(&ddev->poll_lock);
 
-	cancel_delayed_work_sync(&ddev->poll_work);
-	cancel_work_sync(&ddev->cmd_work);
-	cancel_work_sync(&ddev->cmd_complete_work);
+	disable_delayed_work_sync(&ddev->poll_work);
+	disable_work_sync(&ddev->cmd_work);
+	disable_work_sync(&ddev->cmd_complete_work);
 
 	list_for_each_entry_safe(cmd, n, &ddev->cmd_queue, queue) {
 		list_del(&cmd->queue);
@@ -859,6 +859,8 @@ void nfc_digital_unregister_device(struct nfc_digital_dev *ddev)
 		kfree(cmd->mdaa_params);
 		kfree(cmd);
 	}
+
+	nfc_remove_device(ddev->nfc_dev);
 }
 EXPORT_SYMBOL(nfc_digital_unregister_device);
 
-- 
2.43.0


