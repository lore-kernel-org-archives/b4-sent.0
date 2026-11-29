From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:27:38 +0400
Subject: [PATCH] drm/nouveau/gsp: Set the registry value length before
 copying it
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-c18-v1-1-d4809e8f064b@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDQyNL3WKjAt1kQwtdAwtzk+SUFBMLoyRDJaDqgqLUtMwKsEnRsRB+cWl
 SVmpyCUi7Um0tAAf7PUlrAAAA
X-Change-ID: 20261129-s2p-c18-0874cdd482b1
To: Lyude Paul <lyude@redhat.com>, Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Kees Cook <kees@kernel.org>, "Gustavo A. R. Silva" <gustavoars@kernel.org>, 
 Timur Tabi <ttabi@nvidia.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 linux-hardening@vger.kernel.org, stable@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937259; l=1822;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=/k/dzkmKH4NdLUIuNOjoZmUvIQ1syx6naLnCc7IJT0U=;
 b=HpcGkLV23lGMgJNGkcKXJnW3XPv1bFiJDeFDzE5husXzgyoHRRXdgU01S6IDqbHzmipyDkSRL
 hfL3lMzmawLBOFqksQ3BddCI95dskbkaYjMW6nBUnVNnxmLe8An7t/y
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

binary[] in struct registry_list_entry is annotated __counted_by(vlen),
but add_registry() copies the value into it before vlen is set, and the
entry comes from kmalloc(). With FORTIFY_SOURCE and a compiler that
supports counted_by, the memcpy() is checked against an uninitialized
length and can trigger a fortify panic for string entries given with
NVreg_RegistryDwords.

Set vlen right after the allocation.

Fixes: b58a0bc904ff ("nouveau: add command-line GSP-RM registry support")
Cc: stable@vger.kernel.org
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/gsp.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/gsp.c b/drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/gsp.c
index fe590a045d70..e10e41879639 100644
--- a/drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/gsp.c
+++ b/drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/gsp.c
@@ -426,6 +426,8 @@ static int add_registry(struct nvkm_gsp *gsp, const char *key,
 	if (!reg)
 		return -ENOMEM;
 
+	reg->vlen = length;
+
 	switch (type) {
 	case REGISTRY_TABLE_ENTRY_TYPE_DWORD:
 		reg->dword = *(const u32 *)(data);
@@ -443,7 +445,6 @@ static int add_registry(struct nvkm_gsp *gsp, const char *key,
 
 	memcpy(reg->key, key, nlen);
 	reg->klen = nlen;
-	reg->vlen = length;
 	reg->type = type;
 
 	list_add_tail(&reg->head, &gsp->registry_list);

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-c18-0874cdd482b1

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

