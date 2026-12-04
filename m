From: Manuel Janocha <manuel.janocha@amperfied.com>
Date: Fri, 04 Dec 2026 13:21:43 +0000
Subject: [PATCH net] net: ethernet: ti: am65-cpsw: check the ALE context
 allocation
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-am65-ale-context-nomem-v1-1-da25799409c5@amperfied.com>
X-B4-Tracking: v=1; b=H4sIAGa+EmsC/yWMQQrCMBQFr1L+2g9tNFG8inSRpK8aMT+SRCmU3
 t2oyxmYWakgBxQ6dytlvEMJSRoMu478zcoVHKbGpHplBtUf2Eaj2T7APknFUllSROQZ+uSOTk/
 G7qnFz4w5LL/xhQSVxr8sL3eHr98lbdsHnMZbGn8AAAA=
X-Change-ID: 20261204-am65-ale-context-nomem-fe58b7b5d6a3
To: Siddharth Vadapalli <s-vadapalli@ti.com>, 
 Roger Quadros <rogerq@kernel.org>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Vignesh Raghavendra <vigneshr@ti.com>
Cc: linux-omap@vger.kernel.org, netdev@vger.kernel.org, 
 Manuel Janocha <manuel.janocha@amperfied.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796390505; l=1544;
 i=manuel.janocha@amperfied.com; s=20261127; h=from:subject:message-id;
 bh=FnWAFH3D8QfYyFHfkLT5FiBmHObmaUCcsBSm4TrN40U=;
 b=K/B82jpqRARP1FLmMIDxb3ljiOUrdODkzQauKQjgcn9whPyNNalfElnp/vKIoQ3LuajvzWcbO
 kHJXkpbkydJAiZ/RSGMZP6rza7hAIoWVMPWy3l2Qt77DDpFIBHyl5Y4
X-Developer-Key: i=manuel.janocha@amperfied.com; a=ed25519;
 pk=DEqXiAa78UfHuuvMWJsylc0F41gl8N+i7WtqrDb4xCQ=
X-Endpoint-Received: by B4 Relay for manuel.janocha@amperfied.com/20261127 with auth_id=1666
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

am65_cpsw_nuss_probe() allocates the buffer for the ALE table that
suspend saves and resume restores, but does not check the result. If
the allocation fails, probe succeeds and the next system suspend
writes the ALE table through a NULL pointer in cpsw_ale_dump(), and
resume reads it back through the same pointer in cpsw_ale_restore().

Fail the probe with -ENOMEM instead.

Testing: compile-tested only (arm64, W=1).

Tooling: this patch was prepared with an AI coding assistant (Claude).

Fixes: 020b232f79e9 ("net: ethernet: ti: am65-cpsw: Fix hardware switch mode on suspend/resume")
Signed-off-by: Manuel Janocha <manuel.janocha@amperfied.com>
---
 drivers/net/ethernet/ti/am65-cpsw-nuss.c | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/drivers/net/ethernet/ti/am65-cpsw-nuss.c b/drivers/net/ethernet/ti/am65-cpsw-nuss.c
index 0ad614582244..08fa397b10ab 100644
--- a/drivers/net/ethernet/ti/am65-cpsw-nuss.c
+++ b/drivers/net/ethernet/ti/am65-cpsw-nuss.c
@@ -3639,6 +3639,11 @@ static int am65_cpsw_nuss_probe(struct platform_device *pdev)
 	common->ale_context = devm_kzalloc(dev,
 					   ale_entries * ALE_ENTRY_WORDS * sizeof(u32),
 					   GFP_KERNEL);
+	if (!common->ale_context) {
+		ret = -ENOMEM;
+		goto err_of_clear;
+	}
+
 	ret = am65_cpsw_init_cpts(common);
 	if (ret)
 		goto err_of_clear;

---
base-commit: 3c8881ee98069d3c8a1a0ad1fd6efd726e466297
change-id: 20261204-am65-ale-context-nomem-fe58b7b5d6a3

Best regards,
--  
Manuel Janocha <manuel.janocha@amperfied.com>

