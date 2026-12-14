From: Dave Airlie <airlied@redhat.com>
Subject: [PATCH v3 0/2] drm/nouveau: don't wait for fences on bo moves
 always
Date: Mon, 14 Dec 2026 13:34:26 +1000
Message-Id: <20261214-nouveau-bo-wait-v3-0-39e8b98f0272@redhat.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4XNOw7CMAyA4atUnglq0rRQJu6BGPJwqAcalKQBV
 PXupN0YEONv2Z9niBgII5yqGQJmiuTHEs2uAjOo8YaMbGkQtei4qHs2+imjmpj27KkoMTxyZzq
 rjW5bKFePgI5em3i5lh4oJh/e24PM1+lvK3PGmZNdI1HWB27sOaAdVNobf4cVy+IPIAqA2glup
 O3L1hewLMsHJkXOwvAAAAA=
X-Change-ID: 20261209-nouveau-bo-wait-e81fc6dbcb55
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Dave Airlie <airlied@redhat.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=1039; i=airlied@redhat.com;
 h=from:subject:message-id; bh=g6cfwgltvH/YAtO3lune3/q3y5O4FQdWnnOf/vqrU9c=;
 b=owEBbQKS/ZANAwAKAQx081l5xIa+AcsmYgBrH2PGPKHp/5ChOythFa++76B0j5r6a2Rjxrhnz
 VbhFaWDwTOJAjMEAAEKAB0WIQQQptkdobBb0p9t66wMdPNZecSGvgUCax9jxgAKCRAMdPNZecSG
 vqgLEACFiYsH9j4VutCNZJh6u3adLvDKT6BJEMpeF8XJirVyxKmCZvgeAZOhdt5nXPE/fcf/d02
 ZCi2P9KWMyTrUci0h7M3vm1Jm4tr5R2LKL7tr96+PHfIXACgFp9L9eSxT3tE3FPdYJ2fDZRH5R2
 NiPiHPS1aUfit+gF2vdqfvr2Zza+EWif0W+p25qoMqmftJHb5dJXzCMUOh2Q3+JCz3YgiGjqQln
 4UjZmOLJkMJWbJElXInMsEYzhOHuLR7splTmV/fTuqYgHeL4A5Hk3zXPsB+rIofMhRPq/6NUNc1
 NqeO6OUMrza737x02x8vkCOpBH6niKu6cRTHP6jbjBPILqVpqFPBUPZzgCMiyDw9mLYNf/zpPve
 J8JWzFSDQOJ0YAzuH06p5PDPeQEApmoafY36P2cAlOfh3asLShTR396XOwRMdgsQK0HRCMTXiSz
 dbs3QOi+P/2wEPy1UueqIjoGjPJ+cc4Wv9RrwhP5nC6JBWoCHLexbdrOEqYPOW0WCqVQa/TaNzD
 7w3Wk1gycMlbBvmFpbF9qFmeUNMUhEhDIRthugqASef3BiZPuaREDn0RliNycY7zRZjN1fxa1Ta
 KLPaKDVpgHhe6r/sWP5DbZMSTGsOAx0wPc7+5U84hZevUXMH9JeyADH5T9zh00kRNbUAOpJ94Es
 x9TEkOTaIT5WODg==
X-Developer-Key: i=airlied@redhat.com; a=openpgp;
 fpr=10A6D91DA1B05BD29F6DEBAC0C74F35979C486BE
X-Endpoint-Received: by B4 Relay for airlied@redhat.com/default with auth_id=1321
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Sashiko identified a bug in nv10->40 fence handling while reviewing
fixes for this.

Fix that and add the completed fix for not waiting for bo moves.

---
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

 drivers/gpu/drm/nouveau/nouveau_bo.c  | 46 +++++++++++++++++++++++++----------
 drivers/gpu/drm/nouveau/nouveau_drv.h |  2 +-
 2 files changed, 34 insertions(+), 14 deletions(-)
---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261209-nouveau-bo-wait-e81fc6dbcb55

Best regards,
-- 
Dave Airlie <airlied@redhat.com>

