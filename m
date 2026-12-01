From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Subject: [PATCH 0/6] ASoC: codecs: Fix runtime PM handling on probe failure
 and unbind
Date: Tue, 01 Dec 2026 23:06:59 +0400
Message-Id: <20261201-s2p-asoc-rpm-v1-0-477189293ad4@mbzuai.ac.ae>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrB1IUuiEXkVcmDjWEaoho1IQ7
 25sl2/x/wHKWVjhVR2QeReVZS6wdQVx7OY3o/TF4Ix7WmcsqkvY6RIxpw8SPQINvafgCUqSMg/
 y/e2a9m/dwsRxvR9wnhfMEVSscAAAAA==
X-Change-ID: 20261201-s2p-asoc-rpm-773b7fd87b87
To: David Rhodes <david.rhodes@cirrus.com>, 
 Richard Fitzgerald <rf@opensource.cirrus.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Charles Keepax <ckeepax@opensource.cirrus.com>, 
 Zhang Yi <zhangyi@everest-semi.com>, Oder Chiou <oder_chiou@realtek.com>, 
 ChiYuan Huang <cy_huang@richtek.com>, 
 Srinivas Kandagatla <srini@kernel.org>
Cc: linux-sound@vger.kernel.org, patches@opensource.cirrus.com, 
 linux-arm-msm@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152210; l=1579;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=WhjJrSKI1tickqfz3npILDuXmjI+k33hdcZpNLumm3w=;
 b=qUdyouChJeZC6n+2uM+9C/RxBacuQGUn/DbqDRdMHqMpLdw8kJVLgy3X6g6szjPKECj04pXxP
 1jsInnp3JK7C5PgIr+F+us9rZPx0STA+SpZZPnZFVvspsI1p8pw7rGY
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Six codec drivers leave runtime PM enabled, or keep a runtime PM
reference, when probe fails or when the driver is unbound. In five of
them a later probe then warns about an unbalanced pm_runtime_enable().

I found these with spec2patch. I model-checked the probe and remove
paths of each driver with CBMC against formal specifications of the
kernel APIs they call. The specifications are checked against the kernel
source, and some of them are proved in Rocq against a transcription of
the kernel code. I also checked lock usage separately. With the help of
an AI coding assistant (Claude); I reviewed the analysis and the fix.
Compile-tested only, not tested on hardware.

---
Arina Kharlamova (6):
      ASoC: cs35l33: Disable runtime PM on component registration failure
      ASoC: cs35l34: Disable runtime PM on component registration failure
      ASoC: cs47l24: Disable runtime PM on probe failure
      ASoC: es9356: disable runtime PM in remove unconditionally
      ASoC: codecs: rtq9128: Drop runtime PM reference on probe errors
      ASoC: codecs: wsa881x: Disable runtime PM on unbind

 sound/soc/codecs/cs35l33.c | 1 +
 sound/soc/codecs/cs35l34.c | 1 +
 sound/soc/codecs/cs47l24.c | 4 +++-
 sound/soc/codecs/es9356.c  | 3 +--
 sound/soc/codecs/rtq9128.c | 7 ++++---
 sound/soc/codecs/wsa881x.c | 5 ++++-
 6 files changed, 14 insertions(+), 7 deletions(-)
---
base-commit: 20ee6031645dbed8ddf8f4833edf415f3760607f
change-id: 20261201-s2p-asoc-rpm-773b7fd87b87

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

