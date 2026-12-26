From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:47:40 +0000
Subject: [PATCH] scsi: ufs: exynos: Access HCI registers only while
 core_clk is enabled
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-scsi-ufs-exynos-clk-order-v1-1-9bb8213f1551@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2NWw6CMBQFt0L67U1oqbRhK4aPPm61KlR7wWAIe
 7eKn5PMmbMywhyRWFetLOMrUkxjAX6omLuY8YwQfWEmatFyIVogRxHmQIDLe0wE7n6DlD1mQC6
 VboLRXnFW9o+MIS6/9qnfmWZ7RTd9g38j43Mup9OuMWsIwaVhiFNX1U5Yp1CpoI0s70ffetMoU
 0tdKKDyXloUkvXb9gF7A8FNyQAAAA==
X-Change-ID: 20261226-scsi-ufs-exynos-clk-order-e14783fa8d71
To: alim.akhtar@samsung.com, James.Bottomley@HansenPartnership.com, 
 peter.griffin@linaro.org, mkp@kernel.org
Cc: linux-kernel@vger.kernel.org, bvanassche@acm.org, 
 linux-scsi@vger.kernel.org, linux-samsung-soc@vger.kernel.org, 
 stanleyjhu@google.com, beanhuo@micron.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285659; l=3342;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=8fEqYdyB7wChchyjrICxrgHmpWzcxG0tWPe84G9ZVR8=;
 b=vo6jv6dDbPUzCvCzKI8VBVG7rzVOlxtrMXXuTgL38rTO22OzXhJLUCqPfYhOhB3VE7o6ZCe4j
 /NLR9pB1POJAT1zTJEeU8UevdniwKEYAPyl8daOigbRYIeCPaj14aBg
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ufshcd_setup_clocks() invokes ufshcd_vops_setup_clocks(..., PRE_CHANGE)
before enabling clocks on power-up and POST_CHANGE after disabling
clocks on power-down. exynos_ufs_setup_clocks() currently touches
vs_hci MMIO registers (HCI_CLKSTOP_CTRL 0xb0 and HCI_MISC 0xb4) during
on/PRE_CHANGE and !on/POST_CHANGE, i.e., while core_clk is gated off.

On platforms such as gs101 where the UFS clocks are marked
CLK_IS_CRITICAL, the unclocked accesses are masked. On Exynos7,
ACLK_UFS20_LINK and SCLK_UFSUNIPRO20_USER are real hardware gates, so
unclocked HCI MMIO can hang or fault. Peer drivers (ufs-mediatek and
ufs-qcom) and Samsung's universal7420 vendor driver all run HCI
register updates while the core clock is enabled.

Switch exynos_ufs_setup_clocks() to on/POST_CHANGE and !on/PRE_CHANGE,
update the direct call in exynos_ufs_pre_link() to POST_CHANGE, and
guard the callback with exynos_ufs_core_clk_enabled() so remove/error
cleanup after a failed resume from runtime suspend does not touch
unclocked HCI registers.

Fixes: 55f4b1f73631 ("scsi: ufs: ufs-exynos: Add UFS host support for Exynos SoCs")
Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
scsi: ufs: exynos: Access HCI registers only while core_clk is enabled
---
 drivers/ufs/host/ufs-exynos.c | 25 +++++++++++++++++++++----
 1 file changed, 21 insertions(+), 4 deletions(-)

diff --git a/drivers/ufs/host/ufs-exynos.c b/drivers/ufs/host/ufs-exynos.c
index 265e014..56e81ae 100644
--- a/drivers/ufs/host/ufs-exynos.c
+++ b/drivers/ufs/host/ufs-exynos.c
@@ -1108,19 +1108,36 @@ static void exynos_ufs_config_intr(struct exynos_ufs *ufs, u32 errs, u8 index)
 	}
 }
 
+static bool exynos_ufs_core_clk_enabled(struct ufs_hba *hba)
+{
+	struct ufs_clk_info *clki;
+
+	list_for_each_entry(clki, &hba->clk_list_head, list) {
+		if (!strcmp(clki->name, "core_clk"))
+			return clki->enabled;
+	}
+
+	return false;
+}
+
 static int exynos_ufs_setup_clocks(struct ufs_hba *hba, bool on,
 				   enum ufs_notify_change_status status)
 {
 	struct exynos_ufs *ufs = ufshcd_get_variant(hba);
 
-	if (!ufs)
+	/*
+	 * Remove/error cleanup can call setup_clocks(false) after runtime
+	 * suspend already disabled core_clk.
+	 */
+	if (!ufs || !exynos_ufs_core_clk_enabled(hba))
 		return 0;
 
-	if (on && status == PRE_CHANGE) {
+	/* HCI registers are accessible only while core_clk is enabled. */
+	if (on && status == POST_CHANGE) {
 		if (ufs->opts & EXYNOS_UFS_OPT_BROKEN_AUTO_CLK_CTRL)
 			exynos_ufs_disable_auto_ctrl_hcc(ufs);
 		exynos_ufs_ungate_clks(ufs);
-	} else if (!on && status == POST_CHANGE) {
+	} else if (!on && status == PRE_CHANGE) {
 		exynos_ufs_gate_clks(ufs);
 		if (ufs->opts & EXYNOS_UFS_OPT_BROKEN_AUTO_CLK_CTRL)
 			exynos_ufs_enable_auto_ctrl_hcc(ufs);
@@ -1139,7 +1156,7 @@ static int exynos_ufs_pre_link(struct ufs_hba *hba)
 	exynos_ufs_config_intr(ufs, DFES_DEF_L4_ERRS, UNIPRO_L4);
 	exynos_ufs_set_unipro_pclk_div(ufs);
 
-	exynos_ufs_setup_clocks(hba, true, PRE_CHANGE);
+	exynos_ufs_setup_clocks(hba, true, POST_CHANGE);
 
 	/* unipro */
 	exynos_ufs_config_unipro(ufs);

---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261226-scsi-ufs-exynos-clk-order-e14783fa8d71

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

