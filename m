From: Yong Zhang <zy349931@163.com>
Date: Mon, 14 Dec 2026 08:49:52 +0800
Subject: [PATCH v7 1/6] clk: skip used clocks before enabling their parents
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261214-rcg-v7-v7-1-b9e0a38adbf9@163.com>
References: <20261214-rcg-v7-v7-0-b9e0a38adbf9@163.com>
In-Reply-To: <20261214-rcg-v7-v7-0-b9e0a38adbf9@163.com>
To: konradybcio@kernel.org
Cc: Yong Zhang <zy349931@163.com>, linux-kernel@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797209393; l=12682;
 i=zy349931@163.com; s=20261214; h=from:subject:message-id;
 bh=ky9LncKpZvw1eUMmLJUNHWXScs/X227qiauoQVSW8ik=;
 b=F5pKPkuPMZLajOvC8TlHTbM+hvgrJoj2xLj8x7yYUeRojXSffUXkPMiwogZ8oslVOPOFa3Jy4
 LKyoHm9EbY5DjQE+w9KROxuSAqu9SevEEqLqa0sGbZ0wvzH0r9W2RYw
X-Developer-Key: i=zy349931@163.com; a=ed25519;
 pk=hK76ZUNMQCDoS1asHLzFDYD4z4nK3TOXKcb30dSPTVI=
X-Endpoint-Received: by B4 Relay for zy349931@163.com/20261214 with auth_id=1867
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

clk_disable_unused_subtree() enables the parent of every clock with
CLK_OPS_PARENT_ENABLE before it looks at the clock itself, and disables
it again afterwards.  That is wasted work for clocks that are in use, for
clocks marked CLK_IGNORE_UNUSED, and for clocks that cannot report their
state or cannot be gated at all, and it can fail for parents that are not
available yet: a DSI PHY PLL that has not been powered up cannot be
prepared, which leaves an unbalanced disable/unprepare behind.

Move the software checks before the parent handling so that only clocks
that are really looked at bring their parents up, and leave a clock alone
when its parent cannot be prepared.

Fixes: a4b3518d146f ("clk: core: support clocks which requires parents enable (part 1)")
Signed-off-by: Yong Zhang <zy349931@163.com>
---
 drivers/clk/clk.c                                  | 48 ++++++++++++++++------
 ...03a-clk-core-skip-parent-enable-when-off.msg.en | 19 +++++++++
 ...-core-skip-parent-enable-for-used-clocks.msg.en | 15 +++++++
 rcg7/0003c-drm-msm-dsi-reparent-after-phy.msg.en   | 25 +++++++++++
 ...-arm64-dts-qcom-drop-dsi-assigned-clocks.msg.en | 20 +++++++++
 ...ndings-msm-dsi-allow-runtime-reparenting.msg.en | 14 +++++++
 ...0003f-clk-qcom-dispcc-enable-rcg-parents.msg.en | 18 ++++++++
 send-apr-v7.sh                                     | 12 ++++++
 send-rcg-v6.sh                                     | 18 ++++++++
 9 files changed, 176 insertions(+), 13 deletions(-)

