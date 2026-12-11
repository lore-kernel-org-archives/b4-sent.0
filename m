From: Quinn Valencia Cecil <qnncecil@gmail.com>
Date: Fri, 11 Dec 2026 12:33:41 -0600
Subject: [PATCH] drm/vblank: Fix vblank count jumps from early restore
 timestamps
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261211-vblank-restore-signed-v1-1-577106b6ecd7@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMSw6DMAwFr4K8rlWCVAS9StVFPgbcT4JsQJUQd
 2/SLufpzeygJEwK12oHoY2VU8xgThX4ycaRkENmaOqmNY0xuLmXjU8U0iUJofIYKeDQkWl7d6m
 70EN2Z6GBP7/u7f5nXd2D/FJi5eGsEjqx0U9lSsIjx3OQNy48w3F8AeLv/wyaAAAA
X-Change-ID: 20261211-vblank-restore-signed-f8e169b508d9
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: =?utf-8?q?Ville_Syrj=C3=A4l=C3=A4?= <ville.syrjala@linux.intel.com>, 
 Jani Nikula <jani.nikula@linux.intel.com>, 
 Aaron Erhardt <aer@tuxedocomputers.com>, 
 Werner Sembach <wse@tuxedocomputers.com>, intel-gfx@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 stable@vger.kernel.org, Quinn Valencia Cecil <qnncecil@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797014023; l=4785;
 i=qnncecil@gmail.com; s=20261211; h=from:subject:message-id;
 bh=dxMWFyoxcRtH9Y0ILI9xvQZSNv7/Va03ilCWTxg22e8=;
 b=4GnLs/X+fy1CcpVTTo45530q8y+MAIYXuz1CkZ7fpMITgucL9EFvt8WGMw0Tj07qtlMWX6Gmr
 SF6ficctFGDAODdIdYYzKD83Mzzc/ZYOQiERUqOJjBRmzyAyJJEVse1
X-Developer-Key: i=qnncecil@gmail.com; a=ed25519;
 pk=8XBmUGk294cORClB3MXLETF1hYW2BweN2ETCto6fNBU=
X-Endpoint-Received: by B4 Relay for qnncecil@gmail.com/20261211 with auth_id=1845
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

drm_vblank_restore() estimates how many vblanks were missed while vblank
interrupts were off from the difference between the current vblank
timestamp and the last recorded one. That difference is kept in a u64,
so a negative value wraps around and DIV_ROUND_CLOSEST_ULL() turns it
into a huge frame count. The vblank counter then jumps forward by
billions of frames (e.g. 2875957030 at 165 Hz).

A negative difference happens on Intel hardware with PSR. When PSR stops
the timing generator, the scanline counter stalls and then jumps back to
just before the start of active. The last timestamp, sampled just after
vblank, gets adjusted forward to the next start of active, while the one
sampled when vblank is enabled again gets adjusted backwards to the
previous start of active. The difference can be almost a full frame
negative.

Userspace waiting for a specific vblank, such as the X server's Present
extension under a compositor with vsync, then never gets its event
because the counter has jumped far past the target, and the display
freezes.

Do the division signed. A result of -1 is expected in the case above and
means no vblanks were missed. Anything more negative is unexpected, so
warn once and treat it as 0 as well.

Fixes: d0bb96b4be69 ("drm/vblank: Restoring vblank counts after device PM events.")
Reported-by: Aaron Erhardt <aer@tuxedocomputers.com>
Closes: https://gitlab.freedesktop.org/drm/i915/kernel/-/issues/15621
Suggested-by: Ville Syrjälä <ville.syrjala@linux.intel.com>
Cc: stable@vger.kernel.org
Signed-off-by: Quinn Valencia Cecil <qnncecil@gmail.com>
---
Some background on how I got here. picom (with vsync) kept freezing on
my Arrow Lake laptop (165 Hz eDP, PSR1), often within minutes of normal
use. It was always stuck waiting for a Present completion event, and it
turned out the eDP vblank counter had jumped forward by about 2.9
billion frames, so the MSC the X server was waiting for never came.

Tracing drm_vblank_restore() showed that the timestamp taken when vblank
interrupts were turned back on was sometimes almost a full frame earlier
than the last stored one. Every time, the scanline read back at that
moment was 1199, one line before active on this 1200-line panel, and it
only happened with PSR1 active. Ville explained why in the issue: PSR
stops the timing generator and the scanline counter jumps back to just
before active, so the new timestamp lands on the previous start of
active. With the difference stored in a u64, that small negative number
turned into a huge frame count.

Aaron sent an earlier patch that warned on any negative diff:
https://lore.kernel.org/lkml/20260108165139.1381835-1-aer@tuxedocomputers.com/
Now that we know where the -1 comes from, Ville suggested doing the
division signed, treating -1 as 0 and only warning on anything more
negative, which is what this patch does.

With it I've had no jumps and no WARN over several hours of use, an
overnight suspend and docking. An earlier version of the fix also ran
four days without a jump.

I used Claude to help with the analysis and the patch; I reviewed and
tested everything myself.
---
 drivers/gpu/drm/drm_vblank.c | 21 ++++++++++++++++++---
 1 file changed, 18 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/drm_vblank.c b/drivers/gpu/drm/drm_vblank.c
index 258b78a29c..cd6501c646 100644
--- a/drivers/gpu/drm/drm_vblank.c
+++ b/drivers/gpu/drm/drm_vblank.c
@@ -1591,7 +1591,7 @@ static void drm_vblank_restore(struct drm_device *dev, unsigned int pipe)
 	ktime_t t_vblank;
 	struct drm_vblank_crtc *vblank;
 	int framedur_ns;
-	u64 diff_ns;
+	s64 diff_ns;
 	u32 cur_vblank, diff = 1;
 	u32 max_vblank_count = drm_max_vblank_count(dev, pipe);
 
@@ -1611,8 +1611,23 @@ static void drm_vblank_restore(struct drm_device *dev, unsigned int pipe)
 					 &t_vblank, false);
 
 	diff_ns = ktime_to_ns(ktime_sub(t_vblank, vblank->time));
-	if (framedur_ns)
-		diff = DIV_ROUND_CLOSEST_ULL(diff_ns, framedur_ns);
+	if (framedur_ns) {
+		s64 frames = DIV_S64_ROUND_CLOSEST(diff_ns, framedur_ns);
+
+		/*
+		 * The timestamp computed from the scanline position can be up
+		 * to about a frame too early, e.g. when PSR has stopped the
+		 * timing generator and the scanline counter has jumped
+		 * backwards. A diff of -1 thus means no vblanks were missed.
+		 * Anything more negative is unexpected.
+		 */
+		if (frames == -1)
+			frames = 0;
+		else if (drm_WARN_ON_ONCE(dev, frames < 0))
+			frames = 0;
+
+		diff = frames;
+	}
 
 
 	drm_dbg_vbl(dev,

---
base-commit: 45ae4867a164093be3c14b5840f01bb833481f83
change-id: 20261211-vblank-restore-signed-f8e169b508d9

Best regards,
--  
Quinn Valencia Cecil <qnncecil@gmail.com>

