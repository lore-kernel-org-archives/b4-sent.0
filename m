From: Maoyi Xie <maoyixie.tju@gmail.com>
Subject: [PATCH 0/3] media: chips-media: wave5: Check three values from the
 firmware
Date: Tue, 08 Dec 2026 20:43:57 +0800
Message-Id: <20261208-wave5-fw-values-v1-0-95e26d68152b@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAI37F2sC/12MywrCMBBFf6XM2oG2JEX9FXGRpDc2IlEybSqU/
 ruJ7lye+zgbCVKA0LnZKCEHCc9YoDs05CYTb+AwFqa+7Yeub4+8mgzNfuVsHguERwxa6ROUd4r
 K65Xgw/trvFx/LIu9w81VUxfWCNgmE91Uo39hrWnfPzC/FdKaAAAA
X-Change-ID: 20261208-wave5-fw-values-de65459e4fc4
To: Nas Chung <nas.chung@chipsnmedia.com>, 
 Jackson Lee <jackson.lee@chipsnmedia.com>
Cc: Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Maoyi Xie <maoyixie.tju@gmail.com>, 
 Nicolas Dufresne <nicolas.dufresne@collabora.com>, 
 linux-media@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796733837; l=1296;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=4hI+s6YswSDIBTQNP4OBHFJ8k6zuHXPP5W/dFBDiQ/0=;
 b=o7W2cwGz4Jq0Nl5xsVaEcTV8IIIFa0RiSkvr2HDyAJB5YGfbO9Avq0axMH+NbiIAFh6c7pIEs
 nwt07roHUjBBoGI0IibJe0gj/C34p42YIZkVAiHfiUFSEHGD9qla18C
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The wave5 encoder uses the frame buffer count and the source index from
the firmware without a range check. The decoder checks its frame buffer
count only after wave5_prepare_fb() has filled the arrays. The patches
are independent.

Patches 1 and 2 fix bugs found with a CodeQL-based static analysis tool
that we are developing. I noticed the decoder bug during an LLM-assisted
review of them. Sashiko had reported it in June. Each case was
reproduced in a userspace harness under AddressSanitizer. Not tested on
hardware. Compile-tested with W=1 on next-20261116.

I used an LLM to help write the harnesses and these patches.

---
Maoyi Xie (3):
      media: chips-media: wave5: Check the encoder frame buffer count
      media: chips-media: wave5: Check the encoder source index
      media: chips-media: wave5: Check the decoder frame buffer count

 drivers/media/platform/chips-media/wave5/wave5-vpu-dec.c | 3 +++
 drivers/media/platform/chips-media/wave5/wave5-vpu-enc.c | 6 ++++++
 drivers/media/platform/chips-media/wave5/wave5-vpuapi.c  | 5 ++++-
 3 files changed, 13 insertions(+), 1 deletion(-)
---
base-commit: 8fd1cd28e9f96e85d2381a046ba2519dbd46c606
change-id: 20261208-wave5-fw-values-de65459e4fc4

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

