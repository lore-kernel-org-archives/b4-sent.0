From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Subject: [PATCH 0/3] ASoC: codecs: Everest: fix clock and supply balance
Date: Tue, 01 Dec 2026 23:22:50 +0400
Message-Id: <20261201-s2p-asoc-es-v1-0-a628a12e89ad@mbzuai.ac.ae>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrB1IhhKKVxEXSTppx0UiGZWCe
 PemunyL/w9QrsIKQ3dA5V1USm6wfQfx4/ObUV7NQIacJWNRaUGvJSIrOu9SfCQKJjyhFUvlJN/
 rNk63dQszx/W/gPP8AbAmNS5vAAAA
X-Change-ID: 20261201-s2p-asoc-es-6a6fc4f2b0b8
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Binbin Zhou <zhoubinbin@loongson.cn>, Zhang Yi <zhangyi@everest-semi.com>, 
 David Yang <yangxiaohua@everest-semi.com>
Cc: linux-sound@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152973; l=1273;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=l1NWXWE4XExLzSJPx2fShC3JvBC0zTQ9oy9CrBGdxCY=;
 b=ZpwN5iIL1DpVLVTnFgBjEZ7ilGJK0YJz9t27jBbbKo5O7O/qy9ptn/pbtVHRfb0uDQVsPhAbj
 11l1wtpQJ/UBn5Lr7+JfKL7zMwB23m5BFNpzEphIMzCQSqVY3FNjL54
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fixes for unbalanced clock and supply handling in the es8323,
es8375 and es8326 drivers. The es8326 patch is last because it
changes when mclk is on; the first two do not depend on it.

I found these with spec2patch. I model-checked the probe and remove
paths of each driver with CBMC against formal specifications of the
kernel APIs they call. The specifications are checked against the kernel
source, and some of them are proved in Rocq against a transcription of
the kernel code. I also checked lock usage separately. With the help of
an AI coding assistant (Claude); I reviewed the analysis and the fix.
Compile-tested only, not tested on hardware.

---
Arina Kharlamova (3):
      ASoC: codecs: es8323: Remove mclk calls from es8323_set_bias_level
      ASoC: codecs: es8375: Disable core supplies on unbind
      ASoC: codecs: ES8326: Keep mclk enabled while the device is bound

 sound/soc/codecs/es8323.c |  8 --------
 sound/soc/codecs/es8326.c | 14 +-------------
 sound/soc/codecs/es8375.c | 13 +++++++++++++
 3 files changed, 14 insertions(+), 21 deletions(-)
---
base-commit: 20ee6031645dbed8ddf8f4833edf415f3760607f
change-id: 20261201-s2p-asoc-es-6a6fc4f2b0b8

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

