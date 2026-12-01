From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Subject: [PATCH 0/2] ASoC: fix devm use in pcm512x and wm8994
Date: Tue, 01 Dec 2026 23:25:48 +0400
Message-Id: <20261201-s2p-lpr-asoc-v1-0-bd21e3a7a9ae@mbzuai.ac.ae>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDQAxA0atI1g2YKCK9irgYx6iRosPEFkG8u
 6NdvsX/B5hEFYN3dkCUn5quSwK9MvCTW0ZB7ZOBc66Ic0LjgJ8Q0dnqsa8L4YI6XzqClIQog+7
 Prmn/tm83i9/uB5znBY60agRwAAAA
X-Change-ID: 20261201-s2p-lpr-asoc-d83e231bc4a1
To: Kevin Lu <kevin-lu@ti.com>, Baojun Xu <baojun.xu@ti.com>, 
 Sen Wang <sen@ti.com>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>, Peter Rosin <peda@lysator.liu.se>, 
 Krzysztof Kozlowski <krzk@kernel.org>, 
 Sylwester Nawrocki <s.nawrocki@samsung.com>, 
 Charles Keepax <ckeepax@opensource.cirrus.com>, 
 Shenghao Ding <shenghao-ding@ti.com>
Cc: linux-sound@vger.kernel.org, patches@opensource.cirrus.com, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153153; l=1204;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=xw05a83034GZOaWnXQ4qebZcpsuY+dub4HnYDG2SZhQ=;
 b=DnkeI4xWZlJS+GejMr+lp1x5qkSV6hmS/YLJHaKQOVVfcqARY+oYv0Qiu0AzcU+2O/5HsyLQw
 XYzziwneehMDcUMaZqPCo6H+POKZkLuiI/P1SjZ7uYUTYmavQaPiBqz
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

pcm512x allocates with devm on every stream open. wm8994 gets its
MCLK clocks with devm on the parent MFD device but keeps them in its
own private data, which is freed first on unbind.

I found this with spec2patch. I model-checked the probe and remove paths
of the driver with CBMC against formal specifications of the kernel APIs
it calls. The specifications are checked against the kernel source, and
some of them are proved in Rocq against a transcription of the kernel
code. I also checked lock usage separately. With the help of an AI
coding assistant (Claude); I reviewed the analysis and the fix.
Compile-tested only, not tested on hardware.

To: Shenghao Ding <shenghao-ding@ti.com>

---
Arina Kharlamova (2):
      ASoC: pcm512x: Keep the no-PLL constraint in the private data
      ASoC: wm8994: Put the MCLK clocks when the codec is unbound

 sound/soc/codecs/pcm512x.c | 13 +++++--------
 sound/soc/codecs/wm8994.c  | 15 +++++++++++++--
 2 files changed, 18 insertions(+), 10 deletions(-)
---
base-commit: 20ee6031645dbed8ddf8f4833edf415f3760607f
change-id: 20261201-s2p-lpr-asoc-d83e231bc4a1

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

