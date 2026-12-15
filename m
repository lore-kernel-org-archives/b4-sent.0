From: Zijie Zhao <zzjas98@gmail.com>
Date: Tue, 15 Dec 2026 14:13:38 -0600
Subject: [PATCH] platform/raspberrypi: vchiq: Return NULL from failed
 closed service lookup
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-kbug-l2479-v1-1-6897a26ca653@gmail.com>
X-B4-Tracking: v=1; b=H4sIAHGfIWsC/yXMQQ5AMBBA0avIrDXRiVCuIhZtDQZBWkQi7q5Yv
 sX/F3hyTB7K6AJHB3te5gAZR2B7PXckuAkGTDCTKFMxmr0TE6Z5IXLbqNYo1FJZCMHqqOXzm1X
 1b7+bgez2HuC+HzJVM7FuAAAA
X-Change-ID: 20261214-kbug-l2479-7cd8fb82a18c
To: Florian Fainelli <florian.fainelli@broadcom.com>
Cc: Broadcom internal kernel review list <bcm-kernel-feedback-list@broadcom.com>, 
 Marcelo Diop-Gonzalez <marcgonzalez@google.com>, 
 linux-rpi-kernel@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797365617; l=1681;
 i=zzjas98@gmail.com; s=20261209; h=from:subject:message-id;
 bh=nL2H98MGmMm3maCcax+iajOtjgmqntaXJR3TsOMOTZM=;
 b=Db2o+2cGR9PSODffoJ/k6ENfuwsbrlr/h6JHJH5VEE+EIuhqGZzj/66nzzjjCbyaCVvo1zUb3
 Tpiri88Bt1gACSDlenkCiBYuCf6xf5Tidi7EQa5snloeXJW7tnYNYDK
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=HjBxYGLAafapgD/ZkFAPuZPQft4Em3KsG+24pbfhdm4=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261209 with auth_id=1816
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

find_closed_service_for_instance() returns the service without taking
a reference when the lookup fails. VCHIQ_IOC_CLOSE_DELIVERED then drops
a reference it never acquired, which can lead to a use-after-free.
Return NULL on failure.

Found by a static analysis tool.

Fixes: 3c27a36f2711 ("staging: vc04_services: use kref + RCU to reference count services")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/platform/raspberrypi/vchiq-interface/vchiq_core.o
  drivers/platform/raspberrypi/vchiq-interface/vchiq_dev.o; no new
  warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/platform/raspberrypi/vchiq-interface/vchiq_core.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/platform/raspberrypi/vchiq-interface/vchiq_core.c b/drivers/platform/raspberrypi/vchiq-interface/vchiq_core.c
index 48d6b1d74329..ae6372a26c8a 100644
--- a/drivers/platform/raspberrypi/vchiq-interface/vchiq_core.c
+++ b/drivers/platform/raspberrypi/vchiq-interface/vchiq_core.c
@@ -312,7 +312,7 @@ find_closed_service_for_instance(struct vchiq_instance *instance, unsigned int h
 	}
 	rcu_read_unlock();
 	dev_dbg(instance->state->dev, "core: Invalid service handle 0x%x\n", handle);
-	return service;
+	return NULL;
 }
 
 struct vchiq_service *

---
base-commit: 2074f453059e57b2dd8fab13757aaf71cebcd028
change-id: 20261214-kbug-l2479-7cd8fb82a18c

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

