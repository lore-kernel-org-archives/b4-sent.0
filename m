From: Fabricio Akio <fabricioakio@gmail.com>
Subject: [PATCH v2 0/7] ASoC: madera, sm8250: SLIMbus streams for the
 CS47L35
Date: Thu, 10 Dec 2026 13:32:07 -0300
Message-Id: <20261210-madera-slimbus-v2-0-dab7c9fbcab1@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNQQ6CMBBFr0JmbU1pkBhX3sOwmJYpjKFgOkA0p
 He34NrlS95/fwOhyCRwKzaItLLwNGYwpwJcj2NHitvMYLSpS6NrFbCliEoGDnYRVV/IW61NZdB
 CHr0ieX4fwUfzY1nsk9y8V3ajZ5mn+Dke13L3/sbXUmml0VVXRHTo/b0LyMPZTQGalNIXTALQ0
 L4AAAA=
X-Change-ID: 20261206-madera-slimbus-65efb00242ab
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Charles Keepax <ckeepax@opensource.cirrus.com>, 
 Richard Fitzgerald <rf@opensource.cirrus.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, patches@opensource.cirrus.com, 
 Lee Jones <lee@kernel.org>, David Rhodes <david.rhodes@cirrus.com>, 
 Srinivas Kandagatla <srini@kernel.org>
Cc: linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mfd@lists.linux.dev, 
 linux-arm-msm@vger.kernel.org, Fabricio Akio <fabricioakio@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796920329; l=5360;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=jY+3S+td9DlGK9DYOAfnqpx/68+dYUDvdUp9fAi9GX0=;
 b=ssr5ayyqfaKYha4Kn4Ju1ugHX2j/AqC1aV0++Elu0mX7ynBPoB2qd36P45QxGBNSZ3ZYIb9vH
 88CN+45zloXDOZhgDtnFKZOSRWbThsZg2vTMcspykjSx3W6HeIcnqtk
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
run on a test-only link, recording the codec's tone generator, alone and
during playback. The SLIMbus controller's unbind during a tone was run
under KASAN, and the series under lockdep. The second DAI was not
tested. A system suspend during playback is not handled by sm8250.c;
that is not part of this series. On next-20261208 the series is build
tested.

The codec now runtime suspends while idle. With that, the Madera core
warns "unbalanced disables" of DCVDD after a resume from system sleep.
That warning is not addressed by this series.

What follows the vendor's kernel:
- the port and channel numbers of the two DAIs:
  https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/sound/soc/codecs/madera-slimbus.c#L53-L58
  https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/sound/soc/codecs/madera-slimbus.c#L335-L368
- FLL1 from MCLK2 and from the SLIMbus clock, at 1.536 MHz:
  https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/sound/soc/msm/sdm660-external.c#L1582-L1617
  https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/sound/soc/msm/sdm660-external.c#L2003-L2025
- the framer's reference gear:
  https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/sound/soc/msm/sdm660-external.c#L2102-L2103

The vendor's kernel reaches the codec's SLIMbus device through a
variable its own SLIMbus driver sets at probe; patch 3's property stands
in its place:
https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/sound/soc/codecs/madera-slimbus.c#L11-L16
https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/sound/soc/codecs/madera-slimbus.c#L494-L496

Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
Changes in v2:
- Rebased on next-20261208; patch 5 now sits beside the hw_params
  callback added by "ASoC: qcom: sm8250: support 32-bit MI2S slots".
- Patch 2: the device index is fixed at 0 in the schema.
- Patch 3: the property is refused on the CS47L15.
- Patch 4: the codec's SLIMbus device gets a driver, whose removal stops
  and frees the streams; hw_free stops a stream left enabled; the FLL's
  reference follows the stream here, not in sm8250.c.
- Patch 6: -ENOTSUPP from the codec's set_channel_map is ignored.
- Patch 7: FLL1 runs with the codec's bias level, so the codec runtime
  suspends while idle; the framer gear moved to patch 4.
- Patches 2, 5, 6 and 7: the messages say more; each patch has its note.
- The changes to patches 3, 4, 6 and 7 follow Sashiko's review of v1.
- Link to v1: https://patch.msgid.link/20261206-madera-slimbus-v1-0-0ac48aaacaff@gmail.com

---
Fabricio Akio (7):
      ASoC: codecs: cs47l35: Add a Kconfig prompt
      ASoC: dt-bindings: Add the SLIMbus device of the Cirrus Logic CS47L35
      ASoC: dt-bindings: cirrus,madera: Add the codec's SLIMbus device
      ASoC: codecs: madera: Add SLIMbus streams for the CS47L35
      ASoC: qcom: sm8250: Pass the codec's SLIMbus channel map to the CPU DAI
      ASoC: qcom: sm8250: Set the SLIMbus channel map of a CS47L35
      ASoC: qcom: sm8250: Clock a CS47L35 on SLIMbus

 .../devicetree/bindings/mfd/cirrus,madera.yaml     |   3 +
 .../bindings/sound/cirrus,madera-slimbus.yaml      |  45 +++
 .../devicetree/bindings/sound/cirrus,madera.yaml   |   6 +
 MAINTAINERS                                        |   1 +
 sound/soc/codecs/Kconfig                           |   8 +-
 sound/soc/codecs/Makefile                          |   2 +
 sound/soc/codecs/cs47l35.c                         |  15 +-
 sound/soc/codecs/madera-slimbus.c                  | 429 +++++++++++++++++++++
 sound/soc/codecs/madera.c                          |  24 +-
 sound/soc/codecs/madera.h                          | 103 +++++
 sound/soc/qcom/sm8250.c                            | 190 ++++++++-
 11 files changed, 804 insertions(+), 22 deletions(-)
---
base-commit: 9506959bd8b31926e29de94eb4edadf4ff2b1653
change-id: 20261206-madera-slimbus-65efb00242ab

Best regards,
--  
Fabricio Akio <fabricioakio@gmail.com>

