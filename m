From: Weidong Wang <weidongw@illinois.edu>
Subject: [PATCH 0/3] ASoC: rt5682s, rt5682, rt5668: Fix the I2S1 data
 length for 8-bit
Date: Tue, 15 Dec 2026 17:53:19 -0600
Message-Id: <20261215-kbug-l2500-v1-0-462996521f68@illinois.edu>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAO/SIWsC/yXMQQ5AMBBA0avIrDVpJwiuIhZtDQZBWkQi7q5Yv
 sX/F3hyTB7K6AJHB3te5gAVR2B7PXckuAkGlJgpVKkYzd6JCVMpRatNXjSYFDrTEILVUcvnN6v
 q3343A9ntPcB9PylB+eduAAAA
X-Change-ID: 20261215-kbug-l2500-fab89d249a6a
To: Mark Brown <broonie@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>
Cc: Oder Chiou <oder_chiou@realtek.com>, 
 Derek Fang <derek.fang@realtek.com>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>, linux-sound@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797378799; l=1200;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=KHMn6uMDDj5RaJh4SbeIAe0kvgZ1QAO7YqyuxWlWm+M=;
 b=QWydueZ7CqUq4u+s4dKa2MYJUMyhZ8dv0xZZfbt/HKiJ+G3VWbga08+a/5IJfe1ynytZol7M9
 2QWiXJ7dSn7AxzCjkn/N2F32TFvabH9i/qQmE+VAP1+dY6HI+a1Owqx
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The hw_params() callbacks of rt5682s, rt5682 and rt5668 set the I2S1
data length field for 8-bit samples with the I2S2 constant, which has a
different encoding. An S8 stream on AIF1 is then configured as 16-bit
(rt5682s) or 32-bit (rt5682, rt5668). One patch per driver.

The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  sound/soc/codecs/rt5668.o sound/soc/codecs/rt5682.o
  sound/soc/codecs/rt5682s.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.

---
Weidong Wang (3):
      ASoC: rt5682s: Use the I2S1 data length value for 8-bit on AIF1
      ASoC: rt5682: Use the I2S1 data length value for 8-bit on AIF1
      ASoC: rt5668: Use the I2S1 data length value for 8-bit on AIF1

 sound/soc/codecs/rt5668.c  | 2 +-
 sound/soc/codecs/rt5682.c  | 2 +-
 sound/soc/codecs/rt5682s.c | 2 +-
 3 files changed, 3 insertions(+), 3 deletions(-)
---
base-commit: be5c4810e92e3a5e68109f9a45a13cc9d5d3e284
change-id: 20261215-kbug-l2500-fab89d249a6a

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

