From: Dzmitry Padvinski <schinerea@gmail.com>
Date: Wed, 23 Dec 2026 15:55:17 +0300
Subject: [PATCH] drm/msm/dsi: Fix the link clock of 10 bpc DSC command mode
 panels
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-dsi-link-clock-v1-1-c8c567de449f@gmail.com>
X-B4-Tracking: v=1; b=H4sIALTEK2sC/yXMQQqDMBBA0avIrDuQRLHYq0gXmox2qkTJqAiSu
 xt1+Rb/HyAUmAQ+2QGBNhaefIJ+ZWB/je8J2SWDUabUxuTohHFkP6AdJztgWRRKV29HedVBiuZ
 AHe/3sP4+lrX9k12uC8R4AtUYB3tyAAAA
X-Change-ID: 20261223-dsi-link-clock-6440197de39f
To: Rob Clark <robin.clark@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>
Cc: Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, Sean Paul <sean@poorly.run>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 Pengyu Luo <mitltlatltl@gmail.com>, Jonathan Marek <jonathan@marek.ca>, 
 Eugene Lepshy <fekz115@gmail.com>, Danila Tikhonov <danila@jiaxyga.com>, 
 linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, Dzmitry Padvinski <schinerea@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798030522; l=6702;
 i=schinerea@gmail.com; s=atropa-linux; h=from:subject:message-id;
 bh=GmhZMmkEPsAA1Zs7xXBXZHFBllWalT6/YCe7LkwZpGA=;
 b=ASsKLAKTjjDJBCb1XFrjkNhySsqdtQIyDHjiFhOfJK5Lx2kfucaVL4Dezzm4KurGuoMKzGNY4
 gYqOd+w62KQBAg00RPinGjuxE3EPdt+wqoF/g/fFKMY5Tzy0Tm+iBtB
X-Developer-Key: i=schinerea@gmail.com; a=ed25519;
 pk=5CASicq8nCBab3igHJGIWqYExRitYvFBiS1VGSn10js=
X-Endpoint-Received: by B4 Relay for schinerea@gmail.com/atropa-linux with auth_id=1978
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

dsi_adjust_pclk_for_compression() scales hdisplay down by the depth of the
DSC source, bits_per_component * 3. dsi_byte_clk_get_rate() then turns the
pixel clock into the byte clock with the bpp of the DSI format. The two
differ for a panel which takes a 10 bpc DSC stream with
MIPI_DSI_FMT_RGB888: the compressed line is divided by 30 bits, multiplied
by 24, and the link ends up with too little bandwidth.

On the Nothing Phone (1), visionox-rm692e5 at 1080x2400 and 120 Hz, the
byte clock is 85.88 MHz, or 687 Mbit/s per lane. A frame takes about 7.6 ms
of the 8.33 ms period to transfer. A commit which starts slightly late then
misses the next refresh, and 1.6-3.3% of the frames are lost during
continuous motion.

The discussion linked below already suspected this calculation of giving a
20% lower clock, though for an RGB101010 panel, which is not affected.

In command mode pclk does not describe any timings of the panel, it only
sets the speed of the link. Use the bpp of the DSI format there, so that
the conversion to the byte clock cancels out. The byte clock of the panel
above becomes 101.77 MHz, the same as for an 8 bpc source, and a frame
takes 6.45 ms.

Video mode keeps using the source depth, which matches what the hardware
consumes per pclk. Panels with an 8 bpc source or with
MIPI_DSI_FMT_RGB101010 get the same clocks as before.

Tested on the phone with Linux 7.2.9: the byte clock is 101.77 MHz, and the
lost frames drop to 0.5% (4 runs of 9 s, against two series of 4 runs
before).

Link: https://lore.kernel.org/r/7fb9dd9d-13f9-7bba-93d1-08f42dd6ee38@marek.ca
Fixes: b0e71c2637d1 ("drm/msm/dsi: Allow values of 10 and 12 for bits per component")
Signed-off-by: Dzmitry Padvinski <schinerea@gmail.com>
---
An AI coding assistant, Claude Code (Claude Opus 5.6), was used for most
of this work, in one long interactive session. It started from my
report that a phone UI drops frames while scrolling. The assistant recorded
ftrace on the phone, found that the panel transfer takes almost the whole
refresh period, traced that to the clock calculation, and wrote the patch
and the changelog. I decided what to look at, approved the steps on the
phone and checked the picture on its screen.

The patch was tested on a Nothing Phone (1) with sc7280-mainline 7.2.9,
built with clang and booted with "fastboot boot". The panel ran at 120 Hz,
with no artifacts seen and no new DSI or DPU messages in the log. Lost
frames were counted from the compositor's frame times. The changed functions
were also compiled in userspace before and after the patch: 8 bpc sources,
MIPI_DSI_FMT_RGB101010, video mode, bonded DSI, C-PHY and no DSC give the
same byte clock. Those cases, other panels and the 60 and 90 Hz modes were
not tested on hardware. On mainline the patch was checked to apply, but was
not built or booted there.
---
 drivers/gpu/drm/msm/dsi/dsi_host.c | 30 ++++++++++++++++++++++--------
 1 file changed, 22 insertions(+), 8 deletions(-)