diff --git a/drivers/clk/clk.c b/drivers/clk/clk.c
index 4d2cc86bf..65b554882 100644
--- a/drivers/clk/clk.c
+++ b/drivers/clk/clk.c
@@ -1542,29 +1542,51 @@ static void __init clk_disable_unused_subtree(struct clk_core *core)
 {
 	struct clk_core *child;
 	unsigned long flags;
+	bool parent_on = false;
 
 	lockdep_assert_held(&prepare_lock);
 
 	hlist_for_each_entry(child, &core->children, child_node)
 		clk_disable_unused_subtree(child);
 
-	if (core->flags & CLK_OPS_PARENT_ENABLE)
-		clk_core_prepare_enable(core->parent);
-
 	flags = clk_enable_lock();
 
-	if (core->enable_count)
-		goto unlock_out;
+	/*
+	 * The parents are only needed for the gate operation below, so a
+	 * clock that is still in use, or that is explicitly ignored, must
+	 * not wake them up.
+	 */
+	if (core->enable_count || (core->flags & CLK_IGNORE_UNUSED)) {
+		clk_enable_unlock(flags);
+		return;
+	}
 
-	if (core->flags & CLK_IGNORE_UNUSED)
-		goto unlock_out;
+	clk_enable_unlock(flags);
 
 	/*
-	 * some gate clocks have special needs during the disable-unused
-	 * sequence.  call .disable_unused if available, otherwise fall
-	 * back to .disable
+	 * A clock that cannot report whether it is enabled, or that cannot be
+	 * gated at all, has nothing to do in this pass; do not wake its
+	 * parent up for it.
 	 */
-	if (clk_core_is_enabled(core)) {
+	if (!core->ops->is_enabled ||
+	    (!core->ops->disable_unused && !core->ops->disable))
+		return;
+
+	if (core->flags & CLK_OPS_PARENT_ENABLE) {
+		if (clk_core_prepare_enable(core->parent))
+			return;
+
+		parent_on = true;
+	}
+
+	flags = clk_enable_lock();
+
+	if (!core->enable_count && clk_core_is_enabled(core)) {
+		/*
+		 * some gate clocks have special needs during the
+		 * disable-unused sequence.  call .disable_unused if
+		 * available, otherwise fall back to .disable
+		 */
 		trace_clk_disable(core);
 		if (core->ops->disable_unused)
 			core->ops->disable_unused(core->hw);
@@ -1573,9 +1595,9 @@ static void __init clk_disable_unused_subtree(struct clk_core *core)
 		trace_clk_disable_complete(core);
 	}
 
-unlock_out:
 	clk_enable_unlock(flags);
-	if (core->flags & CLK_OPS_PARENT_ENABLE)
+
+	if (parent_on)
 		clk_core_disable_unprepare(core->parent);
 }
 
diff --git a/rcg7/0003a-clk-core-skip-parent-enable-when-off.msg.en b/rcg7/0003a-clk-core-skip-parent-enable-when-off.msg.en
new file mode 100644
index 000000000..ce6066fdf
--- /dev/null
+++ b/rcg7/0003a-clk-core-skip-parent-enable-when-off.msg.en
@@ -0,0 +1,19 @@
+clk: don't enable parents when reparenting an orphan clock
+
+clk_core_reparent_orphans_nolock() uses __clk_set_parent_before() and
+__clk_set_parent_after() to migrate the prepare and enable counts of an
+orphan clock to its newly found parent.  No clock op runs there, the
+hardware mux is not touched, yet the helpers enable and disable the old
+and the new parent when CLK_OPS_PARENT_ENABLE is set.
+
+That is unnecessary and can fail: the parent may be a PHY PLL that has
+not been initialised yet, so clk_core_prepare_enable() returns an error
+and the matching disable then warns about an unbalanced refcount.
+
+Only enable the parents when the mux is really changed and leave the
+orphan path to the prepare and enable count migration.
+
+Tested on the Xiaomi Pad 6S Pro (sm8550): the DSI PHY PLL is no longer
+prepared during the orphan reparent.
+
+Fixes: 99652a469df1 ("clk: migrate the count of orphaned clocks at init")
diff --git a/rcg7/0003b-clk-core-skip-parent-enable-for-used-clocks.msg.en b/rcg7/0003b-clk-core-skip-parent-enable-for-used-clocks.msg.en
new file mode 100644
index 000000000..670d656c0
--- /dev/null
+++ b/rcg7/0003b-clk-core-skip-parent-enable-for-used-clocks.msg.en
@@ -0,0 +1,15 @@
+clk: skip used clocks before enabling their parents
+
+clk_disable_unused_subtree() enables the parent of every clock with
+CLK_OPS_PARENT_ENABLE before it looks at the clock itself, and disables
+it again afterwards.  That is wasted work for clocks that are in use, for
+clocks marked CLK_IGNORE_UNUSED, and for clocks that cannot report their
+state or cannot be gated at all, and it can fail for parents that are not
+available yet: a DSI PHY PLL that has not been powered up cannot be
+prepared, which leaves an unbalanced disable/unprepare behind.
+
+Move the software checks before the parent handling so that only clocks
+that are really looked at bring their parents up, and leave a clock alone
+when its parent cannot be prepared.
+
+Fixes: a4b3518d146f ("clk: core: support clocks which requires parents enable (part 1)")
diff --git a/rcg7/0003c-drm-msm-dsi-reparent-after-phy.msg.en b/rcg7/0003c-drm-msm-dsi-reparent-after-phy.msg.en
new file mode 100644
index 000000000..3459383f4
--- /dev/null
+++ b/rcg7/0003c-drm-msm-dsi-reparent-after-phy.msg.en
@@ -0,0 +1,25 @@
+drm/msm/dsi: reparent the DISPCC link clocks at runtime
+
+The DISPCC byte and pixel RCGs can only be reparented to the DSI PHY
+PLLs while the PLLs are running, and the PLLs are held in reset until
+they are prepared.  The device tree assigns the parents at probe time,
+when the PHY is still off, so the mux update cannot complete and the RCG
+keeps its previous parent.  Rate changes then fail with:
+
+  disp_cc_mdss_pclk0_clk_src: rcg didn't update its configuration.
+  disp_cc_mdss_byte0_clk_src: rcg didn't update its configuration.
+
+Move the reparenting to dsi_link_clk_set_rate_6g().  The RCGs are marked
+with CLK_OPS_PARENT_ENABLE, so the clock framework enables the PLL around
+the mux update and around the later rate changes, after programming the
+PLL itself.  The clocks are fetched optionally, so platforms that still
+use assigned-clock-parents are not affected; the v2.9 and v2.10 hosts
+check that all four clocks are present.
+
+A bonded DSI slave is clocked by the PLLs of the clock master.  Its
+device tree points the PLL clocks at the master PHY, so no cross-host
+pointer is needed.
+
+Tested on the Xiaomi Pad 6S Pro (sm8550), which uses bonded DSI: the
+display comes up, the RCG update messages are gone and no PLL lock
+failure is logged.
diff --git a/rcg7/0003d-arm64-dts-qcom-drop-dsi-assigned-clocks.msg.en b/rcg7/0003d-arm64-dts-qcom-drop-dsi-assigned-clocks.msg.en
new file mode 100644
index 000000000..2ef523ef4
--- /dev/null
+++ b/rcg7/0003d-arm64-dts-qcom-drop-dsi-assigned-clocks.msg.en
@@ -0,0 +1,20 @@
+arm64: dts: qcom: reparent the DSI link clocks at runtime
+
+The DISPCC byte and pixel RCGs are reparented at runtime now, after the
+DSI PHY PLLs have been enabled, because the mux update cannot complete
+while the PLLs are off.  Drop the assigned-clock-parents from the DSI
+nodes of sm8550, sm8650 and sar2130p and pass the PHY PLL clocks and the
+RCG clocks to the DSI host instead.
+
+The bonded dual-DSI board that pointed the slave's link clocks at the
+master PHY (sm8650-ayaneo-pocket-s2) provides the master PHY PLL clocks
+for its slave host now, which the DSI driver picks up through the
+per-host clocks.
+
+The new device trees need a kernel with the runtime reparenting: an older
+kernel ignores the additional clocks and, without the
+assigned-clock-parents, leaves the RCGs on their reset parent.  The DTB
+and the kernel are built and shipped together.
+
+Tested on the Xiaomi Pad 6S Pro (sm8550): the display and its clocks
+work as before.
diff --git a/rcg7/0003e-dt-bindings-msm-dsi-allow-runtime-reparenting.msg.en b/rcg7/0003e-dt-bindings-msm-dsi-allow-runtime-reparenting.msg.en
new file mode 100644
index 000000000..c8e62b4b6
--- /dev/null
+++ b/rcg7/0003e-dt-bindings-msm-dsi-allow-runtime-reparenting.msg.en
@@ -0,0 +1,14 @@
+dt-bindings: display/msm: dsi-controller: allow runtime reparenting
+
+The DSI hosts on sm8550, sm8650 and sar2130p can take the DISPCC byte and
+pixel source clocks plus the PHY PLL clocks, and reparent the source
+clocks once the PHY has been enabled.  Add those clocks as optional
+clocks for these compatibles.
+
+Both forms stay valid: the legacy six-clock form with
+assigned-clock-parents, and the new ten-clock form which does not need
+them.  The clocks property accepts exactly one of the two counts, so a
+partial list is rejected.
+
+The assigned-clocks description still applies to the legacy form, so it
+is left unchanged.
diff --git a/rcg7/0003f-clk-qcom-dispcc-enable-rcg-parents.msg.en b/rcg7/0003f-clk-qcom-dispcc-enable-rcg-parents.msg.en
new file mode 100644
index 000000000..79597f2f7
--- /dev/null
+++ b/rcg7/0003f-clk-qcom-dispcc-enable-rcg-parents.msg.en
@@ -0,0 +1,18 @@
+clk: qcom: dispcc-sm8550: enable byte/pixel RCG parents
+
+The byte and pixel RCGs use clk_byte2_ops and clk_pixel_ops, whose
+set_rate always waits for the hardware update bit.  That update cannot
+complete while the DSI PHY clock, the RCG parent, is off:
+
+  disp_cc_mdss_pclk0_clk_src: rcg didn't update its configuration.
+  disp_cc_mdss_byte0_clk_src: rcg didn't update its configuration.
+
+Mark the four RCGs with CLK_OPS_PARENT_ENABLE so the parent is enabled
+around rate changes, following the sm8750 fix (commit 0acf9e65a47d),
+and with CLK_IGNORE_UNUSED so that clk_disable_unused() leaves them and
+their PLLs alone when the display driver has not taken over yet.
+
+Tested on the Xiaomi Pad 6S Pro (sm8550): the messages are gone, no PLL
+lock failure occurs, and the display keeps working.
+
+Fixes: 90114ca11476 ("clk: qcom: add SM8550 DISPCC driver")
diff --git a/send-apr-v7.sh b/send-apr-v7.sh
new file mode 100755
index 000000000..6878bd241
--- /dev/null
+++ b/send-apr-v7.sh
@@ -0,0 +1,12 @@
+#!/bin/sh
+# 通过 kernel.org web endpoint 发送 apr v7（cover + apr + q6apm）
+set -e
+cd "$HOME/kb4" || exit 1
+git checkout b4/apr-v6
+
+echo "== sending apr v7 =="
+b4 send --use-web-endpoint \
+  --to andersson@kernel.org broonie@kernel.org srini@kernel.org \
+  --cc lgirdwood@gmail.com perex@perex.cz tiwai@suse.com \
+  --cc linux-arm-msm@vger.kernel.org --cc linux-sound@vger.kernel.org \
+  --cc linux-kernel@vger.kernel.org
diff --git a/send-rcg-v6.sh b/send-rcg-v6.sh
new file mode 100755
index 000000000..a8689106a
--- /dev/null
+++ b/send-rcg-v6.sh
@@ -0,0 +1,18 @@
+#!/bin/sh
+# 通过 kernel.org web endpoint 发送 rcg v6（cover + dsi driver + dts）
+set -e
+cd "$HOME/kb4" || exit 1
+git checkout b4/rcg-v6
+
+echo "== sending rcg v6 =="
+b4 send --use-web-endpoint \
+  --to robin.clark@oss.qualcomm.com lumag@kernel.org \
+  --to andersson@kernel.org --to konradybcio@kernel.org \
+  --cc dmitry.baryshkov@oss.qualcomm.com \
+  --cc abhinav.kumar@linux.dev --cc jesszhan0024@gmail.com \
+  --cc sean@poorly.run --cc marijn.suijten@somainline.org \
+  --cc airlied@gmail.com --cc simona@ffwll.ch \
+  --cc robh@kernel.org --cc krzk+dt@kernel.org --cc conor+dt@kernel.org \
+  --cc linux-arm-msm@vger.kernel.org --cc dri-devel@lists.freedesktop.org \
+  --cc freedreno@lists.freedesktop.org --cc devicetree@vger.kernel.org \
+  --cc linux-kernel@vger.kernel.org

-- 
2.56.1

