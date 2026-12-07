From: Bin Luo <luob87709@gmail.com>
To: David Heidelberg <david@ixit.cz>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Simon Horman <horms@kernel.org>
Cc: Krzysztof Kozlowski <krzk@kernel.org>, oe-linux-nfc@lists.linux.dev, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH net v4 3/3] nfc: digital: stop works and drain commands
 before nfc_remove_device()
Date: Mon, 07 Dec 2026 14:53:05 +0800
Message-ID: <20261207065302.474-4-luob87709@gmail.com>
In-Reply-To: <20261207065302.474-1-luob87709@gmail.com>
References: <20261207065302.474-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796626382; l=3985;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=yhqonme7DIDQCfoteU4dUVJcFgSrd8UWQqAiSz/tqwc=;
 b=I563CmmlVP7jA5RHct1EusiqxV1M/2pEG+fYVuAFFYbhbO+mLvfm5ekX8xZZqQzgR5qjOQZa9
 0hRAPTlgvM8C/cTBdJoho8aVd/iU4H3fQdcXsmbCG01F2BdWFvhOR/R
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

nfc_digital_unregister_device() currently calls nfc_unregister_device()
before cancelling poll_work, cmd_work, and cmd_complete_work and before
draining ddev->cmd_queue.

nfc_unregister_device() calls nfc_llcp_unregister_device(), which
tears down and releases struct nfc_llcp_local (dropping its reference
and scheduling local_release_work() to kfree(local)).  Afterwards, a
still-running cmd_complete_work delivering a valid response invokes
cmd->cmd_cb(ddev, cmd->cb_context, cmd->resp) -> nfc_llcp_recv(local,
skb, 0) -> __nfc_llcp_recv(local, skb), dereferencing a struct
nfc_llcp_local pointer that has already been unregistered and may
already be freed.  In addition, digital_wq_cmd_complete() can
re-schedule cmd_work after cancel_work_sync(&ddev->cmd_work) returns.

Mirror nci_unregister_device(): call nfc_unregister_rfkill() first to
set dev->shutting_down and prevent new core operations, permanently
stop poll_work, cmd_work, and cmd_complete_work with
disable_delayed_work_sync()/disable_work_sync(), defensively drain
cmd_queue while LLCP is still registered, and finally call
nfc_remove_device().

While draining cmd_queue, also free cmd->req when !cmd->pending (the
command was never handed to the driver, e.g. chained from a final
cmd_complete_work after cmd_work was disabled) and free cmd->resp when
!IS_ERR_OR_NULL(cmd->resp) (a valid response was queued but
cmd_complete_work was cancelled and replaced with ERR_PTR(-ENODEV)),
avoiding sk_buff leaks on teardown.

Regression-tested in QEMU KVM (KASAN, LOCKDEP, DEBUG_OBJECTS) across
200 nfcsim load/unload cycles and against
tools/testing/selftests/nci/nci_dev (8/8 passed).

Fixes: 59ee2361c924 ("NFC Digital: Implement driver commands mechanism")
Fixes: 82e57952869f ("NFC: digital: Call pending command callbacks at device unregister")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
Changes in v4:
- Resend with 8bit transfer encoding; v3 failed to apply because
  quoted-printable mangled '==' into '='. No code changes from v3.

Changes in v3:
- In the cmd_queue drain loop, free cmd->req when !cmd->pending and
  free cmd->resp when !IS_ERR_OR_NULL(cmd->resp) to avoid skb leaks.
- Clarify the commit message to distinguish the live cmd_complete_work
  UAF path from defensive drain reordering.
- Fix first Fixes tag to 59ee2361c924 ("NFC Digital: Implement driver
  commands mechanism").
- Normalize From:/Signed-off-by: author metadata.

Changes in v2:
- Resend cleanly via b4 web relay and include all three NFC teardown
  fixes as a threaded series.

 net/nfc/digital_core.c | 15 +++++++++++----
 1 file changed, 11 insertions(+), 4 deletions(-)

diff --git a/net/nfc/digital_core.c b/net/nfc/digital_core.c
index 1823622..77e2fec 100644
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
@@ -856,9 +856,16 @@ void nfc_digital_unregister_device(struct nfc_digital_dev *ddev)
 		if (cmd->cmd_cb)
 			cmd->cmd_cb(ddev, cmd->cb_context, ERR_PTR(-ENODEV));
 
+		if (!cmd->pending)
+			kfree_skb(cmd->req);
+		if (!IS_ERR_OR_NULL(cmd->resp))
+			kfree_skb(cmd->resp);
+
 		kfree(cmd->mdaa_params);
 		kfree(cmd);
 	}
+
+	nfc_remove_device(ddev->nfc_dev);
 }
 EXPORT_SYMBOL(nfc_digital_unregister_device);
 
-- 
2.43.0


