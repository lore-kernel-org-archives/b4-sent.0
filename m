From: Shahak Morag <smorag@akamai.com>
Date: Tue, 29 Dec 2026 14:55:58 +0200
Subject: [PATCH] drm/nouveau: check push buffer range before writing the
 return jump
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-p-16-v1-1-b2867d778b6c@akamai.com>
X-B4-Tracking: v=1; b=H4sIAN2tM2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyML3QJdQzNdw2STVONEE1MDUwtjJaDSgqLUtMwKsDHRsRB+cWlSVmp
 yCUivUm0tAGFu9vRoAAAA
X-Change-ID: 20261228-p-16-1c4e3a450583
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Ben Skeggs <bskeggs@redhat.com>, Francisco Jerez <currojerez@riseup.net>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Arad Cohen <arcohen@akamai.com>, stable@vger.kernel.org, 
 Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798548957; l=2377;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=jwJ2C3XXNGGZqcj95pDXn05EJmXV8/7VQgobx3PYQtk=;
 b=mhGNfkK6xO9EZXJyiQJDV34YO1HjUfBCWZEq8Rg5q5gAbqGrh8Eb5+9PT6Jr85ZEv50Aq3ctG
 Rdn1k60F2ndB154jMcaCGV1JklawSU5mau0WpjaEuy4z1LhSAECKnz4
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On chipsets below 0x25 without a GPFIFO channel,
nouveau_gem_ioctl_pushbuf() writes the return jump into the user's push
buffer with nouveau_bo_wr32() at (push[i].offset + push[i].length - 8) / 4.
Offset and length are u64 values from userspace and are never checked
against the size of the buffer object, and nouveau_bo_wr32() does no
bounds check, so the write can land outside the kernel mapping of the
buffer object.

Commit 2fc87d37be1b ("drm/nouveau: fix u32 overflow in pushbuf reloc
bounds check") fixed the bounds check of the relocations in the same
ioctl, but the push entries are not checked at all.

Before emitting anything on this path, reject push entries whose
offset + length overflows, is below 8 or is beyond the end of the
buffer object.

Found with an AI-assisted code review (Claude Code).
Compile-tested only; not tested on pre-NV25 hardware.

Fixes: a1606a9596e5 ("drm/nouveau: new gem pushbuf interface, bump to 0.0.16")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
 drivers/gpu/drm/nouveau/nouveau_gem.c | 15 +++++++++++++++
 1 file changed, 15 insertions(+)

diff --git a/drivers/gpu/drm/nouveau/nouveau_gem.c b/drivers/gpu/drm/nouveau/nouveau_gem.c
index 51188be57221..5648da5c3c55 100644
--- a/drivers/gpu/drm/nouveau/nouveau_gem.c
+++ b/drivers/gpu/drm/nouveau/nouveau_gem.c
@@ -895,6 +895,21 @@ nouveau_gem_ioctl_pushbuf(struct drm_device *dev, void *data,
 			PUSH_DATA(&chan->chan.push, 0);
 		}
 	} else {
+		/* The return jump is written at the end of each push buffer. */
+		for (i = 0; i < req->nr_push; i++) {
+			struct nouveau_bo *nvbo = (void *)(unsigned long)
+				bo[push[i].bo_index].user_priv;
+			u64 end;
+
+			if (unlikely(check_add_overflow(push[i].offset,
+							push[i].length, &end) ||
+				     end < 8 || end > nvbo->bo.base.size)) {
+				NV_PRINTK(err, cli, "push %d outside of bo\n", i);
+				ret = -EINVAL;
+				goto out;
+			}
+		}
+
 		ret = PUSH_WAIT(&chan->chan.push, req->nr_push * (2 + NOUVEAU_DMA_SKIPS));
 		if (ret) {
 			NV_PRINTK(err, cli, "jmp_space: %d\n", ret);

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-16-1c4e3a450583

Best regards,
--  
Shahak Morag <smorag@akamai.com>

