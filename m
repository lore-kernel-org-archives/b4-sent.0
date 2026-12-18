From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Fri, 18 Dec 2026 23:36:41 +0700
Subject: [PATCH 1/3] ASoC: dt-bindings: nvidia,tegra-audio-complex: Allow
 several codecs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-tegra-rt5640-amps-v1-1-8c1d66b818e2@gmail.com>
References: <20261218-tegra-rt5640-amps-v1-0-8c1d66b818e2@gmail.com>
In-Reply-To: <20261218-tegra-rt5640-amps-v1-0-8c1d66b818e2@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797611800; l=1674;
 i=azkali.limited@gmail.com; s=20261218; h=from:subject:message-id;
 bh=tNWTR1w4PHpZKntVUX5OmScgC5zqBn9MTrowSgEgJYo=;
 b=evu4OfnHDDRbE1cNo4jS79JiI/qX4dmGMH6c70eTN7Z6lEIQq3ux3F9W5stMr+3AECgC3AV0H
 EvtCamEuw5ZDDPyzIDEZCgI8SF+dFCIJfn5csi2ROPBNovgExqmU29k
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=76CMjtryjo7+vXWLhDyPiyjTZndpMKhUlX2ATuW10t4=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20261218 with auth_id=1925
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some boards put speaker amplifiers on the same I2S lines as the codec.
Let nvidia,audio-codec list them after the codec. The first entry stays
the codec the card clocks and configures, so existing device trees keep
their meaning.

nvidia,aux-devs does not fit: such amplifiers get their stream and their
sample rate through the DAI link.

This binding text was drafted with the Claude AI assistant and reviewed
by me.

Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
 .../devicetree/bindings/sound/nvidia,tegra-audio-complex.yaml | 11 +++++++++--
 1 file changed, 9 insertions(+), 2 deletions(-)

diff --git a/Documentation/devicetree/bindings/sound/nvidia,tegra-audio-complex.yaml b/Documentation/devicetree/bindings/sound/nvidia,tegra-audio-complex.yaml
index d5506ff4a4c6..3f558c99a93d 100644
--- a/Documentation/devicetree/bindings/sound/nvidia,tegra-audio-complex.yaml
+++ b/Documentation/devicetree/bindings/sound/nvidia,tegra-audio-complex.yaml
@@ -86,8 +86,15 @@ properties:
     description: The phandle of the Tegra I2S controller
 
   nvidia,audio-codec:
-    $ref: /schemas/types.yaml#/definitions/phandle
-    description: The phandle of audio codec
+    $ref: /schemas/types.yaml#/definitions/phandle-array
+    minItems: 1
+    maxItems: 3
+    items:
+      maxItems: 1
+    description:
+      The phandle of the audio codec, optionally followed by the phandles
+      of further codecs sharing its DAI link, such as speaker amplifiers.
+      The first entry is the codec the card clocks and configures.
 
   nvidia,aux-devs:
     $ref: /schemas/types.yaml#/definitions/phandle-array

-- 
2.56.1

