From: Mingjie Shen <shen497@purdue.edu>
Date: Thu, 10 Dec 2026 01:57:05 -0500
Subject: [PATCH 2/2] clk: ti: Remove the unused TI_CLK_CLKCTRL_COMPAT
 legacy naming
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-clk-ti-clkctrl-clkdm-oob-v1-2-3f06e4b26fa0@purdue.edu>
References: <20261210-clk-ti-clkctrl-clkdm-oob-v1-0-3f06e4b26fa0@purdue.edu>
In-Reply-To: <20261210-clk-ti-clkctrl-clkdm-oob-v1-0-3f06e4b26fa0@purdue.edu>
To: Tero Kristo <kristo@kernel.org>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Tony Lindgren <tony@atomide.com>
Cc: linux-omap@vger.kernel.org, linux-clk@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Mingjie Shen <shen497@purdue.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796885875; l=7153;
 i=shen497@purdue.edu; s=20261208; h=from:subject:message-id;
 bh=P0B/3hlahm22MX6J0kl245Uov57smqpDEpA3CpjBrek=;
 b=l3nhRnEt/aqzdYevlcI/lI1Hb4l+nxMynGWQFlsug6RYQIzODiTGNai6KTSEhdj3bV/vmLI1/
 N4ZRotSnyhxCrfWf+O/PgLd1ehmsaXtWImE5nB4zW9CUvwVFObbNsVS
X-Developer-Key: i=shen497@purdue.edu; a=ed25519;
 pk=rs2rPQlpawFh2T+3EKQj3jd+QRFMHIBWwdxiQd1iiCA=
