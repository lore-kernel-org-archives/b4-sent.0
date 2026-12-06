From: Fabricio Akio <fabricioakio@gmail.com>
Subject: [PATCH 0/7] ASoC: madera, sm8250: SLIMbus streams for the CS47L35
Date: Sun, 06 Dec 2026 17:29:23 -0300
Message-Id: <20261206-madera-slimbus-v1-0-0ac48aaacaff@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ5AMBBA4avIrDWpCV24ili0NRjxlw4iEXdXL
 L/FexcIBSaBMrkg0MHCyxyRpQn43s4dKW6iATWaDLVRk20oWCUjT24XZQpqndaYo3UQozVQy+c
 3rOrfsruB/PZe4L4fTCTSQHIAAAA=
X-Change-ID: 20261206-madera-slimbus-65efb00242ab
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Charles Keepax <ckeepax@opensource.cirrus.com>, 
 Richard Fitzgerald <rf@opensource.cirrus.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, patches@opensource.cirrus.com, 
 David Rhodes <david.rhodes@cirrus.com>, 
 Srinivas Kandagatla <srini@kernel.org>
Cc: linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Fabricio Akio <fabricioakio@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796588965; l=4278;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=VC6+CKuB1LI847POpwnE7OtBe8M2DV/K5QsOvi65XAc=;
 b=PIhwPZmBXdmoGWs/yBA7DFyGCjGYAbvPFYgp2IGUv3sKxhnUVS6bir7N9HK4K2bjYCZLtVeuD
 HVdMszUYVs9B1etPv59ZiDl6Q3jyPse0WmKSODwos2gc8SUUnGbTxi8
X-Developer-Key: i=fabricioakio@gmail.com; a=ed25519;
 pk=TlMUT8bPI/ZQzp2q24BIQTb2qSx/jdUTBlGEXIRCm54=
X-Endpoint-Received: by B4 Relay for fabricioakio@gmail.com/20260928 with auth_id=1076
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The CS47L35 has two DAIs on its SLIMbus interface, and its driver only
sets their sample rate. This series lets the codec connect its SLIMbus
ports for a stream, and lets sm8250.c pass the channel map to the DSP,
give the codec its channel numbers and clock it, so a board with a
Qualcomm ADSP and this codec on SLIMbus can play.

Patch 1 gives the codec driver a Kconfig prompt, since no machine driver
selects it. Patch 2 documents the codec's SLIMbus device and patch 3
adds a property pointing at it from the codec's node on its control bus.
Patch 4 adds the stream handling, as a module of its own. Patches 5 to 7
are sm8250.c's side.

Tested on a Motorola Moto X4 (SDM630), whose board file is not in
mainline yet, on sdm660-mainline's kernel, at 48 kHz, the rate the card
fixes the codec's link at. A tone plays on the headphones, with the
codec's receive ports connected and its FLL locked to the SLIMbus clock.
A pause, its release and a stop while paused were run too. Capture was
run on a test-only link, recording the codec's tone generator. The
second DAI was not tested. A system suspend during playback is not
handled by sm8250.c; that is not part of this series.

What follows the vendor's kernel:
- the port and channel numbers of the two DAIs:
  https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/sound/soc/codecs/madera-slimbus.c#L53-L58
  https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/sound/soc/codecs/madera-slimbus.c#L335-L368
- FLL1 from MCLK2 when idle and from the SLIMbus clock while a port is
  up, at 1.536 MHz:
  https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/sound/soc/msm/sdm660-external.c#L1582-L1617
  https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/sound/soc/msm/sdm660-external.c#L2003-L2025
- the framer's reference gear, written from the machine driver there as
  here:
  https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/sound/soc/msm/sdm660-external.c#L2102-L2103

The vendor's kernel reaches the codec's SLIMbus device through a
variable its own SLIMbus driver sets at probe; patch 3's property stands
in its place:
https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/sound/soc/codecs/madera-slimbus.c#L11-L16

The framer gear is a codec register written from sm8250.c, as the
vendor's machine driver writes it; I can move it into the codec's
driver. FLL1 is kept running from MCLK2 while idle, as the vendor does,
so the codec does not runtime suspend while the card exists; I can
change that too if you prefer.

Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
Fabricio Akio (7):
      ASoC: codecs: cs47l35: Add a Kconfig prompt
      ASoC: dt-bindings: Add the SLIMbus device of the Cirrus Logic CS47L35
      ASoC: dt-bindings: cirrus,madera: Add the codec's SLIMbus device
      ASoC: codecs: madera: Add SLIMbus streams for the CS47L35
      ASoC: qcom: sm8250: Pass the codec's SLIMbus channel map to the CPU DAI
      ASoC: qcom: sm8250: Set the SLIMbus channel map of a CS47L35
      ASoC: qcom: sm8250: Clock a CS47L35 on SLIMbus

 .../bindings/sound/cirrus,madera-slimbus.yaml      |  41 ++++
 .../devicetree/bindings/sound/cirrus,madera.yaml   |   6 +
 MAINTAINERS                                        |   1 +
 sound/soc/codecs/Kconfig                           |   8 +-
 sound/soc/codecs/Makefile                          |   2 +
 sound/soc/codecs/cs47l35.c                         |   7 +-
 sound/soc/codecs/madera-slimbus.c                  | 247 +++++++++++++++++++++
 sound/soc/codecs/madera.c                          |  24 +-
 sound/soc/codecs/madera.h                          |  47 ++++
 sound/soc/qcom/sm8250.c                            | 225 +++++++++++++++++++
 10 files changed, 591 insertions(+), 17 deletions(-)
---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261206-madera-slimbus-65efb00242ab

Best regards,
--  
Fabricio Akio <fabricioakio@gmail.com>

