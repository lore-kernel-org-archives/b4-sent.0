From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Sat, 12 Dec 2026 19:57:50 +0000
Subject: [PATCH] clk: sunxi-ng: h616: Lower the GPU bypass clock to 300 MHz
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-h616-gpu1-clk1-300mhz-v1-1-782d4541f7a7@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrDuQiRCxVyldmDia0WolUZGKd
 2/U5Vv8v0PkIBzhme0QeJUo3zGBHhk4X40to9TJoJU2pEmjN2SwnRZC9+kJc6UG/0Nb5o01xEV
 VE6R2CtzIdn1f79txsR27+ZzBcfwBwe/m+HkAAAA=
X-Change-ID: 20261212-h616-gpu1-clk1-300mhz-b93fb61e7ad1
To: Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Chen-Yu Tsai <wens@kernel.org>, 
 Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Samuel Holland <samuel@sholland.org>
Cc: linux-clk@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-sunxi@lists.linux.dev, linux-kernel@vger.kernel.org, 
 Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797105470; l=2104;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=DbPtpNikmUw1deo4oqx3plT3CMf+6s/2ZSkll7arnq0=;
 b=CILkSYiAchi8r03vPccQIjZ6W2DaOODZ6NWlXVyRIMrjgPRqLA1P453RuqxFMZjCxtcYpqFRL
 VkwiTGYpD0NCRg6H+uSltR9CKSIhmnc1iIZ5rKl57405d/r4uJr0ROp
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Chen-Yu Tsai pointed out that the GPU runs from GPU_CLK1 while the GPU
PLL changes rate. GPU_CLK1 is 400 MHz, so on a switch between the 306
and 336 MHz operating points queued in sunxi/dt-for-7.5 the GPU briefly
runs at 400 MHz on 0.81 V, where that table allows at most 336 MHz.
No failure from this was seen in testing.

Set the GPU_CLK1 divider to 4, for 300 MHz, below the lowest point.

Suggested-by: Chen-Yu Tsai <wens@kernel.org>
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
Tested on an Orange Pi Zero2: with the GPU held on GPU_CLK1 at 810 mV
hot, 400 MHz for 1936 s and 300 MHz for 1924 s under dEQP-GLES3 gave
no failures in either arm. The patch is OPP conformance only.
Developed with Claude (Anthropic) as a coding assistant; I reviewed and tested it.
---
 drivers/clk/sunxi-ng/ccu-sun50i-h616.c | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/drivers/clk/sunxi-ng/ccu-sun50i-h616.c b/drivers/clk/sunxi-ng/ccu-sun50i-h616.c
index 8f53605eaafa..8a6d3ee52ce4 100644
--- a/drivers/clk/sunxi-ng/ccu-sun50i-h616.c
+++ b/drivers/clk/sunxi-ng/ccu-sun50i-h616.c
@@ -1164,7 +1164,7 @@ static struct ccu_mux_nb sun50i_h616_gpu_nb = {
 	.common		= &gpu0_clk.common,
 	.cm		= &gpu0_clk.mux,
 	.delay_us	= 1, /* manual doesn't really say */
-	.bypass_index	= 1, /* GPU_CLK1@400MHz */
+	.bypass_index	= 1, /* GPU_CLK1@300MHz */
 };
 
 static struct ccu_pll_nb sun50i_h616_pll_gpu_nb = {
@@ -1224,11 +1224,11 @@ static int sun50i_h616_ccu_probe(struct platform_device *pdev)
 	writel(val, reg + SUN50I_H616_PLL_AUDIO_REG);
 
 	/*
-	 * Set the input-divider for the gpu1 clock to 3, to reach a safe 400 MHz.
+	 * Set the input-divider for the gpu1 clock to 4, to reach a safe 300 MHz.
 	 */
 	val = readl(reg + SUN50I_H616_GPU_CLK1_REG);
 	val &= ~GENMASK(1, 0);
-	val |= 2;
+	val |= 3;
 	writel(val, reg + SUN50I_H616_GPU_CLK1_REG);
 
 	/*

---
base-commit: b5bf2acdefc53631921a0877243bc2c9bf18143e
change-id: 20261212-h616-gpu1-clk1-300mhz-b93fb61e7ad1

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>

