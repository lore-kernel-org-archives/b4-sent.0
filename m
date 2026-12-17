From: Dave Airlie <airlied@redhat.com>
Subject: [PATCH v5 0/2] drm/nouveau: don't wait for fences on bo moves
 always
Date: Thu, 17 Dec 2026 14:36:26 +1000
Message-Id: <20261217-nouveau-bo-wait-v5-0-17adcaaedddc@redhat.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4XNS47CMAyA4augrDFKnLRpWXEPNIs8HJoFDUpLZ
 kaodyewAlWI5W/Zn29sohxpYvvNjWUqcYpprNFsN8wNZjwRRF+bIcdWIO9hTNdC5go2wa+JM1A
 ngmu9dbZpWL26ZArx7ykef2oPcZpT/n8+KOIx/WwVAQKCaqUixbVw/pDJD2beuXRmD6zgFwArQ
 DagcMr3dWsFyBdAqDUggYPsqbN9FzhqXAHqFdBrQFVAt1r5BqXkxr4By7LcAeexmJdyAQAA
X-Change-ID: 20261209-nouveau-bo-wait-e81fc6dbcb55
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Dave Airlie <airlied@redhat.com>, "Thomas H.P. Andersen" <phomes@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=1445; i=airlied@redhat.com;
 h=from:subject:message-id; bh=p045jCnmwVSms9sXeRKGHBW5VaArmFaPHXSKcK4UAm4=;
 b=owEBbQKS/ZANAwAKAQx081l5xIa+AcsmYgBrI2bMb6aLRmxOoPpwklqCCjCgn1HYqSdyq8waX
 mRyaEV6242JAjMEAAEKAB0WIQQQptkdobBb0p9t66wMdPNZecSGvgUCayNmzAAKCRAMdPNZecSG
 vsYFEACgXu0L7kBWVwCxTubobSQcW6zU8OIxnQsmVixzxfNGuvNZM/l4r8CJXQH8UTCHO+XC6LJ
 aDKeEDLt33sicsEPS60T667VH6zHfCvo2za7tXQBAJlb3mPgTKtpKmECN3g0pC+z0XisJ2uZbJm
 GE2IFzgHf0bB+94QFimC9hDtK70oYF/wKZV9DHZ4SRP/+wht4meeyppp+AIe182mXo6cdB2p3Gp
 6Sal7fcUx88qH0oO4CJVILrsnA0Q7QqiH6mFgxnVZ/fpRX8BT0ygBA8OvDI0sOMFNoe9r/CVqTE
 THavlpqKUubXLAgL1drfVe/DLwg3DmMq94ykVHCElmFn3N3SVh3hJaTRdq9eBrXR7xJFl0moZNg
 3oE5ELmC3zyJbuvqkQCKL57iG4PpYZSrUXrZRXpz+IpxT9PkyGKoYJI+Rufh4+O5hqFDSAa9E/v
 XHCCh7d3TEwqcMWSJ5itPORJd0onVR4ff9D1swCQNy0NUK6+6vQrZ5DW0LQ63VWW75toaQz8reA
 TOFzR3gg9nyrIopDyQzY0g9uVDQU8cuVkxf6Mw3fNUkNPQ4OO3bVPIcX9qzwx0jhi8v0PFz8SCH
 ZXoCdgwen3G6RE6A9AREQmZKDkoQOFvjrGsoqeyqPz8dD+4WPwxPdMSlhrrJGvBiKvFyYVJFoPC
 hgpSFlc5tpEGYEA==
X-Developer-Key: i=airlied@redhat.com; a=openpgp;
 fpr=10A6D91DA1B05BD29F6DEBAC0C74F35979C486BE
X-Endpoint-Received: by B4 Relay for airlied@redhat.com/default with auth_id=1321
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Sashiko identified a bug in nv10->40 fence handling while reviewing
fixes for this. That and Moham review identified even more problems.

Fix those and add the completed fix for not waiting for bo moves.

---
Changes in v5:
- rework fence ordering to avoid possible legacy fence hang (Sashiko)
- Link to v4: https://lore.kernel.org/r/20261217-nouveau-bo-wait-v4-0-7674d52330ab@redhat.com

Changes in v4:
- fix the old fence paths even more (Sashiko + Moham)
- Link to v3: https://lore.kernel.org/r/20261214-nouveau-bo-wait-v3-0-39e8b98f0272@redhat.com

Changes in v3:
- fix the old fence tile paths (Sashiko)
- add back the wait for software copies (Sashiko)
- Link to v2: https://lore.kernel.org/r/20261209-nouveau-bo-wait-v2-1-ebf21c4d9026@redhat.com

Changes in v2:
- Handle sashiko review, and just ship sync for new bos
- Link to v1: https://lore.kernel.org/r/20261209-nouveau-bo-wait-v1-1-f4634e4071cd@redhat.com

---
Dave Airlie (2):
      drm/nouveau: fix fence handling in the pre-Tesla tiling code
      drm/nouveau: don't wait for buffer idle on every move

 drivers/gpu/drm/nouveau/nouveau_bo.c  | 98 +++++++++++++++++++++--------------
 drivers/gpu/drm/nouveau/nouveau_drv.h |  2 +-
 2 files changed, 61 insertions(+), 39 deletions(-)
---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261209-nouveau-bo-wait-e81fc6dbcb55

Best regards,
-- 
Dave Airlie <airlied@redhat.com>

