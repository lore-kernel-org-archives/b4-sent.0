From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH 0/2] clk: samsung: Fix pll_1460x signed KDIV handling and
 save Exynos7 AUD_PLL_CON1
Date: Sat, 26 Dec 2026 11:47:19 +0000
Message-Id: <20261226-clk-samsung-pll1460x-v1-0-b337082de12b@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2NWw6CMBQFt0Lut03aS20JWzF89HHBKi9bMCSEv
 VvFz0nmzNkhUQyUoC52iPQOKUxjBnEpwN3N2BELPjMgRyUQFXP9kyUzpHXs2Nz3Qiq+MVVa67G
 SwqCDPJ0jtWH7ZW/NyWm1D3LLt/U3Ir3W/LecGliTiLlpGMJSF9yhdZq0bisj8/HVK29KbbisM
 rWkvZeWUEJzHB82IHetxAAAAA==
X-Change-ID: 20261226-clk-samsung-pll1460x-63bbd2841a2c
To: peter.griffin@linaro.org, bmasney+clk@redhat.com, sboyd@kernel.org, 
 krzk@kernel.org, s.nawrocki@samsung.com, jbrunet+clk@baylibre.com, 
 cw00.choi@samsung.com
Cc: linux-clk@vger.kernel.org, alim.akhtar@samsung.com, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285640; l=2340;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=0MiMXT29GLKphRKM4fyTtJW8Fr26UMxAVMROzGB14/M=;
 b=SmK2cIiKKVLY2tzS6Q1TRGpSM2QTn0h/YBn+hhxSh1UOLu3ZKlvihrXhiqNShm+M59LLoCcRn
 yMKz0D/M8T0BlOv0utCPZY1eddaHJCeaFmCndMZsMRJ060Hz+y2WrUh
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Exynos7420 AUD_PLL uses the pll_1460x fractional PLL type, whose
16-bit K divider in CON1 is a signed two's-complement value. Mainline
samsung_pll46xx_recalc_rate() treats KDIV as unsigned, misreporting the
boot-configured Galaxy S6 (SM-G9209) audio PLL by +6 MHz. The companion
mpk_change() and set_rate() helpers also miss the 10-bit pll_1460x MDIV
mask, pll_4650c KDIV mask, and unmasked negative KDIV writes, and
Exynos7 omits AUD_PLL_CON1 from topc_clk_regs[].

Patch 1 fixes signed KDIV handling for pll_1460x (keeping pll_4600,
pll_4650 and pll_4650c unsigned), adds pdiv == 0 and signed m <= 0
guards (preventing divide-by-zero and u32 wraparound when mdiv == 0 and
kdiv < 0), fixes pll_1460x MDIV and masked KDIV comparisons in
samsung_pll46xx_mpk_change(), and masks KDIV with kdiv_mask (using
PLL4650C_KDIV_MASK for pll_4650c and PLL46XX_KDIV_MASK otherwise) when
clearing and writing CON1 in samsung_pll46xx_set_rate().

Patch 2 saves and restores Exynos7 AUD_PLL_CON1 (0x0144) immediately
before AUD_PLL_CON0 in topc_clk_regs[] so samsung_clk_restore() writes
the fractional KDIV value before AUD_PLL_CON0 re-enables the PLL.

Hardware testing note:
On a Samsung Galaxy S6 (SM-G9209, Exynos7420), AUD_PLL_CON0 reads
0xa0210122 and AUD_PLL_CON1 reads 0xffffc49c (M=33, P=1, S=2,
K=-15204). With the s16 KDIV cast in recalc_rate(), reported
fout_aud_pll changed from 202,608,032 Hz to 196,608,032 Hz
(dout_aud_cdclk 101,304,016 -> 98,304,016 Hz, sclk_i2s1 12,663,002 ->
12,288,002 Hz). The pdiv/m guards, mpk_change(), set_rate(),
suspend/resume of AUD_PLL_CON1, and these exact v7.4-rc7 patches have
been compile-tested only.

Both patches apply cleanly to v7.4-rc7
(0c2bc7e77f8a46125d6da37a048612fe7dd4be24) independently of the Exynos7
PERIC/PERIS/MCT/AUD series.

---
Jiang Tianyou (2):
      clk: samsung: pll: Sign-extend KDIV for pll_1460x and mask updates
      clk: samsung: exynos7: Save AUD_PLL_CON1 across suspend

 drivers/clk/samsung/clk-exynos7.c |  2 ++
 drivers/clk/samsung/clk-pll.c     | 54 ++++++++++++++++++++++++++++-----------
 2 files changed, 41 insertions(+), 15 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261226-clk-samsung-pll1460x-63bbd2841a2c

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

