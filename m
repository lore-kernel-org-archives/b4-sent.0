From: Shahak Morag <smorag@akamai.com>
Date: Wed, 30 Dec 2026 16:48:56 +0200
Subject: [PATCH v2] drm/nouveau: check push buffer range before writing the
 return jump
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-p-16-v2-1-f6941c3e053c@akamai.com>
X-B4-Tracking: v=1; b=H4sIANcZNWsC/zWNyw6CMBBFf4XM2hpaoK2s/A/Doi2jjIZHWiQa0
 n+3QFye5NxzVwjoCQPU2QoeFwo0DgnEKQPXmeGBjNrEIHIhuRCaTYxLxl2JhSmrvNIFJHXyeKf
 Pnrk1B4e3faKbt+1mdBTm0X/3n4Vv3j95OZILZ5xZoaVqldJWuqt5md7Q2Y09NDHGH9dTU6irA
 AAA
X-Change-ID: 20261228-p-16-1c4e3a450583
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Francisco Jerez <currojerez@riseup.net>, Ben Skeggs <bskeggs@nvidia.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Arad Cohen <arcohen@akamai.com>, stable@vger.kernel.org, 
 Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798642136; l=2755;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=9iRH2p6bSTRL79GbpHCWi15nxMAum7MuqLHIlv9+aps=;
 b=RkAHfjPImV73jmZxNmdahaTUrfyftSX/fN6Mef1ml4u1zibcEms9vLhmhE41PrKXrLegeRQT9
 7l+VVUphMEjDA56wqwm8thni3eSgwCbM0LE+pNLrJKsdAgVAolEKiu7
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
ioctl, but the offset and length of the push entries are still not
checked.

Before emitting anything on this path, reject push entries that are
shorter than the 8 bytes of the return jump, whose offset + length
overflows, or that end beyond the end of the buffer object.

Found with an AI-assisted code review (Claude Code), not reproduced.
The fix and this message were written with AI assistance.
Compile-tested only; not tested on pre-NV25 hardware.

Fixes: a1606a9596e5 ("drm/nouveau: new gem pushbuf interface, bump to 0.0.16")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
Changes in v2:
- check that the push itself has room for the return jump, not only the
  buffer object (Sashiko)
- Link to v1: https://patch.msgid.link/20261229-p-16-v1-1-b2867d778b6c@akamai.com
---
 drivers/gpu/drm/nouveau/nouveau_gem.c | 16 ++++++++++++++++
 1 file changed, 16 insertions(+)

diff --git a/drivers/gpu/drm/nouveau/nouveau_gem.c b/drivers/gpu/drm/nouveau/nouveau_gem.c
index 51188be57221..4110e7f94e7e 100644
--- a/drivers/gpu/drm/nouveau/nouveau_gem.c
+++ b/drivers/gpu/drm/nouveau/nouveau_gem.c
@@ -895,6 +895,22 @@ nouveau_gem_ioctl_pushbuf(struct drm_device *dev, void *data,
 			PUSH_DATA(&chan->chan.push, 0);
 		}
 	} else {
+		/* The return jump is written to the last 8 bytes of each push. */
+		for (i = 0; i < req->nr_push; i++) {
+			struct nouveau_bo *nvbo = (void *)(unsigned long)
+				bo[push[i].bo_index].user_priv;
+			u64 end;
+
+			if (unlikely(push[i].length < 8 ||
+				     check_add_overflow(push[i].offset,
+							push[i].length, &end) ||
+				     end > nvbo->bo.base.size)) {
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

