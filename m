From: =?utf-8?q?Andr=C3=A9_Jerleke?= <andre@nadox.se>
Date: Tue, 15 Dec 2026 18:30:56 +0100
Subject: [PATCH] thunderbolt: icm: Keep the domain powered while an event
 is handled
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261215-icm-rpm-v1-1-1d8cea17ed08@nadox.se>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMywqAIBCF4VeJWSekkEqvEi3MxpqgC1oRiO+e1
 fKD/5wIAT1hgKaI4PGiQNuawcsC7GTWERkN2SAqIbngNSO7ML8vjBuFwiqpnZaQ692jo/t7arv
 f4exntMc7h5QeXoSohmsAAAA=
X-Change-ID: 20261215-icm-rpm-1a7e2c768f86
To: Andreas Noever <andreas.noever@gmail.com>, 
 Mika Westerberg <westeri@kernel.org>, 
 Yehezkel Bernat <YehezkelShB@gmail.com>
Cc: linux-usb@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Andr=C3=A9_Jerleke?= <andre@nadox.se>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797355857; l=3246;
 i=andre@nadox.se; s=20261214; h=from:subject:message-id;
 bh=HGcYPBW8d0240gbE7n1bTRkAqdpLkHgyexOJBGDWlHU=;
 b=xL4HLE5HQqqzhj96XCYsvhWKTSbJogwN+k4DBescw0m7rE8pthTTiORcx67Z1880R5q2GvHTw
 5Wi/8+Bg71tB0M81X0vh3ceetPVcyJUPvCHA+dcc9ez7sktwI2wwITS
X-Developer-Key: i=andre@nadox.se; a=ed25519;
 pk=zdBmHvbvz6IHNfuYxvu6VS/9FTpJ+Am188Habh4YLsQ=
X-Endpoint-Received: by B4 Relay for andre@nadox.se/20261214 with auth_id=1879
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

icm_handle_notification() runs from the domain workqueue and sends
requests to the ICM, for example icm_ar_get_route() when a device is
connected. It doesn't hold a runtime PM reference, and
icm_fr_device_connected() only takes one for the parent switch after
get_route() has returned. So the NHI can runtime suspend while that
request is still queued. tb_domain_runtime_suspend() then calls
tb_ctl_stop() with the request in the queue:

  thunderbolt 0000:07:00.0: dangling request in request_queue
  WARNING: drivers/thunderbolt/ctl.c:760 at tb_ctl_stop+0x64/0xe0
  Workqueue: pm pm_runtime_work
   tb_domain_runtime_suspend
   nhi_runtime_suspend

and when the request times out:

  list_del corruption. prev->next should be ffff88c0843f1468, but was ffff88c08c1b95c8. (prev=ffff88c08c1b95c8)
  Workqueue: thunderbolt0 icm_handle_notification [thunderbolt]
   tb_cfg_request_dequeue
   tb_cfg_request_sync
   icm_request
   icm_ar_get_route
   icm_fr_device_connected
   icm_handle_notification

The software connection manager already holds the domain in
tb_handle_hotplug(). Do the same in icm_handle_notification().

Seen once on a ThinkPad X1 Carbon Gen 6 (Alpine Ridge) with a ThinkPad
Thunderbolt 3 Dock, when the dock was plugged in right after resume
from S3.

To reproduce it, I added a test-only 3 s delay after the first request
of each ICM event was queued, set the NHI autosuspend delay to 100 ms,
and plugged the dock in after everything had runtime suspended. The
NHI resume takes about 1.4 s, so the delay keeps the request queued
after the resume is done. Without this patch I got the warning and the
list corruption in 3 of 5 tries. With it, the control channel stayed
running in both of my 2 tries. Two tries isn't much, so please take
that part as a hint, not as proof.

I worked this out together with an AI assistant, Claude Code. It was
used for debugging, for reading the logs, and for writing the patch and
this text. I made the decisions, reviewed the code myself, and tested it
on my laptop.

Signed-off-by: André Jerleke <andre@nadox.se>
---
 drivers/thunderbolt/icm.c | 10 ++++++++++
 1 file changed, 10 insertions(+)

diff --git a/drivers/thunderbolt/icm.c b/drivers/thunderbolt/icm.c
index 3237ac54b..250dd5215 100644
--- a/drivers/thunderbolt/icm.c
+++ b/drivers/thunderbolt/icm.c
@@ -1755,6 +1755,13 @@ static void icm_handle_notification(struct work_struct *work)
 	struct tb *tb = n->tb;
 	struct icm *icm = tb_priv(tb);
 
+	/*
+	 * Keep the domain powered while the event is handled. The
+	 * handlers send requests to the ICM, and runtime suspend stops
+	 * the control channel under them.
+	 */
+	pm_runtime_get_sync(&tb->dev);
+
 	mutex_lock(&tb->lock);
 
 	/*
@@ -1793,6 +1800,9 @@ static void icm_handle_notification(struct work_struct *work)
 	kfree(n);
 
 	tb_domain_unregister_unplugged_xdomains(tb);
+
+	pm_runtime_mark_last_busy(&tb->dev);
+	pm_runtime_put_autosuspend(&tb->dev);
 }
 
 static void icm_handle_event(struct tb *tb, enum tb_cfg_pkg_type type,

---
base-commit: e0bc59811c86cfeacf85c25f794c5893504d4658
change-id: 20261215-icm-rpm-1a7e2c768f86

Best regards,
--  
André Jerleke <andre@nadox.se>

