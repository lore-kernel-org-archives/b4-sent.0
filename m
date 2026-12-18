From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Fri, 18 Dec 2026 15:48:29 +0000
Subject: [PATCH v2] clk: samsung: clkout: add Exynos7 PMU support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-clk-exynos-clkout-exynos7-v2-1-b6ca4ce788d8@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyjHQUlJIzE
 vPSU3UzU4B8JSMDIzNDI0ML3eScbN3Uisq8/GIQM7+0BMoz1000SUpLTjVJtTROtVQC6i8oSk3
 LrACbHR0L4ReXJmWlJpeADFSqrQUAiNfk8H0AAAA=
X-Change-ID: 20261218-clk-exynos-clkout-exynos7-a4bfce4e93e9
To: jbrunet+clk@baylibre.com, bmasney+clk@redhat.com, krzk@kernel.org, 
 cw00.choi@samsung.com, sboyd@kernel.org, s.nawrocki@samsung.com, 
 peter.griffin@linaro.org
Cc: linux-samsung-soc@vger.kernel.org, linux-clk@vger.kernel.org, 
 linux-kernel@vger.kernel.org, alim.akhtar@samsung.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797608908; l=2847;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=g0C4ukTN48mKh5k1dcFmErIpo+FnhCP2au/S9hIJwfk=;
 b=EldsIfFjpsP6N0X+5U2HPwtRkA2pyfmbjZ92saMF/sIV5eUeFstGx7qTC31GgJhsolQ26Frl7
 yIrtz7aOi2NCRlOxsbxMKpnPzUpaEEMwNOW9gOyt0A+wra5xXM3fzue
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Exynos7 PMU (samsung,exynos7-pmu) uses the same PMU_DEBUG register
offset (0x0a00), disable bit (bit 0), and 5-bit CLKOUT mux field
(bits 12:8) as Exynos5 SoCs. The Exynos PMU driver already instantiates
the "exynos-clkout" MFD child device for samsung,exynos7-pmu, and the
exynos-pmu binding already allows clkout0..31 inputs.

Because several newer Exynos SoCs (such as Exynos990, ExynosAutoV9, and
Exynos2200) list "samsung,exynos7-pmu" as a fallback compatible while
using a different PMU register layout, only bind the Exynos7 clkout
entry when "samsung,exynos7-pmu" is the primary compatible string on
the parent PMU node.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
Changes in v2:
- Restrict the samsung,exynos7-pmu match to nodes where it is the primary
  compatible string (index 0) and return -ENODEV otherwise, so newer SoCs
  that list samsung,exynos7-pmu only as a fallback compatible (e.g.
  Exynos990, ExynosAutoV9, Exynos2200) do not bind to offset 0x0a00.
- Link to v1: https://lore.kernel.org/r/20261218-clk-exynos-clkout-exynos7-v1-1-eb5dbdfc632a@gmail.com
---
 drivers/clk/samsung/clk-exynos-clkout.c | 13 +++++++++++++
 1 file changed, 13 insertions(+)

diff --git a/drivers/clk/samsung/clk-exynos-clkout.c b/drivers/clk/samsung/clk-exynos-clkout.c
index 2d65f86..a535bfc 100644
--- a/drivers/clk/samsung/clk-exynos-clkout.c
+++ b/drivers/clk/samsung/clk-exynos-clkout.c
@@ -40,6 +40,7 @@ struct exynos_clkout {
 
 struct exynos_clkout_variant {
 	u32 mux_mask;
+	bool primary_compat_only;
 };
 
 static const struct exynos_clkout_variant exynos_clkout_exynos4 = {
@@ -50,6 +51,11 @@ static const struct exynos_clkout_variant exynos_clkout_exynos5 = {
 	.mux_mask	= EXYNOS5_CLKOUT_MUX_MASK,
 };
 
+static const struct exynos_clkout_variant exynos_clkout_exynos7 = {
+	.mux_mask		= EXYNOS5_CLKOUT_MUX_MASK,
+	.primary_compat_only	= true,
+};
+
 static const struct of_device_id exynos_clkout_ids[] = {
 	{
 		.compatible = "samsung,exynos3250-pmu",
@@ -75,6 +81,9 @@ static const struct of_device_id exynos_clkout_ids[] = {
 	}, {
 		.compatible = "samsung,exynos5433-pmu",
 		.data = &exynos_clkout_exynos5,
+	}, {
+		.compatible = "samsung,exynos7-pmu",
+		.data = &exynos_clkout_exynos7,
 	}, { }
 };
 
@@ -103,6 +112,10 @@ static int exynos_clkout_match_parent_dev(struct device *dev, u32 *mux_mask)
 		return -EINVAL;
 	}
 	variant = match->data;
+	if (variant->primary_compat_only &&
+	    of_property_match_string(dev->parent->of_node, "compatible",
+				     match->compatible) != 0)
+		return -ENODEV;
 
 	*mux_mask = variant->mux_mask;
 

---
base-commit: 60ccc01a9f4ee49ac547ad6aac85d22dc7d49486
change-id: 20261218-clk-exynos-clkout-exynos7-a4bfce4e93e9

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

