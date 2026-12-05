From: Jakub Ludera <jakub_ludera@tuta.io>
Date: Sat, 05 Dec 2026 19:02:05 +0100
Subject: [PATCH] drm/nouveau: fix NULL pointer dereference in
 nouveau_abi16_ioctl_get_zcull_info
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-drm-misc-next-v1-1-c650fab79cf9@tuta.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBBA0avIrE1SjVq4ilhoOxiJkg4iEXdXL
 N/i/wuEIpNAnV0Q6WDhJSQUeQZu7MJAyD4ZtNJVoZVBH2ecWRwGOjc01tveqtKUvoPUrJF6Pr9
 f0/6W3U7ktncC9/0AniX2RXEAAAA=
X-Change-ID: 20261205-drm-misc-next-5bdbfb0454da
To: Lyude Paul <lyude@redhat.com>, Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Mel Henning <mhenning@darkrefraction.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Jakub Ludera <jakub_ludera@tuta.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796493743; l=1409;
 i=jakub_ludera@tuta.io; s=20261205; h=from:subject:message-id;
 bh=oEyV1chq+Lvx4mCrPalE+GjP4u/bq0bP27nUiJjFlfA=;
 b=LJuamRgbxlyK/UwnqNYWrJ24pjC9jw4Dk9kunkldaQ8fvqWab3NRjZX1d/1OYNw8STzRsdiK7
 0DwBArx7SXgBr/FieLRVkJVYjnKTTiIGWy9e/B6PWAdJAecjE1+5HM3
X-Developer-Key: i=jakub_ludera@tuta.io; a=ed25519;
 pk=PUqucmFLe292OYjR65M4jI5TnRJKljObf0+4MHb+N7c=
X-Endpoint-Received: by B4 Relay for jakub_ludera@tuta.io/20261205 with auth_id=1760
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the Graphics (GR) engine fails to initialize (for example, when
the required signed firmware blobs are unavailable), nvxx_gr(drm)
returns NULL. Calling DRM_IOCTL_NOUVEAU_GET_ZCULL_INFO from userspace
then dereferences a NULL pointer when checking gr->has_zcull_info.

Check that gr is non-NULL before dereferencing it so the ioctl cleanly
returns -ENOTTY instead of triggering a kernel Oops.

Fixes: 196b2b95fec4 ("drm/nouveau: Add DRM_IOCTL_NOUVEAU_GET_ZCULL_INFO")
Cc: stable@vger.kernel.org
Signed-off-by: Jakub Ludera <jakub_ludera@tuta.io>
---
 drivers/gpu/drm/nouveau/nouveau_abi16.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/nouveau/nouveau_abi16.c b/drivers/gpu/drm/nouveau/nouveau_abi16.c
index edf867c1fdcb..2bd5fe874e3b 100644
--- a/drivers/gpu/drm/nouveau/nouveau_abi16.c
+++ b/drivers/gpu/drm/nouveau/nouveau_abi16.c
@@ -340,7 +340,7 @@ nouveau_abi16_ioctl_get_zcull_info(ABI16_IOCTL_ARGS)
 	struct nvkm_gr *gr = nvxx_gr(drm);
 	struct drm_nouveau_get_zcull_info *out = data;
 
-	if (gr->has_zcull_info) {
+	if (gr && gr->has_zcull_info) {
 		const struct nvkm_gr_zcull_info *i = &gr->zcull_info;
 
 		out->width_align_pixels = i->width_align_pixels;

---
base-commit: b5a1ab58fb6535064d79c26f3d53936e88769339
change-id: 20261205-drm-misc-next-5bdbfb0454da

Best regards,
--  
Jakub Ludera <jakub_ludera@tuta.io>

