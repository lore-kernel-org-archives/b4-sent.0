From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 23 Dec 2026 00:33:05 -0600
Subject: [PATCH] nvmet: initialize the buffer in nvmet_ctrl_state_write()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-kbug-l3715-v1-1-4bc7141fa329@illinois.edu>
X-B4-Tracking: v=1; b=H4sIACBrK2sC/yXMQQ5AMBBA0avIrDXRURWuIhbUYBCkRSTi7orlW
 /x/gSPL5CAPLrB0sONl9pBhAKav5o4EN96AEWqJGIux3jsxxalMhMmaNEGdoaoU+GC11PL5zYr
 yt9vrgcz2HuC+HyvgH4puAAAA
X-Change-ID: 20261223-kbug-l3715-c9d7526924a4
To: Christoph Hellwig <hch@lst.de>, Sagi Grimberg <sagi@grimberg.me>, 
 Chaitanya Kulkarni <kch@nvidia.com>
Cc: Hannes Reinecke <hare@kernel.org>, Daniel Wagner <dwagner@suse.de>, 
 Keith Busch <kbusch@kernel.org>, linux-nvme@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798007584; l=1410;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=5emrQMTpTMt2DQ2JUNUkTUjO0rvB2APf0M4Ugz143eg=;
 b=zG/tNdIVHyH4iCx+KU+L6cw5635p+XNTvffxEyaV7AIwBH9rIxWTVvPXrzg9SjoxY9mysrppP
 QbN29coXddnBbVR/WuhyjfcxgL+69gVGdUyorh2+nPjoR1nIzG7zXrM
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nvmet_ctrl_state_write() copies count bytes into an on-stack buffer
and then compares 5 bytes against "fatal", so a write shorter than
5 bytes compares uninitialized stack contents. Zero-initialize the
buffer.

Found by a static analysis tool.

Fixes: 649fd41420a8 ("nvmet: add debugfs support")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/nvme/target/debugfs.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/nvme/target/debugfs.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/nvme/target/debugfs.c b/drivers/nvme/target/debugfs.c
index e85fe1d4c9f8..87d8fadb7bd6 100644
--- a/drivers/nvme/target/debugfs.c
+++ b/drivers/nvme/target/debugfs.c
@@ -101,7 +101,7 @@ static ssize_t nvmet_ctrl_state_write(struct file *file, const char __user *buf,
 {
 	struct seq_file *m = file->private_data;
 	struct nvmet_ctrl *ctrl = m->private;
-	char reset[16];
+	char reset[16] = {};
 
 	if (count >= sizeof(reset))
 		return -EINVAL;

---
base-commit: aa83af9da4f65d3b75e0c7c1012d1423918c45ce
change-id: 20261223-kbug-l3715-c9d7526924a4

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

