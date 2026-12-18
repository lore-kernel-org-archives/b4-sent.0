From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Fri, 18 Dec 2026 15:22:03 +0000
Subject: [PATCH] scsi: ufs: core: Clear clki->enabled on clock enable
 rollback
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-ufshcd-clk-rollback-enabled-v1-1-ab2166632ab6@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQrCMAwA0F8ZORtYy3Dir4iHJs1cXOmk2UQY+
 /dVPb7L28CkqBhcmw2KvNV0zhXu1ACPIT8ENVaDb/3ZeXfBdbCRI3KasMwpUeAJJQdKEjF2nrh
 n6VuKUIdXkUE/v/12/9tWegov3xL2/QBnkjzpfwAAAA==
X-Change-ID: 20261218-ufshcd-clk-rollback-enabled-d42bc7ce70bd
To: mkp@kernel.org, James.Bottomley@HansenPartnership.com
Cc: stanleyjhu@google.com, linux-scsi@vger.kernel.org, 
 linux-kernel@vger.kernel.org, beanhuo@micron.com, bvanassche@acm.org, 
 alim.akhtar@samsung.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797607322; l=1515;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=msUsRRBOFjNZq1FuPaRJwuHgjLByUtIPKXhyPL8CFWw=;
 b=GbycPu+HaDYhO2iXReaFhhl1AShncWPdurXI8KH51802lrRLbZwimTdxbMaXp35mvFyV3cuuC
 ZfuV96Wtd5IA6OJ8/eNFDZgfnj330MfusozAjbad4csmfKQZPmHZ540
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In ufshcd_setup_clocks(), if clk_prepare_enable() fails partway through
the clock list, the error path disables and unprepares all previously
enabled clocks but leaves clki->enabled set to true.

As a result, subsequent clock disable calls will disable those clocks a
second time, causing clock enable count underflow warnings, while
subsequent enable calls will skip re-enabling them.

Clear clki->enabled after calling clk_disable_unprepare() in the rollback
loop.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
scsi: ufs: core: Clear clki->enabled on clock enable rollback
---
 drivers/ufs/core/ufshcd.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/ufs/core/ufshcd.c b/drivers/ufs/core/ufshcd.c
index c9b2eef..bc24451 100644
--- a/drivers/ufs/core/ufshcd.c
+++ b/drivers/ufs/core/ufshcd.c
@@ -9955,8 +9955,10 @@ static int ufshcd_setup_clocks(struct ufs_hba *hba, bool on)
 out:
 	if (ret) {
 		list_for_each_entry(clki, head, list) {
-			if (!IS_ERR_OR_NULL(clki->clk) && clki->enabled)
+			if (!IS_ERR_OR_NULL(clki->clk) && clki->enabled) {
 				clk_disable_unprepare(clki->clk);
+				clki->enabled = false;
+			}
 		}
 	} else if (!ret && on && hba->clk_gating.is_initialized) {
 		scoped_guard(spinlock_irqsave, &hba->clk_gating.lock)

---
base-commit: e6507b9e08e144a447e505d68e65688e62ea1595
change-id: 20261218-ufshcd-clk-rollback-enabled-d42bc7ce70bd

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

