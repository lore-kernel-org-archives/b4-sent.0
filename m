From: Mingjie Shen <shen497@purdue.edu>
Date: Tue, 08 Dec 2026 00:49:19 -0500
Subject: [PATCH] clk: ti: composite: Use %pOFn for the component node name
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-clk-ti-composite-pofn-v1-1-5d9584d0746c@purdue.edu>
X-B4-Tracking: v=1; b=H4sIAF6aF2sC/yXMTQqDMBBA4avIrDugwQbpVUoXOk50+pOETBRBv
 Ltpu/wW7+2gnIQVbtUOiVdRCb6guVRAc+8nRhmLwdTGNqbukN4vzIIUPjGoZMYYnEd7Na5rh57
 YjlDamNjJ9vveH3/rMjyZ8ncGx3ECZTU3eHkAAAA=
X-Change-ID: 20261208-clk-ti-composite-pofn-652f84bace6d
To: Tero Kristo <kristo@kernel.org>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>
Cc: linux-omap@vger.kernel.org, linux-clk@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Mingjie Shen <shen497@purdue.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796708975; l=1151;
 i=shen497@purdue.edu; s=20261208; h=from:subject:message-id;
 bh=akn5HeTGfRINXOz77mNIhaDN4UzjruM4wt3H2dp7Qno=;
 b=7AFsfb57sCKHe8VXWByB0NM0w8mFDfnm//ldjvbxLUmwulAW1QDLBME1w+trFWW3wSnp75jXW
 7CtYf1vBJLdB2BNel59In7NT1sHj8jEj0wlZ6DtG+xukt9HPMqswB8s
X-Developer-Key: i=shen497@purdue.edu; a=ed25519;
 pk=rs2rPQlpawFh2T+3EKQj3jd+QRFMHIBWwdxiQd1iiCA=
X-Endpoint-Received: by B4 Relay for shen497@purdue.edu/20261208 with auth_id=1790
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit e665f029a283 ("clk: Convert to using %pOFn instead of
device_node.name") converted the parent node of this pr_debug() to
%pOFn, but left the component node printed with %s and its name
pointer. Convert it too.

Signed-off-by: Mingjie Shen <shen497@purdue.edu>
---
 drivers/clk/ti/composite.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/clk/ti/composite.c b/drivers/clk/ti/composite.c
index c379bbdae25a..c97d5e5202ec 100644
--- a/drivers/clk/ti/composite.c
+++ b/drivers/clk/ti/composite.c
@@ -128,8 +128,8 @@ static void __init _register_composite(void *user,
 
 		comp = _lookup_component(cclk->comp_nodes[i]);
 		if (!comp) {
-			pr_debug("component %s not ready for %pOFn, retry\n",
-				 cclk->comp_nodes[i]->name, node);
+			pr_debug("component %pOFn not ready for %pOFn, retry\n",
+				 cclk->comp_nodes[i], node);
 			if (!ti_clk_retry_init(node, hw,
 					       _register_composite))
 				return;

---
base-commit: 843d45aa0fe3ed801982ef30a7cc50be4dc5c390
change-id: 20261208-clk-ti-composite-pofn-652f84bace6d

Best regards,
--  
Mingjie Shen <shen497@purdue.edu>