diff --git a/drivers/gpu/drm/msm/dsi/dsi_host.c b/drivers/gpu/drm/msm/dsi/dsi_host.c
index 486cbc5..74b8107 100644
--- a/drivers/gpu/drm/msm/dsi/dsi_host.c
+++ b/drivers/gpu/drm/msm/dsi/dsi_host.c
@@ -585,6 +585,7 @@ void dsi_link_clk_disable_v2(struct msm_dsi_host *msm_host)
  * dsi_adjust_pclk_for_compression() - Adjust the pclk rate for compression case
  * @mode: The selected mode for the DSI output
  * @dsc: DRM DSC configuration for this DSI output
+ * @uncompressed_bpp: Bits which one pclk cycle accounts for
  * @is_bonded_dsi: True if two DSI controllers are bonded
  *
  * Adjust the pclk rate by calculating a new hdisplay proportional to
@@ -604,7 +605,7 @@ void dsi_link_clk_disable_v2(struct msm_dsi_host *msm_host)
 static unsigned long
 dsi_adjust_pclk_for_compression(const struct drm_display_mode *mode,
 				const struct drm_dsc_config *dsc,
-				bool is_bonded_dsi)
+				u32 uncompressed_bpp, bool is_bonded_dsi)
 {
 	int hdisplay, new_hdisplay, new_htotal;
 
@@ -619,7 +620,7 @@ dsi_adjust_pclk_for_compression(const struct drm_display_mode *mode,
 		hdisplay /= 2;
 
 	new_hdisplay = DIV_ROUND_UP(hdisplay * drm_dsc_get_bpp_int(dsc),
-				    dsc->bits_per_component * 3);
+				    uncompressed_bpp);
 
 	if (is_bonded_dsi)
 		new_hdisplay *= 2;
@@ -629,15 +630,28 @@ dsi_adjust_pclk_for_compression(const struct drm_display_mode *mode,
 	return mult_frac(mode->clock * 1000u, new_htotal, mode->htotal);
 }
 
-static unsigned long dsi_get_pclk_rate(const struct drm_display_mode *mode,
-		const struct drm_dsc_config *dsc, bool is_bonded_dsi)
+static unsigned long dsi_get_pclk_rate(const struct msm_dsi_host *msm_host,
+				       const struct drm_display_mode *mode, bool is_bonded_dsi)
 {
+	const struct drm_dsc_config *dsc = msm_host->dsc;
 	unsigned long pclk_rate;
+	u32 bpp;
 
 	pclk_rate = mode->clock * 1000u;
 
-	if (dsc)
-		pclk_rate = dsi_adjust_pclk_for_compression(mode, dsc, is_bonded_dsi);
+	if (dsc) {
+		/*
+		 * In CMD mode pclk only sets the speed of the link. Use the bpp
+		 * which dsi_byte_clk_get_rate() turns it into the byte clock with,
+		 * or the link gets too slow for sources deeper than the format.
+		 */
+		if (msm_host->mode_flags & MIPI_DSI_MODE_VIDEO)
+			bpp = dsc->bits_per_component * 3;
+		else
+			bpp = mipi_dsi_pixel_format_to_bpp(msm_host->format);
+
+		pclk_rate = dsi_adjust_pclk_for_compression(mode, dsc, bpp, is_bonded_dsi);
+	}
 
 	/*
 	 * For bonded DSI mode, the current DRM mode has the complete width of the
@@ -657,7 +671,7 @@ unsigned long dsi_byte_clk_get_rate(struct mipi_dsi_host *host, bool is_bonded_d
 	struct msm_dsi_host *msm_host = to_msm_dsi_host(host);
 	u8 lanes = msm_host->lanes;
 	u32 bpp = mipi_dsi_pixel_format_to_bpp(msm_host->format);
-	unsigned long pclk_rate = dsi_get_pclk_rate(mode, msm_host->dsc, is_bonded_dsi);
+	unsigned long pclk_rate = dsi_get_pclk_rate(msm_host, mode, is_bonded_dsi);
 	unsigned long pclk_bpp;
 
 	if (lanes == 0) {
@@ -676,7 +690,7 @@ unsigned long dsi_byte_clk_get_rate(struct mipi_dsi_host *host, bool is_bonded_d
 
 static void dsi_calc_pclk(struct msm_dsi_host *msm_host, bool is_bonded_dsi)
 {
-	msm_host->pixel_clk_rate = dsi_get_pclk_rate(msm_host->mode, msm_host->dsc, is_bonded_dsi);
+	msm_host->pixel_clk_rate = dsi_get_pclk_rate(msm_host, msm_host->mode, is_bonded_dsi);
 	msm_host->byte_clk_rate = dsi_byte_clk_get_rate(&msm_host->base, is_bonded_dsi,
 							msm_host->mode);
 

---
base-commit: 204d9a62039b78714199e4e77b03d07618af1f3e
change-id: 20261223-dsi-link-clock-6440197de39f

Best regards,
--  
Dzmitry Padvinski <schinerea@gmail.com>

