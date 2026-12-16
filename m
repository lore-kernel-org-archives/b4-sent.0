From: Dave Airlie <airlied@redhat.com>
Subject: [PATCH v4 0/2] drm/nouveau: don't wait for fences on bo moves
 always
Date: Thu, 17 Dec 2026 08:48:31 +1000
Message-Id: <20261217-nouveau-bo-wait-v4-0-7674d52330ab@redhat.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4XNSw7CIBCA4asY1o4BSh+48h7GBY/BsrAY2qKm6
 d2lXWka4/KfzHwzkR6jx54cdxOJmHzvQ5dD7HfEtKq7Inibm3DKK8aphC6MCdUIOsBD+QGwYc5
 UVhtdliRf3SM6/1zF8yV36/shxNf6ILFl+ttKDBg4URUCBa2ZsaeItlXDwYQbWbDE/wA8A6gdZ
 0ZYmbc2QPEBMLEFCqBQSGy0bBzlNf8C5nl+A+3MlasxAQAA
X-Change-ID: 20261209-nouveau-bo-wait-e81fc6dbcb55
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Dave Airlie <airlied@redhat.com>, "Thomas H.P. Andersen" <phomes@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=1261; i=airlied@redhat.com;
 h=from:subject:message-id; bh=NUoBD0xRPYy3Hx0tU3Dt104VBtHXAAbqDlCUqFj1Z1o=;
 b=owEBbQKS/ZANAwAKAQx081l5xIa+AcsmYgBrIxVGtyHyyeU8/fdxt18XXOPRDzGjYYA6XwGLm
 TIckgcQ58yJAjMEAAEKAB0WIQQQptkdobBb0p9t66wMdPNZecSGvgUCayMVRgAKCRAMdPNZecSG
 vg49EACRbcyBE7gUzPTNSjYOaEdkHf08YMjyumTbtAzKDSh2Xi1/KKLzkVS6uKCih6Ppw1ARQBv
 QfIBU/ZhWEfD0ugfIWni6lseQB2DNp/TLdSXaqdVwLN4w9eXdcu2d7vhXMn8FvuTI6+FHrZrMQr
 fEUiVPp7XefUxWIOoM/JTGHcM932iQjOkF9SOTxAVRohpFwmRPAGWFSx4aEzb5ADUwMaFGXh3N9
 +rJSVB/+R8CRudZXyD7BL/Pl4QUGdKTYGv5ILE09kkNG9Ycji7R0P7cT1js0ZxWDoEUYP4wRXAR
 se0RIKr1+eoQA4crYoR1R5SG2J/oXRkddoe0yDKs09dGWmdfvVOGbfujeeebhJJWg2/PJUghgPP
 HCfNcMXOl3ebaly/8/uVXzVUgvdGRnYk3i1IRqmHab5bKz60/T8pL8MHp22Prj4HUSioIHJln6T
 +XAgb1Gn/+zqVLXIrPG4700xXMnPEHpE1wY5INhRyxYKI5aJlLAsT+lnDB6a3TWGIGp/6XqWxTy
 T2XujZmGWDPXaptgguji5lmuBwisHKdOy1eQ9nLxcbCx188KouqI2LyIUz4bW/tHaTBdMg7jHCc
 vdhw9lYjvYgA+tttNnixuTPYjZBob3xPcDwupFLXjZJkBBVyZn6Xgv0tcGTtunDzrVmHp3SF0f6
 aN5ycQRW9/qevnQ==
X-Developer-Key: i=airlied@redhat.com; a=openpgp;
 fpr=10A6D91DA1B05BD29F6DEBAC0C74F35979C486BE
X-Endpoint-Received: by B4 Relay for airlied@redhat.com/default with auth_id=1321
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Sashiko identified a bug in nv10->40 fence handling while reviewing
fixes for this. That and Moham review identified even more problems.

Fix those and add the completed fix for not waiting for bo moves.

---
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

 drivers/gpu/drm/nouveau/nouveau_bo.c  | 79 ++++++++++++++++++++++++-----------
 drivers/gpu/drm/nouveau/nouveau_drv.h |  2 +-
 2 files changed, 55 insertions(+), 26 deletions(-)
---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261209-nouveau-bo-wait-e81fc6dbcb55

Best regards,
-- 
Dave Airlie <airlied@redhat.com>

