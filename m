From: TAKANO Mitsuhiro <takano32@gmail.com>
Date: Sat, 28 Nov 2026 23:05:34 +0000
Subject: [PATCH] scsi: wd719x: avoid dereferencing list head in
 wd719x_interrupt()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261128-b4-scsi-wd719x-list-head-v1-1-6ff35c5e74ce@gmail.com>
X-B4-Tracking: v=1; b=H4sIAD1eC2sC/yXMTQ6CMBBA4auQWTMJrcjfVYiLtjPKGAKkA0pCu
 LtVl9/ivQOUo7BClx0Q+SUq85Rg8gzC4KYHo1Ay2MJWxtgGfYkaVPBNtWl3HEVXHNgRtr5wRLU
 rr9UFUr5Evsv+W/e3v3XzTw7r9wfn+QFnZsBLfAAAAA==
X-Change-ID: 20261128-b4-scsi-wd719x-list-head-9b0add7a4563
To: "James E.J. Bottomley" <James.Bottomley@HansenPartnership.com>, 
 "Martin K. Petersen" <mkp@kernel.org>
Cc: linux-scsi@vger.kernel.org, linux-kernel@vger.kernel.org, 
 TAKANO Mitsuhiro <takano32@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795907133; l=1857;
 i=takano32@gmail.com; s=20261128; h=from:subject:message-id;
 bh=Piz82NwIi82FwYZIUV8NT4tix/RqUYrqH2hl0ourqi4=;
 b=4IrzDisQplDHiQTyFmS5zr6h7B46iDi+czpdC/uqT5CIbufE5fbBOtSGt4gIYhd0KuNDJDeLB
 VuwZgysOuaXBrN8DiVfrg5KvwIxvWL1rzd70t6G+sjbPgYy4BMbtAbf
X-Developer-Key: i=takano32@gmail.com; a=ed25519;
 pk=TRagOzwhUH617+mf3t6zOBDec87yxkHafrF76srBcI8=
X-Endpoint-Received: by B4 Relay for takano32@gmail.com/20261128 with auth_id=1682
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In wd719x_interrupt(), if SCB_out does not match any entry in
wd->active_scbs, the list_for_each_entry() loop terminates with scb
pointing to the list head rather than a valid struct wd719x_scb. The
subsequent check 'if (SCB_out == scb->phys)' then dereferences an
invalid type-confused pointer.

Use !list_entry_is_head() to verify that a matching SCB was found before
calling wd719x_interrupt_SCB().

Fixes: 48a310300663 ("wd719x: Introduce Western Digital WD7193/7197/7296 PCI SCSI card driver")
Signed-off-by: TAKANO Mitsuhiro <takano32@gmail.com>
---
Verification: compile-tested on x86_64 with CONFIG_SCSI_WD719X=m
(make W=1 drivers/scsi/wd719x.o; 0 warnings) and checked with
scripts/checkpatch.pl --strict. Checked against linux-next (next-20261127)
and lore.kernel.org for duplicates. Not runtime-tested on WD719x hardware.

The change and the changelog text were produced with an AI coding
assistant (Gemini) working from the tree; I reviewed the diff and the
reasoning, and I am responsible for the submission.
---
 drivers/scsi/wd719x.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/scsi/wd719x.c b/drivers/scsi/wd719x.c
index 85cf6c9d2..2f9a390d0 100644
--- a/drivers/scsi/wd719x.c
+++ b/drivers/scsi/wd719x.c
@@ -689,7 +689,7 @@ static irqreturn_t wd719x_interrupt(int irq, void *dev_id)
 			list_for_each_entry(scb, &wd->active_scbs, list)
 				if (SCB_out == scb->phys)
 					break;
-			if (SCB_out == scb->phys)
+			if (!list_entry_is_head(scb, &wd->active_scbs, list))
 				wd719x_interrupt_SCB(wd, regs, scb);
 			else
 				dev_err(&wd->pdev->dev, "card returned invalid SCB pointer\n");

---
base-commit: f93eb7cfc4bfa5d46340f360873726e3e77f2365
change-id: 20261128-b4-scsi-wd719x-list-head-9b0add7a4563

Best regards,
--  
TAKANO Mitsuhiro <takano32@gmail.com>

