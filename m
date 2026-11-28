From: TAKANO Mitsuhiro <takano32@gmail.com>
Date: Sat, 28 Nov 2026 22:29:21 +0000
Subject: [PATCH] staging: greybus: loopback: change async field type from
 int to u32
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261128-b4-greybus-loopback-async-type-v1-1-62d4f672376b@gmail.com>
X-B4-Tracking: v=1; b=H4sIAMBVC2sC/yXNQQ7CIBBG4as0s3YSwaYSr2JcAP5W1ABh2kbS9
 O6iLr/NeysJSoDQqVupYAkSUmxQu4783cYRHK7NpPd6UEobdj2PBdXNwq+UsrP+yVZq9DzVDD4
 YowZtLI7oqUVywS28f4Pz5W+Z3QN++lZp2z4CbCOiggAAAA==
X-Change-ID: 20261128-b4-greybus-loopback-async-type-3881628ae7e4
To: Bryan O'Donoghue <pure.logic@nexus-software.ie>, 
 Johan Hovold <johan@kernel.org>, Alex Elder <elder@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: greybus-dev@lists.linaro.org, linux-staging@lists.linux.dev, 
 linux-kernel@vger.kernel.org, TAKANO Mitsuhiro <takano32@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795904960; l=1577;
 i=takano32@gmail.com; s=20261128; h=from:subject:message-id;
 bh=hEIHRl+yDwUff6IBCu0V1F6pBTI5WLE8GFz/BWgIh9w=;
 b=3nMnKGx25fvIwZbHBMU0IY1wYVZ8/QXwesEghotsqeAXvR+4P+L0epQc2G6V7dPlW4RYgurNH
 R2RPGoo/hwLAL0tmq0RWeInaiMdkAVyleUW+rpxRoFanILFi95jESWK
X-Developer-Key: i=takano32@gmail.com; a=ed25519;
 pk=TRagOzwhUH617+mf3t6zOBDec87yxkHafrF76srBcI8=
X-Endpoint-Received: by B4 Relay for takano32@gmail.com/20261128 with auth_id=1682
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The sysfs attribute for async is defined with
gb_dev_loopback_rw_attr(async, u), which uses "%u" in both
sysfs_emit() and sscanf(..., &gb->async). However, struct gb_loopback
declares async as int rather than an unsigned type.

Change async to u32 to match the "%u" format specifier and the other
unsigned attributes in struct gb_loopback.

Signed-off-by: TAKANO Mitsuhiro <takano32@gmail.com>
---
Verification: compile-tested on x86_64 with CONFIG_GREYBUS_LOOPBACK=m
(make W=1 drivers/staging/greybus/loopback.o; 0 warnings) and checked
with scripts/checkpatch.pl --strict. Checked against linux-next
(next-20261127) and lore.kernel.org for duplicates. Not runtime-tested on
Greybus hardware.

The change and the changelog text were produced with an AI coding
assistant (Gemini) working from the tree; I reviewed the diff and the
reasoning, and I am responsible for the submission.
---
 drivers/staging/greybus/loopback.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/staging/greybus/loopback.c b/drivers/staging/greybus/loopback.c
index efc69c10c..02bd8261b 100644
--- a/drivers/staging/greybus/loopback.c
+++ b/drivers/staging/greybus/loopback.c
@@ -77,7 +77,7 @@ struct gb_loopback {
 	struct gb_loopback_stats gbphy_firmware_latency;
 
 	int type;
-	int async;
+	u32 async;
 	int id;
 	u32 size;
 	u32 iteration_max;

---
base-commit: f93eb7cfc4bfa5d46340f360873726e3e77f2365
change-id: 20261128-b4-greybus-loopback-async-type-3881628ae7e4

Best regards,
--  
TAKANO Mitsuhiro <takano32@gmail.com>

