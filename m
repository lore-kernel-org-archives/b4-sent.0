From: Zijie Zhao <zzjas98@gmail.com>
Date: Thu, 03 Dec 2026 17:29:25 -0600
Subject: [PATCH] firmware: arm_scmi: imx: Check syslog reply length against
 word count
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-kbug-l1808-v1-1-bc6587da52ca@gmail.com>
X-B4-Tracking: v=1; b=H4sIAFT7EWsC/yXMTQ5AMBBA4avIrDVpK+rnKmKhjBoEaRFJ4+6K5
 bd4z4NDS+igjDxYPMnRugSIOIJ2aBaDjLpgkFwqIXnCJn0YNouc56xIVaYbnqBUKYRgs9jT9c2
 q+rc79Ijt/h7gvh8CfB+9bgAAAA==
X-Change-ID: 20261203-kbug-l1808-9567ba03e265
To: Peng Fan <peng.fan@nxp.com>, Sudeep Holla <sudeep.holla@kernel.org>
Cc: Cristian Marussi <cristian.marussi@arm.com>, 
 Frank Li <Frank.Li@nxp.com>, Sascha Hauer <s.hauer@pengutronix.de>, 
 Pengutronix Kernel Team <kernel@pengutronix.de>, 
 Fabio Estevam <festevam@gmail.com>, Shawn Guo <shawnguo@kernel.org>, 
 arm-scmi@vger.kernel.org, imx@lists.linux.dev, 
 linux-arm-kernel@lists.infradead.org, Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796340565; l=1986;
 i=zzjas98@gmail.com; s=20261126; h=from:subject:message-id;
 bh=X4mFNMuHObTcQGUav9Xg86BFUuXQo0ejT1WFnAcJaDY=;
 b=AWvB9pCKIIClXa/aF9fDZJjNQFbZ6japazlbMutqZPDDLh3/fdowzp5Ji0TZCeCbiM15hwgDX
 NuDhfYsNnKDAoWQBfJYmW8z6e1kVULV48ppMGwz8d4RFRQu81HzaN9L
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=JH1SXIjc6vLfCjl6NzH9q8FTNJnOj4FyHWYhz1uELOE=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261126 with auth_id=1645
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

iter_misc_syslog_update_state() takes the number of returned words from
the SYSLOG_GET reply and the iterator then copies that many words from
the RX buffer without checking the reply length. A reply announcing more
words than it carries copies stale data, or memory past the RX buffer,
into the syslog dumped to debugfs. Reject such replies.

Found by a static analysis tool.

Fixes: 4fa62e80c7db ("firmware: arm_scmi: imx: Support getting syslog of MISC protocol")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The patch is against mainline. In linux-next the file has moved to
drivers/firmware/arm/scmi/vendors/imx/ by 49c49ca0c4d0 ("firmware: arm:
Group interface drivers under arm/"); the changed function is identical there.

The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/firmware/arm_scmi/vendors/imx/imx-sm-misc.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/firmware/arm_scmi/vendors/imx/imx-sm-misc.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/firmware/arm_scmi/vendors/imx/imx-sm-misc.c b/drivers/firmware/arm_scmi/vendors/imx/imx-sm-misc.c
index ed7499d72f19..ad338fc23f72 100644
--- a/drivers/firmware/arm_scmi/vendors/imx/imx-sm-misc.c
+++ b/drivers/firmware/arm_scmi/vendors/imx/imx-sm-misc.c
@@ -446,6 +446,10 @@ static int iter_misc_syslog_update_state(struct scmi_iterator_state *st,
 
 	st->num_returned = RETURNED(r->numlogflags);
 	st->num_remaining = REMAINING(r->numlogflags);
+
+	if (st->rx_len < sizeof(*r) + sizeof(r->syslog[0]) * st->num_returned)
+		return -EINVAL;
+
 	*p->size = st->desc_index + st->num_returned;
 
 	return 0;

---
base-commit: 007722b8211f7b34fdf21b1e6a9c32497633ea29
change-id: 20261203-kbug-l1808-9567ba03e265

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

