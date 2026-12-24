From: Erik Peterson <emcp@enser.io>
Date: Thu, 24 Dec 2026 03:29:15 +0000
Subject: [PATCH v2] drm/tegra: dc: Drop the bandwidth of planes detached
 along with the CRTC
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-tegra-dc-bw-detached-planes-v2-1-5696cf072d10@enser.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42PQQ6CMBBFr0K6dpRpUYkr72FYtNMRakwhbUUM4
 e5SvIDLN/l5/88sIgfHUVyKWQQeXXS9X0HuCkGd9i2DsysLWcoTopRgKkjcBg2WwLzBctLUsYX
 hqT1HOJ6VrrWqbClJrJIh8N1NW8Gt+XF8mQdTytacMDoymKA9dfmU8eB5SrBVSok51LmY+vDZZ
 o6YZX8vGhEQuEYmUkilwiv79em960WzLMsXNjg9SwIBAAA=
X-Change-ID: 20261122-b4-tegra-dc-bw-detached-planes-573a8a34d02c
To: Thierry Reding <thierry.reding@kernel.org>, 
 Mikko Perttunen <mperttunen@nvidia.com>
Cc: David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jonathan Hunter <jonathanh@nvidia.com>, Dmitry Osipenko <digetx@gmail.com>, 
 dri-devel@lists.freedesktop.org, linux-tegra@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082968; l=2595;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=uhfiSJJkXw9rJ5r4ifX9JkNjafiU7BcijiCKvV+1jVg=;
 b=oX9QRxiIpAsM+eHVpyC6CJlIvtEoYZVrhZY37c2ZOnTchMW2KphRIKexp+qYEkeab5XgqnRf5
 MHb2wTqfmRSBd+BIrwJTb24xcLbnFAYzwgiriwHzI5X8b9be/5wutAQ
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a CRTC is disabled, tegra_crtc_update_memory_bandwidth() removes
the bandwidth requests of the planes in the new CRTC state's plane_mask
and returns early. That covers DPMS off, which leaves the planes
attached. Userspace may instead disable the CRTC and detach its planes
in the same commit, as wlroots-based compositors do when they turn an
output off. The new plane_mask is then empty, nothing is removed, and
the planes keep their requests while nothing is scanned out.

On a Tegra Note 7 (Tegra114) under sway with the output off, dc0 still
requests 245760 kB/s average and 1098832 kB/s peak from the memory
controller, and the EMC does not go below 102 MHz.

Walk the planes in the old CRTC state's plane_mask instead. For DPMS
off the old and new masks are the same.

Fixes: 04d5d5df9df7 ("drm/tegra: dc: Support memory bandwidth management")
Signed-off-by: Erik Peterson <emcp@enser.io>
---
Tested on a Tegra Note 7 (Tegra114) under sway with next-20261218 plus
pending Tegra114 patches and other Tegra Note 7 fixes, with and without
this patch. With it, the request is 0 while the output is off and
returns when the output is turned on, and the EMC goes down to 12 MHz.
Other Tegra generations were not tested.
---
Changes in v2:
- Code comment no longer names a compositor
- Changelog: figures measured on linux-next
- Tested on linux-next; the test notes are below the --- line
- Link to v1: https://lore.kernel.org/r/20261122-b4-tegra-dc-bw-detached-planes-v1-1-e81ecc31c031@enser.io
---
 drivers/gpu/drm/tegra/dc.c | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/tegra/dc.c b/drivers/gpu/drm/tegra/dc.c
index c9df14544ced..80e04c51f478 100644
--- a/drivers/gpu/drm/tegra/dc.c
+++ b/drivers/gpu/drm/tegra/dc.c
@@ -2127,9 +2127,11 @@ tegra_crtc_update_memory_bandwidth(struct drm_crtc *crtc,
 		/*
 		 * When CRTC is disabled on DPMS, the state of attached planes
 		 * is kept unchanged. Hence we need to enforce removal of the
-		 * bandwidths from the ICC paths.
+		 * bandwidths from the ICC paths. Planes may also be detached
+		 * in the same commit, so walk the old state's plane mask.
 		 */
-		drm_atomic_crtc_for_each_plane(plane, crtc) {
+		drm_for_each_plane_mask(plane, crtc->dev,
+					old_crtc_state->plane_mask) {
 			tegra = to_tegra_plane(plane);
 
 			icc_set_bw(tegra->icc_mem, 0, 0);

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261122-b4-tegra-dc-bw-detached-planes-573a8a34d02c

Best regards,
--  
Erik Peterson <emcp@enser.io>