X-Endpoint-Received: by B4 Relay for shen497@purdue.edu/20261208 with auth_id=1790
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 255584b13834 ("clk: ti: Stop using legacy clkctrl names for omap4
and 5") removed the only code that set TI_CLK_CLKCTRL_COMPAT, so the code
that tests the flag is dead. Remove the flag and that code from
clkctrl_get_clock_name(), _ti_omap4_clkctrl_setup() and
ti_dt_clocks_register().

The removed clkdm name code also overflowed its buffer. vsprintf() skips
the alphanumeric characters after %pOFn, so kasprintf("%pOFnxxx")
reserved no room for "xxx", and the strcat() of "clkdm" wrote 3 bytes
past the end.

No functional change.

Signed-off-by: Mingjie Shen <shen497@purdue.edu>
---
 drivers/clk/ti/clk.c     | 15 +----------
 drivers/clk/ti/clkctrl.c | 68 +++++++++++++-----------------------------------
 include/linux/clk/ti.h   |  1 -
 3 files changed, 19 insertions(+), 65 deletions(-)

diff --git a/drivers/clk/ti/clk.c b/drivers/clk/ti/clk.c
index efdb6ab4a5be..de82222ad5a7 100644
--- a/drivers/clk/ti/clk.c
+++ b/drivers/clk/ti/clk.c
@@ -156,7 +156,7 @@ static struct device_node *ti_find_clock_provider(const char *name)
 void __init ti_dt_clocks_register(struct ti_dt_clk oclks[])
 {
 	struct ti_dt_clk *c;
-	struct device_node *node, *parent, *child;
+	struct device_node *node;
 	struct clk *clk;
 	struct of_phandle_args clkspec;
 	char buf[64];
@@ -167,9 +167,6 @@ void __init ti_dt_clocks_register(struct ti_dt_clk oclks[])
 	int ret;
 	static bool clkctrl_nodes_missing;
 	static bool has_clkctrl_data;
-	static bool compat_mode;
-
-	compat_mode = ti_clk_get_features()->flags & TI_CLK_CLKCTRL_COMPAT;
 
 	for (c = oclks; c->node_name != NULL; c++) {
 		strcpy(buf, c->node_name);
@@ -194,16 +191,6 @@ void __init ti_dt_clocks_register(struct ti_dt_clk oclks[])
 			continue;
 
 		node = ti_find_clock_provider(buf);
-		if (num_args && compat_mode) {
-			parent = node;
-			child = of_get_child_by_name(parent, "clock");
-			if (!child)
-				child = of_get_child_by_name(parent, "clk");
-			if (child) {
-				of_node_put(parent);
-				node = child;
-			}
-		}
 
 		clkspec.np = node;
 		clkspec.args_count = num_args;
diff --git a/drivers/clk/ti/clkctrl.c b/drivers/clk/ti/clkctrl.c
index 2e4ff9f32803..6eedeb3e4934 100644
--- a/drivers/clk/ti/clkctrl.c
+++ b/drivers/clk/ti/clkctrl.c
@@ -250,13 +250,12 @@ static struct clk_hw *_ti_omap4_clkctrl_xlate(struct of_phandle_args *clkspec,
 /* Get clkctrl clock base name based on clkctrl_name or dts node */
 static const char * __init clkctrl_get_clock_name(struct device_node *np,
 						  const char *clkctrl_name,
-						  int offset, int index,
-						  bool legacy_naming)
+						  int offset, int index)
 {
 	char *clock_name;
 
 	/* l4per-clkctrl:1234:0 style naming based on clkctrl_name */
-	if (clkctrl_name && !legacy_naming) {
+	if (clkctrl_name) {
 		clock_name = kasprintf(GFP_KERNEL, "%s-clkctrl:%04x:%d",
 				       clkctrl_name, offset, index);
 		if (!clock_name)
@@ -267,16 +266,6 @@ static const char * __init clkctrl_get_clock_name(struct device_node *np,
 		return clock_name;
 	}
 
-	/* l4per:1234:0 old style naming based on clkctrl_name */
-	if (clkctrl_name)
-		return kasprintf(GFP_KERNEL, "%s_cm:clk:%04x:%d",
-				 clkctrl_name, offset, index);
-
-	/* l4per_cm:1234:0 old style naming based on parent node name */
-	if (legacy_naming)
-		return kasprintf(GFP_KERNEL, "%pOFn:clk:%04x:%d",
-				 np->parent, offset, index);
-
 	/* l4per-clkctrl:1234:0 style naming based on node name */
 	return kasprintf(GFP_KERNEL, "%pOFn:%04x:%d", np, offset, index);
 }
@@ -293,9 +282,7 @@ _ti_clkctrl_clk_register(struct omap_clkctrl_provider *provider,
 	struct omap_clkctrl_clk *clkctrl_clk;
 	int ret = 0;
 
-	init.name = clkctrl_get_clock_name(node, clkctrl_name, offset, bit,
-					   ti_clk_get_features()->flags &
-					   TI_CLK_CLKCTRL_COMPAT);
+	init.name = clkctrl_get_clock_name(node, clkctrl_name, offset, bit);
 
 	clkctrl_clk = kzalloc_obj(*clkctrl_clk);
 	if (!init.name || !clkctrl_clk) {
@@ -516,7 +503,6 @@ static void __init _ti_omap4_clkctrl_setup(struct device_node *node)
 	struct clk_hw_omap *hw;
 	struct clk *clk;
 	struct omap_clkctrl_clk *clkctrl_clk = NULL;
-	bool legacy_naming;
 	const char *clkctrl_name;
 	u32 addr;
 	int ret;
@@ -585,7 +571,6 @@ static void __init _ti_omap4_clkctrl_setup(struct device_node *node)
 
 	provider->base = of_iomap(node, 0);
 
-	legacy_naming = ti_clk_get_features()->flags & TI_CLK_CLKCTRL_COMPAT;
 	clkctrl_name = clkctrl_get_name(node);
 	if (clkctrl_name) {
 		provider->clkdm_name = kasprintf(GFP_KERNEL,
@@ -601,39 +586,23 @@ static void __init _ti_omap4_clkctrl_setup(struct device_node *node)
 	 * The code below can be removed when all clkctrl nodes use domain
 	 * specific compatible property and standard clock node naming
 	 */
-	if (legacy_naming) {
-		provider->clkdm_name = kasprintf(GFP_KERNEL, "%pOFnxxx", node->parent);
-		if (!provider->clkdm_name) {
-			kfree(provider);
-			return;
-		}
-
-		/*
-		 * Create default clkdm name, replace _cm from end of parent
-		 * node name with _clkdm
-		 */
-		provider->clkdm_name[strlen(provider->clkdm_name) - 2] = 0;
-	} else {
-		provider->clkdm_name = kasprintf(GFP_KERNEL, "%pOFn", node);
-		if (!provider->clkdm_name) {
-			kfree(provider);
-			return;
-		}
-
-		/*
-		 * Create default clkdm name, replace _clkctrl from end of
-		 * node name with _clkdm. Without the _clkctrl suffix, there
-		 * is no clkdm name.
-		 */
-		if (!strends(provider->clkdm_name, "clkctrl")) {
-			kfree(provider->clkdm_name);
-			provider->clkdm_name = NULL;
-			goto clkdm_found;
-		}
+	provider->clkdm_name = kasprintf(GFP_KERNEL, "%pOFn", node);
+	if (!provider->clkdm_name) {
+		kfree(provider);
+		return;
+	}
 
-		provider->clkdm_name[strlen(provider->clkdm_name) - 7] = 0;
+	/*
+	 * Create default clkdm name, replace _clkctrl from end of node name
+	 * with _clkdm. Without the _clkctrl suffix, there is no clkdm name.
+	 */
+	if (!strends(provider->clkdm_name, "clkctrl")) {
+		kfree(provider->clkdm_name);
+		provider->clkdm_name = NULL;
+		goto clkdm_found;
 	}
 
+	provider->clkdm_name[strlen(provider->clkdm_name) - 7] = 0;
 	strcat(provider->clkdm_name, "clkdm");
 
 	/* Replace any dash from the clkdm name with underscore */
@@ -685,8 +654,7 @@ static void __init _ti_omap4_clkctrl_setup(struct device_node *node)
 			init.flags |= CLK_SET_RATE_PARENT;
 
 		init.name = clkctrl_get_clock_name(node, clkctrl_name,
-						   reg_data->offset, 0,
-						   legacy_naming);
+						   reg_data->offset, 0);
 		if (!init.name)
 			goto cleanup;
 
diff --git a/include/linux/clk/ti.h b/include/linux/clk/ti.h
index 8b29cd7db15c..b5cde3522120 100644
--- a/include/linux/clk/ti.h
+++ b/include/linux/clk/ti.h
@@ -305,7 +305,6 @@ struct ti_clk_features {
 #define TI_CLK_DPLL4_DENY_REPROGRAM		BIT(1)
 #define TI_CLK_DISABLE_CLKDM_CONTROL		BIT(2)
 #define TI_CLK_ERRATA_I810			BIT(3)
-#define TI_CLK_CLKCTRL_COMPAT			BIT(4)
 #define TI_CLK_DEVICE_TYPE_GP			BIT(5)
 
 void ti_clk_setup_features(struct ti_clk_features *features);

-- 
2.56.0

