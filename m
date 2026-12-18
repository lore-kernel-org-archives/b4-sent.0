From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Fri, 18 Dec 2026 15:48:23 +0000
Subject: [PATCH v2] scsi: ufs: core: Clear clki->enabled on clock enable
 rollback
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-ufshcd-clk-rollback-enabled-v2-1-0386b63a2954@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQ6CMAwA0F8hPdvEDWfUXzEctq5IZRlmFWNC+
 HeGHt/lLaBchBVuzQKFP6Iy5Qp7aIAGnx+MEqvBHu3ZWHPBudeBIlIasUwpBU8jcvYhccT26oI
 zxrYn56EOr8K9fH/7vftb5/Bkeu8lrOsGycApqH8AAAA=
X-Change-ID: 20261218-ufshcd-clk-rollback-enabled-395b5112345a
To: James.Bottomley@HansenPartnership.com, mkp@kernel.org
Cc: beanhuo@micron.com, linux-kernel@vger.kernel.org, stanleyjhu@google.com, 
 linux-scsi@vger.kernel.org, alim.akhtar@samsung.com, bvanassche@acm.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797608902; l=1707;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=BvS0dcFijWCG2XxmUUVwGDM2pxMC8JBEShB4brKc2ZY=;
 b=6+PuY90du7yAPVZNs0ER396ZrWWK6Lcnwn4AC2sWPN+Q5YOu+etBcnUurxTs/qx6SodIQB5tI
 p6dQBerJk6YA1DYJICo5EN+lVr81odIiROsuzveowV9jobfW7QsbpL/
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

Fixes: c6e79dacd86f ("ufs: Add clock initialization support")
Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
Changes in v2:
- Add Fixes: c6e79dacd86f ("ufs: Add clock initialization support").
- Link to v1: https://lore.kernel.org/r/20261218-ufshcd-clk-rollback-enabled-v1-1-ab2166632ab6@gmail.com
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
base-commit: d2c42cf1d03f6eea545bb4b6c579664871fb27f3
change-id: 20261218-ufshcd-clk-rollback-enabled-395b5112345a

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

