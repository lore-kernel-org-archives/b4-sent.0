From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Subject: [PATCH v3 0/2] ASoC: wm8994: fix the mic detect IRQ handling
Date: Tue, 01 Dec 2026 23:25:21 +0400
Message-Id: <20261201-s2p-v07-v3-0-c6f80695b6dc@mbzuai.ac.ae>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/2WNyw6CMBBFf4V0bUlnGl6u/A/joo9BaiISCo1K+
 HdbXJDo8iT3nLswT6Mjz47ZwkYKzrtHH0EeMmY61V+JOxuZocASABvuceBBVLyqCyiKVqMsLIv
 rYaTWPbfS+fJlP+sbmSnpadE5Pz3G13YVIO3+qwE4cLKyMaBtXVo63fV7Vi5XJlfEUjjgrqKAX
 cWo1sKClCWqEvSPuq7rBwmKMoPuAAAA
X-Change-ID: 20261129-s2p-v07-785155fb235d
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: Charles Keepax <ckeepax@opensource.cirrus.com>, 
 patches@opensource.cirrus.com, linux-sound@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153125; l=1935;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=lcLMTOTNePD2xKsUpIMpoum6w3EDPhx3fyu734lGAS4=;
 b=ytVbqlbT2Eounes2r5vrxnBauSyRI1XQUbmvNQvPvqeqDUUPmiuZCBmZqxkppS5YCpg1pKkZ5
 BQlNQZt++DjAHAroF8FqLFqBA420QwAyR+4tvSZtuxu9t32SwCU5pT7
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Patch 1 frees only the mic detect interrupt that probe really requested,
and falls back to the internal MIC1_DET interrupt when the platform one
cannot be requested. Patch 2 frees the Mic 2 short interrupt on
component remove, which has been left behind since 9b7c525dfaa9.

I found the first issue with spec2patch. I model-checked the probe and
remove paths of the driver with CBMC against formal specifications of
the kernel APIs it calls. The specifications are checked against the
kernel source, and some of them are proved in Rocq against a
transcription of the kernel code. I noticed the second one while
reworking the first. With the help of an AI coding assistant (Claude);
I reviewed the analysis and the fixes. Compile-tested only, not tested
on hardware.

---
Changes in v3:
- Rebase on broonie/sound for-next; v2 did not apply after
  905d79dffa3e ("ASoC: wm8994: drain delayed works on remove and
  probe error").
- Add patch 2, which frees the Mic 2 short IRQ on component remove.
- Link to v2: https://patch.msgid.link/20261201-s2p-v07-v2-1-80d13362a61b@mbzuai.ac.ae

Changes in v2:
- Fall back to the internal MIC1_DET interrupt when the platform one
  cannot be requested, and free the internal one in remove() and on
  the probe error path only when it was requested (Mark).
- Drop the Reviewed-by from Charles, the patch changed.
- Link to v1: https://patch.msgid.link/20261129-s2p-v07-v1-1-ed39c1bd86de@mbzuai.ac.ae

---
Arina Kharlamova (2):
      ASoC: wm8994: free only the mic detect IRQ that was requested
      ASoC: wm8994: free the Mic 2 short IRQ on component remove

 sound/soc/codecs/wm8994.c | 43 +++++++++++++++++++++++++++++++------------
 1 file changed, 31 insertions(+), 12 deletions(-)
---
base-commit: 20ee6031645dbed8ddf8f4833edf415f3760607f
change-id: 20261129-s2p-v07-785155fb235d

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

