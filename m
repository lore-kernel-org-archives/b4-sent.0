From: Kyle Hendry <khendry@reliablecontrols.com>
Date: Wed, 09 Dec 2026 09:50:29 -0800
Subject: [PATCH net-next v2 2/3] net: pcs: rzn1-miic: Add resets to rzn1
 info structure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-miic-reset-consumer-v2-2-6fb77b895200@reliablecontrols.com>
References: <20261209-miic-reset-consumer-v2-0-6fb77b895200@reliablecontrols.com>
In-Reply-To: <20261209-miic-reset-consumer-v2-0-6fb77b895200@reliablecontrols.com>
To: =?utf-8?q?Cl=C3=A9ment_L=C3=A9ger?= <clement.leger@linux.dev>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Geert Uytterhoeven <geert+renesas@glider.be>, 
 Magnus Damm <magnus.damm@gmail.com>, 
 Lad Prabhakar <prabhakar.mahadev-lad.rj@bp.renesas.com>, 
 Andrew Lunn <andrew@lunn.ch>, Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>
Cc: linux-renesas-soc@vger.kernel.org, netdev@vger.kernel.org, 
 devicetree@vger.kernel.org, Kyle Hendry <khendry@reliablecontrols.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796838632; l=2741;
 i=khendry@reliablecontrols.com; s=20260813; h=from:subject:message-id;
 bh=3DgaDT1cjPoccIKppcC8nbL8vYEIw+ebKNmwbckb+CY=;
 b=lZ4H+UU5+bMUc8qkgvZw6z3/tInJtoPry9Ny6l9d7TylhZds0Orr9qkLj/aCNPmXUWrfEiWXh
 nWoQvqkv+zYDUrsiOpktEc3zHCWmfaNY1eYp+NpjMpk9np8OnFIy8h5
X-Developer-Key: i=khendry@reliablecontrols.com; a=ed25519;
 pk=gbK6oghz3qBlBiaGCsEzALLOtj5VklmsuolHQNhDV5M=
X-Endpoint-Received: by B4 Relay for khendry@reliablecontrols.com/20260813 with auth_id=946
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Update the rzn1 info structure to include the resets the driver needs to
deassert. Allow miic_reset_control_init() to succeed on rz/n1 if there
are no resets in the dtb.

Signed-off-by: Kyle Hendry <khendry@reliablecontrols.com>
---
 drivers/net/pcs/pcs-rzn1-miic.c | 20 +++++++++++++++++---
 1 file changed, 17 insertions(+), 3 deletions(-)

diff --git a/drivers/net/pcs/pcs-rzn1-miic.c b/drivers/net/pcs/pcs-rzn1-miic.c
index 682a73cf5a87..af9c6f2a48d8 100644
--- a/drivers/net/pcs/pcs-rzn1-miic.c
+++ b/drivers/net/pcs/pcs-rzn1-miic.c
@@ -128,6 +128,11 @@ static const char * const index_to_string[] = {
 	"CONV5",
 };
 
+static const char * const rzn1_reset_ids[] = {
+	"tsrst",
+	"crst",
+};
+
 static struct modctrl_match rzt2h_modctrl_match_table[] = {
 	{0x0, {ETHSS_GMAC0_PORT, ETHSS_ETHSW_PORT0, ETHSS_ETHSW_PORT1,
 	       ETHSS_ETHSW_PORT2, ETHSS_GMAC1_PORT}},
@@ -226,6 +231,7 @@ enum miic_type {
  * @sw_mode_mask: Switch mode mask
  * @reset_ids: Reset names array
  * @reset_count: Number of entries in the reset_ids array
+ * @reset_required: Whether failure to get resets node is critical
  * @init_unlock_lock_regs: Flag to indicate if registers need to be unlocked
  *  before access.
  * @miic_write: Function pointer to write a value to a MIIC register
@@ -244,6 +250,7 @@ struct miic_of_data {
 	u8 sw_mode_mask;
 	const char * const *reset_ids;
 	u8 reset_count;
+	bool reset_required;
 	bool init_unlock_lock_regs;
 	void (*miic_write)(struct miic *miic, int offset, u32 value);
 	enum miic_type type;
@@ -766,9 +773,12 @@ static int miic_reset_control_init(struct miic *miic)
 
 	ret = devm_reset_control_bulk_get_exclusive(dev, of_data->reset_count,
 						    miic->rsts);
-	if (ret)
-		return dev_err_probe(dev, ret,
-				     "failed to get bulk reset lines\n");
+	if (ret) {
+		if (of_data->reset_required)
+			return dev_err_probe(dev, ret, "failed to get bulk reset lines\n");
+		else
+			return 0;
+	}
 
 	ret = reset_control_bulk_deassert(of_data->reset_count, miic->rsts);
 	if (ret)
@@ -855,6 +865,9 @@ static struct miic_of_data rzn1_miic_of_data = {
 	.miic_port_start = 1,
 	.miic_port_last = 5,
 	.sw_mode_mask = GENMASK(4, 0),
+	.reset_ids = rzn1_reset_ids,
+	.reset_count = ARRAY_SIZE(rzn1_reset_ids),
+	.reset_required = false,
 	.init_unlock_lock_regs = true,
 	.miic_write = miic_reg_writel_unlocked,
 	.type = MIIC_TYPE_RZN1,
@@ -873,6 +886,7 @@ static struct miic_of_data rzt2h_miic_of_data = {
 	.sw_mode_mask = GENMASK(2, 0),
 	.reset_ids = rzt2h_reset_ids,
 	.reset_count = ARRAY_SIZE(rzt2h_reset_ids),
+	.reset_required = true,
 	.miic_write = miic_reg_writel_locked,
 	.type = MIIC_TYPE_RZT2H,
 };

-- 
2.53.0

