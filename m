From: Ruiqi Liu <Pnut@vip.qq.com>
Date: Sat, 26 Dec 2026 01:36:22 +0800
Subject: [PATCH] drm/rockchip: vop2: Preserve LAYERSEL_REGDONE_SEL on
 unchanged VPs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-b4-vop2-layersel-regdone-sel-v1-1-da94304db9cb@vip.qq.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWM2wqCQBRFf0XOcwfGSYT6lehhLjudsFHOUSnEf
 8+pt702i7WRQhKUrtVGgjVpGvMB9ami0LvcgVM8mKyxbW1ty77hdZwsD+4DUQws6OKYwWXHpml
 NgDUXc6YjMQke6f3L3+5/1sU/EebSLIZ3CvbicujL9XI6Q2jfv45q8syZAAAA
X-Change-ID: 20261226-b4-vop2-layersel-regdone-sel-d4460ce20903
To: Sandy Huang <hjc@rock-chips.com>, Heiko Stuebner <heiko@sntech.de>, 
 Andy Yan <andyshrk@163.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: Chaoyi Chen <chaoyi.chen@rock-chips.com>, 
 Damon Ding <damon.ding@rock-chips.com>, 
 Cristian Ciocaltea <cristian.ciocaltea@collabora.com>, 
 dri-devel@lists.freedesktop.org, linux-rockchip@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Ruiqi Liu <Pnut@vip.qq.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798220184; l=6386;
 i=Pnut@vip.qq.com; s=20261224; h=from:subject:message-id;
 bh=3w2wPYe+wpHWQGR3cLX3SlJEsgMOWwkRb2YerDlQf7w=;
 b=ozEKwNmmH5jn7bQyE1MXd+i6F6rsrmD2qDd/kGDE1EsuX1wvQqSZfGLnQY5Y5L2J2rA4ASlmp
 +yBsON+OCpRA6UWEskr7rljnZcCkhwMV5jiOJ6KrQoQXnnn6UG217tE
X-Developer-Key: i=Pnut@vip.qq.com; a=ed25519;
 pk=CdIoF9l3A1vHgPJXQ58zcWntxB44bGqWSczMOfSm8Xk=
X-Endpoint-Received: by B4 Relay for Pnut@vip.qq.com/20261224 with auth_id=1990
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In rk3568_vop2_setup_layer_mixer(), RK3568_OVL_CTRL__LAYERSEL_REGDONE_SEL
is cleared unconditionally to 0 (VP0) near the start of the function,
while FIELD_PREP(RK3568_OVL_CTRL__LAYERSEL_REGDONE_SEL, vp->id) is only
applied when layer_sel or port_sel changes, and ovl_ctrl is then written
back unconditionally.

As a result, whenever another video port runs setup_layer_mixer() with
unchanged layer_sel and port_sel before a pending RK3568_OVL_LAYER_SEL
update has latched on its owning VP's VSYNC -- for instance during
.atomic_begin() of a second active CRTC in the same multi-CRTC atomic
commit before .atomic_flush() runs on the first, or on a subsequent page
flip on another CRTC -- it overwrites LAYERSEL_REGDONE_SEL back to VP0.

When VP0 is disabled (no VSYNC or REG_CFG_DONE), the pending
RK3568_OVL_LAYER_SEL configuration never latches into active hardware and
stays stuck at its prior value (such as the reset value 0x76543210), while
vop2->old_layer_sel already records the new value. Every subsequent frame
then sees layer_sel == vop2->old_layer_sel and never re-arms
LAYERSEL_REGDONE_SEL, leaving the newly enabled VP outputting only its
black background indefinitely (seen on RK3588 with eDP active on VP2,
VP0 disabled, and DP hot-plugged on VP1). Even when VP0 is active, the
pending latch is misdirected to VP0's VSYNC instead of the owning VP.

Only clear and update RK3568_OVL_CTRL__LAYERSEL_REGDONE_SEL when
layer_sel or port_sel actually changes, wait for any pending
RK3568_OVL_LAYER_SEL latch from another VP before switching
LAYERSEL_REGDONE_SEL on either change, and skip the redundant
RK3568_OVL_LAYER_SEL write when layer_sel is unchanged.

Fixes: 3e89a8c68354 ("drm/rockchip: vop2: Fix the update of LAYER/PORT select registers when there are multi display output on rk3588/rk3568")
Cc: stable@vger.kernel.org
Signed-off-by: Ruiqi Liu <Pnut@vip.qq.com>
---
Testing (Cool Pi CM5 GenBook, RK3588):
- Static / compile:
  * scripts/checkpatch.pl --strict: 0 errors, 0 style warnings, 0 checks
    (1 shallow-clone UNKNOWN_COMMIT_ID warning on Fixes: 3e89a8c68354).
  * make ARCH=arm64 W=1 drivers/gpu/drm/rockchip/rockchip_vop2_reg.o
    (GCC 14.2.0): 0 warnings, 0 errors.
  * patch --dry-run --fuzz=0 verified clean against live drm-misc-next
    (0 hunk drift).
