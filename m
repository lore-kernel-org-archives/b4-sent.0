From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH v3 00/16] ASoC: mediatek: Add MT6983 audio
Date: Thu, 17 Dec 2026 02:30:09 +0530
Message-Id: <20261217-aries-audio-v3-0-d756b6ec56c3@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22N0Q6CIBhGX8VxHQ1+Eq2r3qN1gQL5tyUOlOWc7
 x7YTW5dnu0751tIMB5NIJdiId5EDOj6BOJQkLZT/cNQ1IkJMJAcuKAqz6maNDqqBassk6o6iZI
 kY/DG4nur3e5fDlPzNO2YE3nRYRidn7e7yPPufzlyyqisJZS1Pmum6+usOueOrXuRXI7w68q9C
 8nljVXArWpA7Nx1XT8jTnUa9AAAAA==
X-Change-ID: 20261213-aries-audio-d307f06a7435
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Jiaxin Yu <jiaxin.yu@mediatek.com>, Shane Chien <shane.chien@mediatek.com>, 
 Chen-Yu Tsai <wenst@chromium.org>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>, bui duc phuc <phucduc.bui@gmail.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>, Stephan Gerhold <stephan@gerhold.net>, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797454810; l=7610;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=7xls1AC9XIMybIVOCBnwQmdWQsyQM6lpPwjc3QfQXfA=;
 b=RR9d4bmWZFeCM5X6VC1PhJf9mXKvVrGe5rjGuXyi3Hz1Gn4C7Jqu5BaAhyM0lLbMObMIjbdnj
 9dynGX9xz6rAryhsqN8Yg9bb3un0riKO0fqxJKbIZ+4Wy1GAv5q+wHk
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Audio for the MediaTek MT6983 (Dimensity 9000), on the OnePlus Pad: four
TFA9874 speaker amplifiers on the enhanced TDM output, and the analog
microphone through the MT6338 codec over MTKAIF.

The MT6983 AFE is close to the MT8192 one and is added to that driver,
after making its SoC differences data. The TFA9873 and TFA9874 are added
to the TFA9865 driver: they have its control registers and no DSP, so
they don't fit the DSP bypass of the TFA2 driver RFC [1]. Their board
settings come from the NXP container file of the device.

The first three patches are MT8192 fixes that can be applied on their
own: the ADDA events fail since v7.4-rc1 on boards that set the audio
pins up with their default pinctrl state, like the MT6983 one, the AFE
can't be probed again after a module reload, and a stream open across
system suspend doesn't resume.

The fourth patch makes the SRAM buffer allocator of ALSA look up the
generic "sram" property before "iram", for the MT6983 AFE binding.

The MT6338 needs the 26 MHz audio clock from the MT6685 PMIC clock
buffer. That driver depends on the MediaTek SPMI PMIC MFD, which isn't
merged yet, and will follow once it is.

Tested on the OnePlus Pad with PipeWire, on next-20261211 with these
patches: speaker playback on each amplifier, microphone capture (speaker
to microphone loopback), suspend and resume during playback, and
unloading and reloading the modules.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

[1] https://lore.kernel.org/all/20260802-tfa98xx-upstream-v1-0-4dd55cdd658a@ixit.cz/

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Changes in v3:
- New patch: fix the MT8192 AFE unbind and rebind (runtime PM disabled
  twice and AFE clocks disabled once too often in remove)
- AFE restore after system sleep reworked: done in the component
  suspend and resume callbacks, which the card calls once the streams
  are suspended, instead of late system sleep callbacks, which forced
  the AFE off under running streams on cards that don't suspend them
  (mt8192-mt6359); buffer addresses rewritten only for suspended streams
- New patch: ALSA memalloc looks up the generic "sram" property; the
  AFE binding uses "sram" instead of "iram", in dtschema property order
- ETDM: output enabled on trigger instead of as a DAPM supply, rate
  updated under the DAPM mutex, O64/O65 interconnect outputs set to
  24 bit
- MT6983 AFE: SRAM buffer not cleared from back end hw_params, device
  link to the SRAM device (also when "sram" points at a partition),
  SRAM capture keyed on its own SoC data flag, MTKAIF v4 rate check and
  legacy MTKAIF RX register writes limited to the ADDA DAIs
- MT6338: the values to restore are read on the first power up only
- TFA9865: I2C device ID table, for devices instantiated from user space;
  file header names the family, C99 loop variables, profile lookup in
  its own function, AMPE cleared before leaving power down, error of
  the hide/unhide key write kept (David, automated review)
- Sound card: the microphone widget is dropped with the capture links
- Link to v2: https://patch.msgid.link/20261216-aries-audio-v2-0-1bfa21fab238@yahoo.com

Changes in v2:
- Rebased on broonie/sound for-next: v1 didn't apply (MAINTAINERS
  context from linux-next) (Mark)
