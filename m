From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Subject: [PATCH 0/3] ASoC: tegra: RT5640 card with speaker amplifiers on
 the link
Date: Fri, 18 Dec 2026 23:36:40 +0700
Message-Id: <20261218-tegra-rt5640-amps-v1-0-8c1d66b818e2@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMwQrCMAwA0F8JOS/QVq3SX5Ed0jbOCs6RVBHG/
 l3U47u8FU20iWGCFVVezdpjxgR+ACxXniehVjEBBheiD/5EXSZl0n6Ie0d8X4x2NUdXObsjFxw
 AF5VLe//O8/i3PfNNSv9GuG0fvm2N5nUAAAA=
X-Change-ID: 20261218-tegra-rt5640-amps-3db60dab07ac
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>, 
 Svyatoslav Ryhel <clamor95@gmail.com>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>
Cc: Thierry Reding <thierry.reding@gmail.com>, linux-sound@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-tegra@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797611800; l=1820;
 i=azkali.limited@gmail.com; s=20261218; h=from:subject:message-id;
 bh=XpNmhJxqQkLGu+LWA/bZcWdxqtX1tY09ydw3tgQXKOw=;
 b=SZqJ9Op43wYuFiO79RxBzj+NnjCpdEyhe1YA6Dob7uWBOdnpzpAGg0KdcMSmhYxipTSNTTAmz
 j1UrOZx8MRzB3QZgQH0C1Bt+PLxAgoeIU9w2uq6PJW0YEty+V99qyer
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=76CMjtryjo7+vXWLhDyPiyjTZndpMKhUlX2ATuW10t4=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20261218 with auth_id=1925
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The NVIDIA SHIELD Portable (Tegra114, roth) has an RT5640 for the
headphones and two TFA9887 amplifiers for the speakers. All three sit on
the same I2S port and take their data from the SoC, so the amplifiers
have to be codecs on the RT5640 DAI link: as nvidia,aux-devs they get no
stream and no hw_params.

Patch 1 lets the binding list them, patch 2 fills every codec slot of a
link from nvidia,audio-codec, patch 3 adds the card.

The TFA9887 compatible is in a separate patch [1]. The roth device tree
with the sound node will follow through the Tegra tree.

Tested on the SHIELD Portable on top of v7.4-rc7: speakers and headphones
play, left and right on the right side. Playback on this card is limited
to 48 kHz by the amplifiers, capture is unchanged. Both amplifiers default
to the left channel until "Speaker Right Amp Input" is set. On linux-next
the series is build tested only.

I wrote the machine driver changes. The binding patch and the wording of
the commit messages were drafted with the Claude AI assistant, which I
also used for review and to run the builds and checks.

[1] https://lore.kernel.org/r/20261218-tfa9887-binding-v1-1-de17642863b8@gmail.com

---
Alexandre Hamamdjian (3):
      ASoC: dt-bindings: nvidia,tegra-audio-complex: Allow several codecs
      ASoC: tegra: machine: Read nvidia,audio-codec as a list
      ASoC: tegra: machine: Add the SHIELD Portable RT5640 card

 .../bindings/sound/nvidia,tegra-audio-complex.yaml | 11 ++++-
 sound/soc/tegra/tegra_asoc_machine.c               | 53 ++++++++++++++++++----
 2 files changed, 54 insertions(+), 10 deletions(-)
---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261218-tegra-rt5640-amps-3db60dab07ac

Best regards,
--  
Alexandre Hamamdjian <azkali.limited@gmail.com>

