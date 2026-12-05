From: Maoyi Xie <maoyixie.tju@gmail.com>
Subject: [PATCH 0/4] media: cx18, ivtv: fix four out-of-bounds accesses
Date: Sun, 06 Dec 2026 01:05:09 +0800
Message-Id: <20261206-cx18-ivtv-bounds-v1-0-8d451af5ec19@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAEVEFGsC/2WMTQ6CMBBGr0Jm7SS0hKbxKsZFO4wyLorpQENCu
 LutLl2+7+cdoJyFFa7dAZmLqCypgrl0QHNIT0aZKoPtrTO2d0i78ShlLRiXLU2K5GgIwfrR+RH
 q7Z35IftXebv/WLf4Ylqbpy1iUMaYQ6K5RX/G1sN5fgBC1eSynAAAAA==
X-Change-ID: 20261206-cx18-ivtv-bounds-c6c3aa285685
To: Andy Walls <awalls@md.metrocast.net>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, Maoyi Xie <maoyixie.tju@gmail.com>, 
 Hans Verkuil <hverkuil@kernel.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796490309; l=1204;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=d/lTFE+CtRKyaA36Nh70FWu4HLZaMkKOi+NV9vzFR3k=;
 b=/M0ZrWLRYS2n79viPuXFdspAZpfSuUZ/s8YFObjFOc+N8fdIj5QdND9m/GE7N6vXoHy5shROo
 J6FPShd8tl6C3EBASpmL3VhK5pzPEtuKNI894bfmxYe+flcdRsg3hpr
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

cx18 and ivtv have the same two out-of-bounds accesses. Neither needs
a faulty card. An application can make the ALSA PCM copy write past its
buffer (patches 1 and 2). The pack header check reads up to 8 bytes
past the data (patches 3 and 4).

Found with a CodeQL-based static analysis tool that we are developing.
Each case was reproduced in a userspace harness. Not tested on hardware.
Compile-tested with W=1 on next-20261116.

I used an LLM to help write the harness and these patches.

---
Maoyi Xie (4):
      media: cx18: keep the ALSA PCM copy inside the buffer
      media: ivtv: keep the ALSA PCM copy inside the buffer
      media: cx18: keep the pack header check inside the buffer
      media: ivtv: keep the pack header check inside the buffer

 drivers/media/pci/cx18/cx18-alsa-pcm.c | 13 +++++++++++++
 drivers/media/pci/cx18/cx18-fileops.c  |  4 ++++
 drivers/media/pci/ivtv/ivtv-alsa-pcm.c | 13 +++++++++++++
 drivers/media/pci/ivtv/ivtv-fileops.c  |  4 ++++
 4 files changed, 34 insertions(+)
---
base-commit: fd568e1139cc43b39fad1108463d1f7681d82ce2
change-id: 20261206-cx18-ivtv-bounds-c6c3aa285685

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

