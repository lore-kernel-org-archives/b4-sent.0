From: Suyuan Wang <shyckless@gmail.com>
Date: Tue, 15 Dec 2026 14:29:17 +0000
Subject: [PATCH v4] clk: mvebu: ap-cpu: fix missing clk_put() in
 ap_cpu_clock_probe()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-apcpu-clk-v4-1-ad083315be06@gmail.com>
X-B4-Tracking: v=1; b=H4sIAL1OIWsC/yXM0QpAMBSA4VfRubayhZZXkYs5Dg5ibUhp7264/
 Orvv8GTY/JQJTc4OtnztkbkaQI4mnUgwV00qEyVUslCGIv2ELjMAnWudCezlnoDsbeOer6+V93
 89kc7Ee7vAEJ4AF6BawNtAAAA
X-Change-ID: 20261215-apcpu-clk-c8428d10befa
To: sboyd@kernel.org, bmasney@redhat.com
Cc: grandmaster@al2klimov.de, jbrunet@baylibre.com, andrew@lunn.ch, 
 sebastian.hesselbarth@gmail.com, linux-clk@vger.kernel.org, 
 gregory.clement@bootlin.com, linux-arm-kernel@lists.infradead.org, 
 vulab@iscas.ac.cn, linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797344957; l=2880;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=FSZAJdl54QXdKP0X/sKXlldG3RLyW9U2hgA+TceRl/Y=;
 b=lx7X/tzr3efCkNGu4ffq4Y64Zfgbp7C3Hnc6D+vy0au565o7Ebu4tcVNAzElaerICNxDAoIlK
 3MEAmq0ELehCxrnmvhMUamNgnL1DKv9cpfwlFBw/T78p4b1kbiw5rug
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Wentao Liang <vulab@iscas.ac.cn>

The function ap_cpu_clock_probe() calls of_clk_get() to obtain a
reference to the parent clock for each CPU cluster, but it never
releases it with clk_put().  The returned clk is used only to read
the parent's name via __clk_get_name(), and the reference is leaked
on every successful cluster initialization as well as on the error
path when devm_clk_hw_register() fails.

Rather than adding clk_put() calls, replace the of_clk_get() +
__clk_get_name() pattern with of_clk_get_parent_name(), which is
the intended API for this use case and handles the reference
counting internally.  This matches the pattern already used by the
sibling drivers clk-cpu.c and clk-corediv.c.

Fixes: f756e362d938 ("clk: mvebu: add CPU clock driver for Armada 7K/8K")
Signed-off-by: Wentao Liang <vulab@iscas.ac.cn>
Reviewed-by: Brian Masney <bmasney@redhat.com>
[Suyuan Wang: rebased on next-20261211, no functional change]
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Brian asked for a version that applies upstream on 29 June, and I have
not seen one since, so I am sending it. Wentao is still the author.

v4: Rebase on next-20261211. The code change is the same as in v3, so I
    kept Brian's Reviewed-by.
v3: Replace incorrect Fixes tag.
v2: Replace of_clk_get() + __clk_get_name() with of_clk_get_parent_name()
    as suggested by Brian Masney, instead of adding clk_put() calls.

v3: https://lore.kernel.org/all/20260617014126.1716291-1-vulab@iscas.ac.cn/

Alexander Klimov sent a clk_put() version of the same fix in May:
https://lore.kernel.org/all/20260526184105.18962-1-grandmaster@al2klimov.de/

Compile tested on arm64 (W=1). I don't have the hardware.
---
 drivers/clk/mvebu/ap-cpu-clk.c | 8 +++-----
 1 file changed, 3 insertions(+), 5 deletions(-)

diff --git a/drivers/clk/mvebu/ap-cpu-clk.c b/drivers/clk/mvebu/ap-cpu-clk.c
index 467ecbb1a84f..ab7dd2e5ae54 100644
--- a/drivers/clk/mvebu/ap-cpu-clk.c
+++ b/drivers/clk/mvebu/ap-cpu-clk.c
@@ -287,7 +287,6 @@ static int ap_cpu_clock_probe(struct platform_device *pdev)
 		char *clk_name = "cpu-cluster-0";
 		struct clk_init_data init = {};
 		const char *parent_name;
-		struct clk *parent;
 		u64 cpu;
 
 		cpu = of_get_cpu_hwid(dn, 0);
@@ -303,13 +302,12 @@ static int ap_cpu_clock_probe(struct platform_device *pdev)
 		if (ap_cpu_data->hws[cluster_index])
 			continue;
 
-		parent = of_clk_get(np, cluster_index);
-		if (IS_ERR(parent)) {
-			dev_err(dev, "Could not get the clock parent\n");
+		parent_name = of_clk_get_parent_name(np, cluster_index);
+		if (!parent_name) {
+			dev_err(dev, "Could not get the clock parent name\n");
 			of_node_put(dn);
 			return -EINVAL;
 		}
-		parent_name =  __clk_get_name(parent);
 		clk_name[12] += cluster_index;
 		ap_cpu_clk[cluster_index].clk_name =
 			ap_cp_unique_name(dev, np->parent, clk_name);



