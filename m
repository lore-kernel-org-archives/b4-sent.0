From: Dawid Czaja <czaja52@gmail.com>
Date: Sun, 06 Dec 2026 12:16:11 +0100
Subject: [PATCH net] net: phy: air_en8811h: keep CKO enabled on first PHY
 attach
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-en8811h-cko-v1-1-1b3c7d84c09b@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWMwQqDMBAFf0Xe2YAb0Yq/UjzouqnbQiyJiiD+u
 7E9zsDMgShBJaLNDgTZNOrsE1Cegafev8TomBi2sDXZojbim4ZoMvyZDfPDVXakwZUlUvEN4nT
 /3Z7wsqD7y7gOb+Hl/uA8L3ppi9J0AAAA
X-Change-ID: 20261206-en8811h-cko-cc7f52d1bf33
To: Andrew Lunn <andrew@lunn.ch>, Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, Lucien Jheng <lucienzx159@gmail.com>, 
 =?utf-8?q?Bj=C3=B8rn_Mork?= <bjorn@mork.no>, 
 Dawid Czaja <czaja52@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796555772; l=3484;
 i=czaja52@gmail.com; s=20261206; h=from:subject:message-id;
 bh=tc1CCnUYvVTq2C4vXoLR+UeuolLPMA4jlKfhSxS0kSA=;
 b=2oGUearqal5uAfVbFjnR+n87xIkz+HtK+kLwl4jRFn//Z7+9pYPf49qs+TdWaVSjEPcrLJVu/
 2tdjZQRGZ5GDGBle8OUX9HHNQsZ17RbRbui9b7bFSJ/menJ6ZPnpPvf
X-Developer-Key: i=czaja52@gmail.com; a=ed25519;
 pk=qSPf+kCeNzGA4u2826SQnm52MisXwixIIYOVeW2J54w=
X-Endpoint-Received: by B4 Relay for czaja52@gmail.com/20261206 with auth_id=1763
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

en8811h_resume() calls the global clk_restore_context() and
en8811h_suspend() calls clk_save_context(). phy_attach_direct() resumes
the PHY unconditionally, so on the first attach clk_restore_context()
runs before any clk_save_context(). priv->cko_is_enabled is still 0 at
that point and the restore_context op gates CKO. Since the restore
walks every registered clock, attaching one PHY gates CKO on all
EN8811H and AN8811HB in the system.

On boards where CKO of one PHY clocks another chip, that clock
disappears as soon as the first port is brought up. One example is
the Zyxel EE3301-00, where the vendor firmware keeps CKO of the PHY at
address 0xd enabled.

Initialise the saved state from the hardware before the clock is
registered, so a restore without a prior save keeps CKO as it is.

The root cause analysis, the change and this changelog were prepared
with the help of an AI assistant (Claude, Anthropic).

Fixes: 6b9c9def95cb ("net: phy: air_en8811h: Introduce resume/suspend and clk_restore_context to ensure correct CKO settings after network interface reinitialization.")
Fixes: 0a55766b7711 ("net: phy: air_en8811h: Add clk provider for an8811hb")
Signed-off-by: Dawid Czaja <czaja52@gmail.com>
---
I reviewed the AI-assisted analysis and change and ran the tests
below on my unit.

Tested with this change backported to an OpenWrt 6.18 kernel on a Zyxel
EE3301-00 (Airoha AN7581, two EN8811H): CKO of both PHYs stays enabled
after the ports are attached and after two ifdown/ifup cycles of each
port. On this tree the change is compile-tested (arm64, W=1). AN8811HB
is compile-tested only.
---
 drivers/net/phy/air_en8811h.c | 14 ++++++++++++++
 1 file changed, 14 insertions(+)

diff --git a/drivers/net/phy/air_en8811h.c b/drivers/net/phy/air_en8811h.c
index 81aa9df08..02578f94d 100644
--- a/drivers/net/phy/air_en8811h.c
+++ b/drivers/net/phy/air_en8811h.c
@@ -951,6 +951,7 @@ static const struct clk_ops an8811hb_clk_ops = {
 
 static int an8811hb_clk_provider_setup(struct device *dev, struct clk_hw *hw)
 {
+	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
 	struct clk_init_data init = {};
 	int ret;
 
@@ -967,6 +968,12 @@ static int an8811hb_clk_provider_setup(struct device *dev, struct clk_hw *hw)
 	init.num_parents = 0;
 	hw->init = &init;
 
+	/* Start from the hardware state: clk_restore_context() can run
+	 * on PHY attach before any clk_save_context(), and must not gate
+	 * CKO then.
+	 */
+	priv->cko_is_enabled = an8811hb_clk_is_enabled(hw);
+
 	ret = devm_clk_hw_register(dev, hw);
 	if (ret)
 		return ret;
@@ -1050,6 +1057,7 @@ static const struct clk_ops en8811h_clk_ops = {
 
 static int en8811h_clk_provider_setup(struct device *dev, struct clk_hw *hw)
 {
+	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
 	struct clk_init_data init = {};
 	int ret;
 
@@ -1066,6 +1074,12 @@ static int en8811h_clk_provider_setup(struct device *dev, struct clk_hw *hw)
 	init.num_parents = 0;
 	hw->init = &init;
 
+	/* Start from the hardware state: clk_restore_context() can run
+	 * on PHY attach before any clk_save_context(), and must not gate
+	 * CKO then.
+	 */
+	priv->cko_is_enabled = en8811h_clk_is_enabled(hw);
+
 	ret = devm_clk_hw_register(dev, hw);
 	if (ret)
 		return ret;

---
base-commit: 6902a2bb708c4075d3de6ec18ab6a5864c4c1aa2
change-id: 20261206-en8811h-cko-cc7f52d1bf33

Best regards,
--  
Dawid Czaja <czaja52@gmail.com>