- Binding subjects use "ASoC: dt-bindings:" (Mark, Krzysztof)
- MT6983 AFE in its own schema, mediatek,mt6983-audio.yaml, instead of
  in the MT8192 one: its clock list is the MT8192 list without the two
  infracfg clocks in the middle, so it can't be the same list with new
  clocks at the end (Krzysztof); the example no longer includes headers
  from other trees. All bindings pass dt_binding_check (Krzysztof).
- TFA9873/TFA9874 added to the TFA9865 driver and binding instead of a
  new driver: same register interface; the container parser now checks
  every offset and field against the file. Cc David and Stephan for the
  TFA2 RFC and the TFA989x driver.
- New patch: skip the MT8192 audio pin states a board doesn't define
  (the ADDA events failed with -EIO since v7.4-rc1, breaking capture)
- New patch: restore the MT8192 AFE registers and buffer addresses after
  system sleep (a stream open across suspend didn't resume)
- Sound card: the speaker link no longer ignores suspend, so the
  amplifiers are powered down during system sleep
- Review fixes from the automated review of v1: no unclocked AFE
  register reads after resume, AUDIO_TOP_CON updated through the audsys
  syscon regmap, match data checked, ETDM format from set_fmt() and no
  64 kHz, VUL12 capture in audio SRAM only, SRAM buffer cleared before
  use, card requires audio-routing, MT6338 MICBIAS voltage from DT
- Dropped linux/mod_devicetable.h and the code comments referring to
  the vendor driver; the file headers keep their attribution
- Link to v1: https://patch.msgid.link/20261213-aries-audio-v1-0-686258d9d0d8@yahoo.com

---
Venkat Yadlapati (16):
      ASoC: mediatek: mt8192: Skip audio pin states a board doesn't define
      ASoC: mediatek: mt8192: Fix the AFE unbind and rebind
      ASoC: mediatek: mt8192: Restore the AFE registers after system sleep
      ALSA: memalloc: Look up the SRAM pool by the generic sram property
      ASoC: dt-bindings: Add MediaTek MT6983 AFE
      ASoC: dt-bindings: Add MediaTek MT6338
      ASoC: dt-bindings: nxp,tfa9865: Add TFA9873 and TFA9874
      ASoC: dt-bindings: Add MediaTek MT6983 sound card
      ASoC: mediatek: mt8192: Add SoC specific data
      ASoC: mediatek: mt8192: Allow a private regmap
      ASoC: mediatek: mt8192: Add the enhanced TDM output
      ASoC: mediatek: mt8192: Add MT6983
      ASoC: codecs: Add MediaTek MT6338
      ASoC: codecs: tfa9865: Get the chip data from the match table
      ASoC: codecs: tfa9865: Add TFA9873 and TFA9874
      ASoC: mediatek: Add MT6983 sound card

 .../devicetree/bindings/sound/mediatek,mt6338.yaml |  61 +++
 .../bindings/sound/mediatek,mt6983-audio.yaml      | 288 +++++++++++
 .../bindings/sound/mediatek,mt6983-sound.yaml      | 109 ++++
 .../devicetree/bindings/sound/nxp,tfa9865.yaml     |  29 +-
 MAINTAINERS                                        |   7 +
 sound/core/memalloc.c                              |   5 +-
 sound/soc/codecs/Kconfig                           |  24 +-
 sound/soc/codecs/Makefile                          |   2 +
 sound/soc/codecs/mt6338.c                          | 293 +++++++++++
 sound/soc/codecs/tfa9865.c                         | 560 +++++++++++++++++++--
 sound/soc/mediatek/Kconfig                         |  11 +
 sound/soc/mediatek/mt8192/Makefile                 |   4 +-
 sound/soc/mediatek/mt8192/mt6983-sound.c           | 229 +++++++++
 sound/soc/mediatek/mt8192/mt8192-afe-clk.c         |   3 +
 sound/soc/mediatek/mt8192/mt8192-afe-common.h      |  28 ++
 sound/soc/mediatek/mt8192/mt8192-afe-gpio.c        |  10 +-
 sound/soc/mediatek/mt8192/mt8192-afe-pcm.c         | 270 +++++++++-
 sound/soc/mediatek/mt8192/mt8192-dai-adda.c        |  79 ++-
 sound/soc/mediatek/mt8192/mt8192-dai-etdm.c        | 339 +++++++++++++
 sound/soc/mediatek/mt8192/mt8192-dai-tdm.c         |   2 +-
 sound/soc/mediatek/mt8192/mt8192-reg.h             |  55 ++
 21 files changed, 2328 insertions(+), 80 deletions(-)
---
base-commit: 8612adb574a470c02553310f8f5dd399010bfc83
change-id: 20261213-aries-audio-d307f06a7435

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

