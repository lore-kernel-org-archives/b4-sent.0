From: Zijie Zhao <zzjas98@gmail.com>
Date: Tue, 01 Dec 2026 21:42:05 -0600
Subject: [PATCH] nbd: use sysfs_emit() in backend_show()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-kbug-l951-v1-1-71c8ab366542@gmail.com>
X-B4-Tracking: v=1; b=H4sIAIyTD2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwND3eyk0nTdHEtTQ12ztDTjJPPUVMOU1CQloPqCotS0zAqwWdGxEH5
 xaVJWanIJyACl2loAMiyWkm0AAAA=
X-Change-ID: 20261201-kbug-l951-6ff3b7ee1deb
To: Josef Bacik <josef@toxicpanda.com>, Jens Axboe <axboe@kernel.dk>
Cc: Prasanna Kumar Kalever <prasanna.kalever@redhat.com>, 
 Xiubo Li <xiubli@redhat.com>, Ming Lei <ming.lei@redhat.com>, 
 linux-block@vger.kernel.org, nbd@other.debian.org, 
 linux-kernel@vger.kernel.org, Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796182924; l=1770;
 i=zzjas98@gmail.com; s=20261126; h=from:subject:message-id;
 bh=uOHoe6Gztcf900UsUGm+xbVSY229t+GJoZDN3ozOiIk=;
 b=dcYg53Zias9RHCCPDuk4EC5oy8rtASaldeZUEdVAERZP/A4JQMTuhzH7mgrjKlQbzT1nh2XWs
 0IO8CKz59CfB/1hJpkiik67Ig5rDw+Yq30bQuFB3HcJkQ1e1fAXRpz+
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=JH1SXIjc6vLfCjl6NzH9q8FTNJnOj4FyHWYhz1uELOE=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261126 with auth_id=1645
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

backend_show() prints nbd->backend into the sysfs buffer with an
unbounded sprintf(). The string is a copy of the
NBD_ATTR_BACKEND_IDENTIFIER netlink attribute made by nla_strdup() in
nbd_genl_connect(), and the attribute policy is a plain NLA_STRING
without a length limit. With an identifier longer than PAGE_SIZE - 2
bytes, each time sysfs formats /sys/block/nbdX/backend by calling
backend_show(), it writes past the end of the PAGE_SIZE buffer that
sysfs passes to the show callback.

Use sysfs_emit(), which bounds the output to PAGE_SIZE.

Found by a static analysis tool.

The fix and this changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Fixes: 6497ef8df568 ("nbd: provide a way for userspace processes to identify device backends")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): drivers/block/nbd.o; no
  new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/block/nbd.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/block/nbd.c b/drivers/block/nbd.c
index b2b27f90a7ed..f213ccd69463 100644
--- a/drivers/block/nbd.c
+++ b/drivers/block/nbd.c
@@ -254,7 +254,7 @@ static ssize_t backend_show(struct device *dev,
 	struct gendisk *disk = dev_to_disk(dev);
 	struct nbd_device *nbd = disk->private_data;
 
-	return sprintf(buf, "%s\n", nbd->backend ?: "");
+	return sysfs_emit(buf, "%s\n", nbd->backend ?: "");
 }
 
 static const struct device_attribute backend_attr = {

---
base-commit: 348d25516523c3edfec477d56abde2b2491dbf9d
change-id: 20261201-kbug-l951-6ff3b7ee1deb

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

