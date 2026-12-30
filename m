From: Zakaria Mahsin <zakariamahsin@gmail.com>
Date: Wed, 30 Dec 2026 18:44:36 -0500
Subject: [PATCH] drm/nouveau/kms: fix dithering_depth property comparison
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-nouveau-dithering-depth-v1-1-c44bbd060d74@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MQQqAIBBA0avErBswpaKuEi1KZ3I2GloRRHdPW
 v7F+w9kSkIZxuqBRJdkiaFEU1dg/RI2QnGlQSvdNdooDPG8aDnRyeELDRs62g+P7cpDy2x7xwa
 K3hOx3P95mt/3A8fdoxZpAAAA
X-Change-ID: 20261230-nouveau-dithering-depth-5bf95ffc7df3
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Zakaria Mahsin <zakariamahsin@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798674300; l=1152;
 i=zakariamahsin@gmail.com; s=20261230; h=from:subject:message-id;
 bh=qcmHg8HarC19Hy5NplCdKMvDRsKzRNCMUjfaDcYkuJM=;
 b=/dTTtXwktuWcJCUmh7sLahw2m15TkKpUI9+8zMX1dW24CcfLCjT7jIfCXTIn+uaF0q//1859y
 ZqVV3v/wpQIDpZfluSFOgRqBbN3LpGgS72+35Sc4o1oT3A+XAL0pUWN
X-Developer-Key: i=zakariamahsin@gmail.com; a=ed25519;
 pk=WukH/6OoGhMOIA/gLTqU78a8g33CbROoxyCWwJGYQuc=
X-Endpoint-Received: by B4 Relay for zakariamahsin@gmail.com/20261230 with auth_id=2057
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In nouveau_conn_atomic_set_property(), handling of the dithering_depth
property erroneously compares val against asyc->dither.mode instead of
asyc->dither.depth. Fix the comparison so updating dithering_depth works
properly when val matches the current dithering_mode.

Signed-off-by: Zakaria Mahsin <zakariamahsin@gmail.com>
---
 drivers/gpu/drm/nouveau/nouveau_connector.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/nouveau/nouveau_connector.c b/drivers/gpu/drm/nouveau/nouveau_connector.c
index ebaa29fcd..435cda0ef 100644
--- a/drivers/gpu/drm/nouveau/nouveau_connector.c
+++ b/drivers/gpu/drm/nouveau/nouveau_connector.c
@@ -195,7 +195,7 @@ nouveau_conn_atomic_set_property(struct drm_connector *connector,
 		}
 	} else
 	if (property == disp->dithering_depth) {
-		if (asyc->dither.mode != val) {
+		if (asyc->dither.depth != val) {
 			asyc->dither.depth = val;
 			asyc->set.dither = true;
 		}

---
base-commit: f69035c81d74357401522b7e4275fa6d7f482a85
change-id: 20261230-nouveau-dithering-depth-5bf95ffc7df3

Best regards,
-- 
Zakaria Mahsin <zakariamahsin@gmail.com>

