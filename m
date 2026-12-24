From: Danila Dergachev <dderg@protonmail.com>
Date: Fri, 25 Dec 2026 00:45:41 +0100
Subject: [PATCH] drm/nouveau/dp: Skip zero-sized AUX transfers on all
 GSP-RM boards
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-nouveau-edid-segment-v1-1-9101fb741293@protonmail.com>
X-B4-Tracking: v=1; b=H4sIAKSuLWsC/yXMQQqDQAxG4atI1g1osC68SulCza+N4Fgmjgji3
 Tttl9/ivZMc0eDUFidF7Oa2hozqVtDw6sIENs0mKaWpRO4c1rSjSww1Zce0IGwsCkU9okbZU07
 fEaMdv+3j+benfsawfV90XR+YaqgKeAAAAA==
X-Change-ID: 20261225-nouveau-edid-segment-2dede4fe4e0b
To: Lyude Paul <lyude@redhat.com>, Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Danila Dergachev <dderg@protonmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798155964; l=3500;
 i=dderg@protonmail.com; s=20261224; h=from:subject:message-id;
 bh=y+pKHLiqm0yVQJgJqjimI+y2WM4YMdQZPbGbbyqeMBk=;
 b=p5jhSV0JsLNlUZ/+6Bws5JsBZEptL0YSEvg4PzoULIqEN+Zj8BJB0BFDBncO5TaZFBd6XUIM8
 HUBiaexaeefBAeLoBLJoArz45MewVX3BqP9N4YaAZN7vO6J7uW1cos+
X-Developer-Key: i=dderg@protonmail.com; a=ed25519;
 pk=h+8z5TnHTwRNEhiyJa3w1aPSP921hfFLUwUKWlQQlhM=
X-Endpoint-Received: by B4 Relay for dderg@protonmail.com/20261224 with auth_id=1992
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

EDID blocks 2 and up cannot be read over DisplayPort when GSP-RM drives
the AUX channel. They come back as copies of blocks 0 and 1, so every
mode a monitor describes only in those blocks is missing.

A Samsung Odyssey G93SC has three EDID blocks. On an RTX 4090 (AD102,
RM 570.144) its third block, a DisplayID extension, reads back as the
base block, which edid-decode reports as

  Block 2, Unknown EDID Extension Block 0x00

and none of the monitor's 5120x1440 modes are listed. The kernel log
also shows GSP rejecting AUX transactions, 16 times during boot on
this machine:

  gsp: cli:0xc1d00001 obj:0x00730000 ctrl cmd:0x00731341 failed: 0x0000ffff
  [drm] *ERROR* DP-2: invalid native reply 0x03

drm_dp_i2c_xfer() starts every I2C message with a zero-sized,
address-only transaction that has MOT set. r535_dp_aux_xfer() sends
every address-only transaction as a write with MOT cleared, which ends
the I2C transaction instead of starting one. For blocks 2 and up that
stop comes between the write to the E-DDC segment pointer and the read
that follows. A sink resets the segment pointer on a stop, so the read
returns segment 0 again.

Commit f0ddbb1eed18 ("drm/dp: add option to disable zero sized address
only transactions.") lets a driver leave those transactions out, and
nouveau asks for that on GB202 and newer. Ask for it whenever GSP-RM is
in use instead: r535_dp_aux_xfer() is shared by every GSP-RM board.

With this patch, block 2 reads as a DisplayID extension, the 5120x1440
modes that fit the link without DSC are listed, and the errors above
are gone. Tested on the hardware above only: no other GPU generation,
RM version or sink was tried.

This bug was found and this patch, including its changelog, was written
with an AI coding assistant (Claude Code). It was built and tested on
real hardware as described.

Fixes: 9e9944449023 ("drm/nouveau/disp/r535: initial support")
Signed-off-by: Danila Dergachev <dderg@protonmail.com>
---
I have the hardware described in the patch at hand (RTX 4090 with a
monitor whose EDID has three blocks) and can test other approaches or
a narrower condition on it.
---
 drivers/gpu/drm/nouveau/nouveau_connector.c | 8 +++++++-
 1 file changed, 7 insertions(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/nouveau/nouveau_connector.c b/drivers/gpu/drm/nouveau/nouveau_connector.c
index ebaa29fcd..0bf762746 100644
--- a/drivers/gpu/drm/nouveau/nouveau_connector.c
+++ b/drivers/gpu/drm/nouveau/nouveau_connector.c
@@ -49,6 +49,8 @@
 #include <nvif/class.h>
 #include <nvif/if0011.h>
 
+#include <subdev/gsp.h>
+
 struct drm_display_mode *
 nouveau_conn_native_mode(struct drm_connector *connector)
 {
@@ -1534,7 +1536,11 @@ nouveau_connector_create(struct drm_device *dev, int index)
 		nv_connector->aux.drm_dev = dev;
 		nv_connector->aux.transfer = nouveau_connector_aux_xfer;
 		nv_connector->aux.name = connector->name;
-		if (disp->disp.object.oclass >= GB202_DISP)
+		/* r535_dp_aux_xfer() turns every address-only transaction into
+		 * an I2C stop, which resets the E-DDC segment pointer before
+		 * EDID blocks 2 and up are read.
+		 */
+		if (nvkm_gsp_rm(nvxx_device(drm)->gsp))
 			nv_connector->aux.no_zero_sized = true;
 		drm_dp_aux_init(&nv_connector->aux);
 		break;

---
base-commit: 5eb3613c6c87bfb44d8c5758d021aee28320622b
change-id: 20261225-nouveau-edid-segment-2dede4fe4e0b

Best regards,
--  
Danila Dergachev <dderg@protonmail.com>