- Live physical hardware verification (Armbian 7.3.10-edge-rockchip64,
  VP0 disabled, VP2 driving eDP-1 1920x1080@60, VP1 driving DP-1 over
  USB-C DP Alt-Mode to 1920x1080@60 monitor, stock dw-dp.ko):
  * Before fix (stock rockchipdrm.ko): DP-1 trained and active at
    1920x1080@60 with OVL_PORT_SEL=0xa0647531, yet OVL_LAYER_SEL
    remained stuck at hardware reset 0x76543210 (Cluster1 routed to
    disabled VP0's mixer stage) and external monitor displayed solid
    black; manually latching OVL_LAYER_SEL to 0x76543120 immediately
    illuminated the external monitor.
  * After fix (patched rockchipdrm.ko loaded from initramfs with
    unmodified stock dw-dp.ko): clean boot + hot-plug + 180-degree
    USB-C hot-flip across both orientations (reverse and normal)
    automatically latched OVL_CTRL=0x40000000, OVL_LAYER_SEL=0x76543120,
    and OVL_PORT_SEL=0xa0647531 with RGB101010_1X30 on DP-1 and
    output_mode=0xf (10-bit) + XR30 AFBC on both displays, 0 wait
    layer/port_mux timeouts in dmesg, and visual
    confirmation of immediate desktop illumination on both orientations.

Tool-assisted development disclosure (per
Documentation/process/generated-content.rst):
- Hardware register diffing, root-cause analysis, patch authoring,
  static/compile checks, and live RK3588 HIL verification:
  Antigravity CLI (Gemini Neon).
- Independent blind pre-submission audit:
  Antigravity CLI (Gemini Carbon).
---
 drivers/gpu/drm/rockchip/rockchip_vop2_reg.c | 17 ++++++++++++-----
 1 file changed, 12 insertions(+), 5 deletions(-)

diff --git a/drivers/gpu/drm/rockchip/rockchip_vop2_reg.c b/drivers/gpu/drm/rockchip/rockchip_vop2_reg.c
index c44648e1b..e138c6e1b 100644
--- a/drivers/gpu/drm/rockchip/rockchip_vop2_reg.c
+++ b/drivers/gpu/drm/rockchip/rockchip_vop2_reg.c
@@ -2142,6 +2142,7 @@ static void rk3568_vop2_setup_layer_mixer(struct vop2_video_port *vp)
 	unsigned int ofs;
 	u32 ovl_ctrl;
 	u32 cfg_done;
+	bool ovl_sel_changed;
 	int i;
 	struct vop2_video_port *vp0 = &vop2->vps[0];
 	struct vop2_video_port *vp1 = &vop2->vps[1];
@@ -2151,7 +2152,6 @@ static void rk3568_vop2_setup_layer_mixer(struct vop2_video_port *vp)
 	mutex_lock(&vop2->ovl_lock);
 	ovl_ctrl = vop2_readl(vop2, RK3568_OVL_CTRL);
 	ovl_ctrl &= ~RK3568_OVL_CTRL__LAYERSEL_REGDONE_IMD;
-	ovl_ctrl &= ~RK3568_OVL_CTRL__LAYERSEL_REGDONE_SEL;
 
 	if (vcstate->yuv_overlay)
 		ovl_ctrl |= RK3568_OVL_CTRL__YUV_MODE(vp->id);
@@ -2283,7 +2283,10 @@ static void rk3568_vop2_setup_layer_mixer(struct vop2_video_port *vp)
 	 *    of the new VP.
 	 */
 
-	if (layer_sel != vop2->old_layer_sel && atv_layer_sel != vop2->old_layer_sel) {
+	ovl_sel_changed = layer_sel != vop2->old_layer_sel ||
+			  port_sel != vop2->old_port_sel;
+
+	if (ovl_sel_changed && atv_layer_sel != vop2->old_layer_sel) {
 		cfg_done = vop2_readl(vop2, RK3568_REG_CFG_DONE);
 		cfg_done &= (BIT(vop2->data->nr_vps) - 1);
 		cfg_done &= ~BIT(vp->id);
@@ -2294,8 +2297,10 @@ static void rk3568_vop2_setup_layer_mixer(struct vop2_video_port *vp)
 			rk3568_vop2_wait_for_layer_cfg_done(vop2);
 	}
 
-	if (layer_sel != vop2->old_layer_sel || port_sel != vop2->old_port_sel)
+	if (ovl_sel_changed) {
+		ovl_ctrl &= ~RK3568_OVL_CTRL__LAYERSEL_REGDONE_SEL;
 		ovl_ctrl |= FIELD_PREP(RK3568_OVL_CTRL__LAYERSEL_REGDONE_SEL, vp->id);
+	}
 	vop2_writel(vop2, RK3568_OVL_CTRL, ovl_ctrl);
 
 	if (port_sel != vop2->old_port_sel) {
@@ -2305,8 +2310,10 @@ static void rk3568_vop2_setup_layer_mixer(struct vop2_video_port *vp)
 		rk3568_vop2_wait_for_port_mux_done(vop2);
 	}
 
-	vop2->old_layer_sel = layer_sel;
-	vop2_writel(vop2, RK3568_OVL_LAYER_SEL, layer_sel);
+	if (layer_sel != vop2->old_layer_sel) {
+		vop2->old_layer_sel = layer_sel;
+		vop2_writel(vop2, RK3568_OVL_LAYER_SEL, layer_sel);
+	}
 
 	mutex_unlock(&vop2->ovl_lock);
 }

---
base-commit: f0457033b41dc8e59db6532666f1f9024c1b4418
change-id: 20261226-b4-vop2-layersel-regdone-sel-d4460ce20903

Best regards,
--  
Ruiqi Liu <Pnut@vip.qq.com>

