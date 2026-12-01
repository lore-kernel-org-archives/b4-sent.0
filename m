From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Subject: [PATCH 0/6] ASoC: codecs: awinic: Fix component re-probe
Date: Tue, 01 Dec 2026 23:24:49 +0400
Message-Id: <20261201-awinic-reprobe-v1-0-febeb9df7d6a@mbzuai.ac.ae>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQqAIBBA4avErBNSwqirRAvTsaaFxdgfRHfPa
 vkt3rsgIhNGaLILGHeKNIcEmWdgRxMGFOSSQRVKS1VIYQ4KZAXjwnOPwruyrrSXzlgNKVoYPZ3
 fsO1+x62f0K7vBe77ATalLtlyAAAA
X-Change-ID: 20261201-awinic-reprobe-fd4976f1dac6
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Weidong Wang <wangweidong.a@awinic.com>, 
 anish kumar <yesanishhere@gmail.com>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>
Cc: linux-sound@vger.kernel.org, Marco Giunta <marco_giunta@outlook.it>, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153095; l=2043;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=BsPKgFoUEM3QrBfZcayHsmui9h/fuMyNGa3fIkbuMrY=;
 b=xCVIfS6OqfGK0Xn9CnfyhGVvB4qpuFI0mUNPc18Z5C/ORX3HfFBIOCiD5z15inm75w7BxtitH
 mSGAtwFa/j5CCjWN+MwdFNWN+T3rXrGa/KoDv18ngRQRuOmeOoqwIpb
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Five Awinic amplifier drivers load their firmware file in the component
probe, which runs again on every card bind. Patch 1 makes the shared
parser start from an empty profile list on each load. Patches 2-6 free
the copy of the firmware file when the component is removed.

I found this with spec2patch. I model-checked the probe and remove paths
of the driver with CBMC against formal specifications of the kernel APIs
it calls. The specifications are checked against the kernel source, and
some of them are proved in Rocq against a transcription of the kernel
code. I also checked lock usage separately. With the help of an AI
coding assistant (Claude); I reviewed the analysis and the fix.
Compile-tested only, not tested on hardware.

I noticed the problem fixed in patch 1 while reviewing patches 2-4.
Patches 5 and 6 apply the same fix to aw88166 and aw88399, which have
the same code.

To: Liam Girdwood <lgirdwood@gmail.com>

To: Mark Brown <broonie@kernel.org>

---
Arina Kharlamova (6):
      ASoC: codecs: aw88395_lib: Reset the profile info on each load
      ASoC: codecs: aw87390: Free firmware copy on component remove
      ASoC: codecs: aw88081: Free firmware copy on component remove
      ASoC: codecs: aw88261: Free firmware copy on component remove
      ASoC: codecs: aw88166: Free firmware copy on component remove
      ASoC: codecs: aw88399: Free firmware copy on component remove

 sound/soc/codecs/aw87390.c             | 18 +++++++++++++++---
 sound/soc/codecs/aw88081.c             | 11 ++++++++---
 sound/soc/codecs/aw88166.c             | 11 ++++++++---
 sound/soc/codecs/aw88261.c             | 33 ++++++++++++++++++++++++++-------
 sound/soc/codecs/aw88395/aw88395_lib.c |  9 +++++++++
 sound/soc/codecs/aw88399.c             |  7 ++++++-
 6 files changed, 72 insertions(+), 17 deletions(-)
---
base-commit: 20ee6031645dbed8ddf8f4833edf415f3760607f
change-id: 20261201-awinic-reprobe-fd4976f1dac6

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

