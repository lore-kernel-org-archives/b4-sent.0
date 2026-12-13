From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:45 +0530
Subject: [PATCH 01/11] dt-bindings: sound: mt8192-afe-pcm: Add MT6983
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-audio-v1-1-686258d9d0d8@yahoo.com>
References: <20261213-aries-audio-v1-0-686258d9d0d8@yahoo.com>
In-Reply-To: <20261213-aries-audio-v1-0-686258d9d0d8@yahoo.com>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Jiaxin Yu <jiaxin.yu@mediatek.com>, Shane Chien <shane.chien@mediatek.com>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150884; l=17713;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=Hi3fIrEWn8eckAGGEuqsSkSnweTqomgHqGITbvA/RaM=;
 b=hD9kG6GeoqjkCVslX8qlb1b9nUnGgeTbKBFaopADFwBEGGi8XvwknEsY+b3kj+e1T8n1vzEHx
 WkEvbOA3JVmDnSKe1+g6PemXcovyuDzN1rNUk1+HJPNDl6dI2c2/F01
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The AFE of the MT6983 (Dimensity 9000) is close to the MT8192 one. It
has no audiosys reset, its bus DCM isn't controlled in infracfg, and it
has no infracfg audio clocks.

Add its compatible, with the MT6983 clock list, and an iram property for
the audio SRAM that holds its capture buffers.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../devicetree/bindings/sound/mt8192-afe-pcm.yaml  | 378 ++++++++++++++-------
 1 file changed, 260 insertions(+), 118 deletions(-)

diff --git a/Documentation/devicetree/bindings/sound/mt8192-afe-pcm.yaml b/Documentation/devicetree/bindings/sound/mt8192-afe-pcm.yaml
index 16ae3328f70d..bf6d90970ea1 100644
--- a/Documentation/devicetree/bindings/sound/mt8192-afe-pcm.yaml
+++ b/Documentation/devicetree/bindings/sound/mt8192-afe-pcm.yaml
@@ -12,7 +12,9 @@ maintainers:
 
 properties:
   compatible:
-    const: mediatek,mt8192-audio
+    enum:
+      - mediatek,mt6983-audio
+      - mediatek,mt8192-audio
 
   interrupts:
     maxItems: 1
@@ -43,135 +45,275 @@ properties:
     maxItems: 1
 
   clocks:
-    items:
-      - description: AFE clock
-      - description: ADDA DAC clock
-      - description: ADDA DAC pre-distortion clock
-      - description: ADDA ADC clock
-      - description: ADDA6 ADC clock
-      - description: Audio low-jitter 22.5792m clock
-      - description: Audio low-jitter 24.576m clock
-      - description: Audio PLL1 tuner clock
-      - description: Audio PLL2 tuner clock
-      - description: Audio Time-Division Multiplexing interface clock
-      - description: ADDA ADC Sine Generator clock
-      - description: audio Non-LE clock
-      - description: Audio DAC High-Resolution clock
-      - description: Audio High-Resolution ADC clock
-      - description: Audio High-Resolution ADC SineGen clock
-      - description: Audio ADDA6 High-Resolution ADC clock
-      - description: Tertiary ADDA DAC clock
-      - description: Tertiary ADDA DAC pre-distortion clock
-      - description: Tertiary ADDA DAC Sine Generator clock
-      - description: Tertiary ADDA DAC High-Resolution clock
-      - description: Audio infra sys clock
-      - description: Audio infra 26M clock
-      - description: Mux for audio clock
-      - description: Mux for audio internal bus clock
-      - description: Mux main divider by 4
-      - description: Primary audio mux
-      - description: Primary audio PLL
-      - description: Secondary audio mux
-      - description: Secondary audio PLL
-      - description: Primary audio en-generator clock
-      - description: Primary PLL divider by 4 for IEC
-      - description: Secondary audio en-generator clock
-      - description: Secondary PLL divider by 4 for IEC
-      - description: Mux selector for I2S port 0
-      - description: Mux selector for I2S port 1
-      - description: Mux selector for I2S port 2
-      - description: Mux selector for I2S port 3
-      - description: Mux selector for I2S port 4
-      - description: Mux selector for I2S port 5
-      - description: Mux selector for I2S port 6
-      - description: Mux selector for I2S port 7
-      - description: Mux selector for I2S port 8
-      - description: Mux selector for I2S port 9
-      - description: APLL1 and APLL2 divider for I2S port 0
-      - description: APLL1 and APLL2 divider for I2S port 1
-      - description: APLL1 and APLL2 divider for I2S port 2
-      - description: APLL1 and APLL2 divider for I2S port 3
-      - description: APLL1 and APLL2 divider for I2S port 4
-      - description: APLL1 and APLL2 divider for IEC
-      - description: APLL1 and APLL2 divider for I2S port 5
-      - description: APLL1 and APLL2 divider for I2S port 6
-      - description: APLL1 and APLL2 divider for I2S port 7
-      - description: APLL1 and APLL2 divider for I2S port 8
-      - description: APLL1 and APLL2 divider for I2S port 9
-      - description: Top mux for audio subsystem
-      - description: 26MHz clock for audio subsystem
+    minItems: 54
+    maxItems: 56
 
   clock-names:
-    items:
-      - const: aud_afe_clk
-      - const: aud_dac_clk
-      - const: aud_dac_predis_clk
-      - const: aud_adc_clk
-      - const: aud_adda6_adc_clk
-      - const: aud_apll22m_clk
-      - const: aud_apll24m_clk
-      - const: aud_apll1_tuner_clk
-      - const: aud_apll2_tuner_clk
-      - const: aud_tdm_clk
-      - const: aud_tml_clk
-      - const: aud_nle
-      - const: aud_dac_hires_clk
-      - const: aud_adc_hires_clk
-      - const: aud_adc_hires_tml
-      - const: aud_adda6_adc_hires_clk
-      - const: aud_3rd_dac_clk
-      - const: aud_3rd_dac_predis_clk
-      - const: aud_3rd_dac_tml
-      - const: aud_3rd_dac_hires_clk
-      - const: aud_infra_clk
-      - const: aud_infra_26m_clk
-      - const: top_mux_audio
-      - const: top_mux_audio_int
-      - const: top_mainpll_d4_d4
-      - const: top_mux_aud_1
-      - const: top_apll1_ck
-      - const: top_mux_aud_2
-      - const: top_apll2_ck
-      - const: top_mux_aud_eng1
-      - const: top_apll1_d4
-      - const: top_mux_aud_eng2
-      - const: top_apll2_d4
-      - const: top_i2s0_m_sel
-      - const: top_i2s1_m_sel
-      - const: top_i2s2_m_sel
-      - const: top_i2s3_m_sel
-      - const: top_i2s4_m_sel
-      - const: top_i2s5_m_sel
-      - const: top_i2s6_m_sel
-      - const: top_i2s7_m_sel
-      - const: top_i2s8_m_sel
-      - const: top_i2s9_m_sel
-      - const: top_apll12_div0
-      - const: top_apll12_div1
-      - const: top_apll12_div2
-      - const: top_apll12_div3
-      - const: top_apll12_div4
-      - const: top_apll12_divb
-      - const: top_apll12_div5
-      - const: top_apll12_div6
-      - const: top_apll12_div7
-      - const: top_apll12_div8
-      - const: top_apll12_div9
-      - const: top_mux_audio_h
-      - const: top_clk26m_clk
+    minItems: 54
+    maxItems: 56
+
+  iram:
+    $ref: /schemas/types.yaml#/definitions/phandle
+    description:
+      Phandle of the audio SRAM, used for the capture buffers on MT6983.
 
 required:
   - compatible
   - interrupts
-  - resets
-  - reset-names
   - mediatek,apmixedsys
-  - mediatek,infracfg
   - mediatek,topckgen
   - power-domains
   - clocks
   - clock-names
 
+allOf:
+  - if:
+      properties:
+        compatible:
+          const: mediatek,mt6983-audio
+    then:
+      properties:
+        clocks:
+          items:
+            - description: AFE clock
+            - description: ADDA DAC clock
+            - description: ADDA DAC pre-distortion clock
+            - description: ADDA ADC clock
+            - description: ADDA6 ADC clock
+            - description: Audio low-jitter 22.5792m clock
+            - description: Audio low-jitter 24.576m clock
+            - description: Audio PLL1 tuner clock
+            - description: Audio PLL2 tuner clock
+            - description: Audio Time-Division Multiplexing interface clock
+            - description: ADDA ADC Sine Generator clock
+            - description: audio Non-LE clock
+            - description: Audio DAC High-Resolution clock
+            - description: Audio High-Resolution ADC clock
+            - description: Audio High-Resolution ADC SineGen clock
+            - description: Audio ADDA6 High-Resolution ADC clock
+            - description: Tertiary ADDA DAC clock
+            - description: Tertiary ADDA DAC pre-distortion clock
+            - description: Tertiary ADDA DAC Sine Generator clock
+            - description: Tertiary ADDA DAC High-Resolution clock
+            - description: Mux for audio clock
+            - description: Mux for audio internal bus clock
+            - description: Mux main divider by 4
+            - description: Primary audio mux
+            - description: Primary audio PLL
+            - description: Secondary audio mux
+            - description: Secondary audio PLL
+            - description: Primary audio en-generator clock
+            - description: Primary PLL divider by 4 for IEC
+            - description: Secondary audio en-generator clock
+            - description: Secondary PLL divider by 4 for IEC
+            - description: Mux selector for I2S port 0
+            - description: Mux selector for I2S port 1
+            - description: Mux selector for I2S port 2
+            - description: Mux selector for I2S port 3
+            - description: Mux selector for I2S port 4
+            - description: Mux selector for I2S port 5
+            - description: Mux selector for I2S port 6
+            - description: Mux selector for I2S port 7
+            - description: Mux selector for I2S port 8
+            - description: Mux selector for I2S port 9
+            - description: APLL1 and APLL2 divider for I2S port 0
+            - description: APLL1 and APLL2 divider for I2S port 1
+            - description: APLL1 and APLL2 divider for I2S port 2
+            - description: APLL1 and APLL2 divider for I2S port 3
+            - description: APLL1 and APLL2 divider for I2S port 4
+            - description: APLL1 and APLL2 divider for IEC
+            - description: APLL1 and APLL2 divider for I2S port 5
+            - description: APLL1 and APLL2 divider for I2S port 6
+            - description: APLL1 and APLL2 divider for I2S port 7
+            - description: APLL1 and APLL2 divider for I2S port 8
+            - description: APLL1 and APLL2 divider for I2S port 9
+            - description: Top mux for audio subsystem
+            - description: 26MHz clock for audio subsystem
+
+        clock-names:
+          items:
+            - const: aud_afe_clk
+            - const: aud_dac_clk
+            - const: aud_dac_predis_clk
+            - const: aud_adc_clk
+            - const: aud_adda6_adc_clk
+            - const: aud_apll22m_clk
+            - const: aud_apll24m_clk
+            - const: aud_apll1_tuner_clk
+            - const: aud_apll2_tuner_clk
+            - const: aud_tdm_clk
+            - const: aud_tml_clk
+            - const: aud_nle
+            - const: aud_dac_hires_clk
+            - const: aud_adc_hires_clk
+            - const: aud_adc_hires_tml
+            - const: aud_adda6_adc_hires_clk
+            - const: aud_3rd_dac_clk
+            - const: aud_3rd_dac_predis_clk
+            - const: aud_3rd_dac_tml
+            - const: aud_3rd_dac_hires_clk
+            - const: top_mux_audio
+            - const: top_mux_audio_int
+            - const: top_mainpll_d4_d4
+            - const: top_mux_aud_1
+            - const: top_apll1_ck
+            - const: top_mux_aud_2
+            - const: top_apll2_ck
+            - const: top_mux_aud_eng1
+            - const: top_apll1_d4
+            - const: top_mux_aud_eng2
+            - const: top_apll2_d4
+            - const: top_i2s0_m_sel
+            - const: top_i2s1_m_sel
+            - const: top_i2s2_m_sel
+            - const: top_i2s3_m_sel
+            - const: top_i2s4_m_sel
+            - const: top_i2s5_m_sel
+            - const: top_i2s6_m_sel
+            - const: top_i2s7_m_sel
+            - const: top_i2s8_m_sel
+            - const: top_i2s9_m_sel
+            - const: top_apll12_div0
+            - const: top_apll12_div1
+            - const: top_apll12_div2
+            - const: top_apll12_div3
+            - const: top_apll12_div4
+            - const: top_apll12_divb
+            - const: top_apll12_div5
+            - const: top_apll12_div6
+            - const: top_apll12_div7
+            - const: top_apll12_div8
+            - const: top_apll12_div9
+            - const: top_mux_audio_h
+            - const: top_clk26m_clk
+  - if:
+      properties:
+        compatible:
+          const: mediatek,mt8192-audio
+    then:
+      properties:
+        clocks:
+          items:
+            - description: AFE clock
+            - description: ADDA DAC clock
+            - description: ADDA DAC pre-distortion clock
+            - description: ADDA ADC clock
+            - description: ADDA6 ADC clock
+            - description: Audio low-jitter 22.5792m clock
+            - description: Audio low-jitter 24.576m clock
+            - description: Audio PLL1 tuner clock
+            - description: Audio PLL2 tuner clock
+            - description: Audio Time-Division Multiplexing interface clock
+            - description: ADDA ADC Sine Generator clock
+            - description: audio Non-LE clock
+            - description: Audio DAC High-Resolution clock
+            - description: Audio High-Resolution ADC clock
+            - description: Audio High-Resolution ADC SineGen clock
+            - description: Audio ADDA6 High-Resolution ADC clock
+            - description: Tertiary ADDA DAC clock
+            - description: Tertiary ADDA DAC pre-distortion clock
+            - description: Tertiary ADDA DAC Sine Generator clock
+            - description: Tertiary ADDA DAC High-Resolution clock
+            - description: Audio infra sys clock
+            - description: Audio infra 26M clock
+            - description: Mux for audio clock
+            - description: Mux for audio internal bus clock
+            - description: Mux main divider by 4
+            - description: Primary audio mux
+            - description: Primary audio PLL
+            - description: Secondary audio mux
+            - description: Secondary audio PLL
+            - description: Primary audio en-generator clock
+            - description: Primary PLL divider by 4 for IEC
+            - description: Secondary audio en-generator clock
+            - description: Secondary PLL divider by 4 for IEC
+            - description: Mux selector for I2S port 0
+            - description: Mux selector for I2S port 1
+            - description: Mux selector for I2S port 2
+            - description: Mux selector for I2S port 3
+            - description: Mux selector for I2S port 4
+            - description: Mux selector for I2S port 5
+            - description: Mux selector for I2S port 6
+            - description: Mux selector for I2S port 7
+            - description: Mux selector for I2S port 8
+            - description: Mux selector for I2S port 9
+            - description: APLL1 and APLL2 divider for I2S port 0
+            - description: APLL1 and APLL2 divider for I2S port 1
+            - description: APLL1 and APLL2 divider for I2S port 2
+            - description: APLL1 and APLL2 divider for I2S port 3
+            - description: APLL1 and APLL2 divider for I2S port 4
+            - description: APLL1 and APLL2 divider for IEC
+            - description: APLL1 and APLL2 divider for I2S port 5
+            - description: APLL1 and APLL2 divider for I2S port 6
+            - description: APLL1 and APLL2 divider for I2S port 7
+            - description: APLL1 and APLL2 divider for I2S port 8
+            - description: APLL1 and APLL2 divider for I2S port 9
+            - description: Top mux for audio subsystem
+            - description: 26MHz clock for audio subsystem
+
+        clock-names:
+          items:
+            - const: aud_afe_clk
+            - const: aud_dac_clk
+            - const: aud_dac_predis_clk
+            - const: aud_adc_clk
+            - const: aud_adda6_adc_clk
+            - const: aud_apll22m_clk
+            - const: aud_apll24m_clk
+            - const: aud_apll1_tuner_clk
+            - const: aud_apll2_tuner_clk
+            - const: aud_tdm_clk
+            - const: aud_tml_clk
+            - const: aud_nle
+            - const: aud_dac_hires_clk
+            - const: aud_adc_hires_clk
+            - const: aud_adc_hires_tml
+            - const: aud_adda6_adc_hires_clk
+            - const: aud_3rd_dac_clk
+            - const: aud_3rd_dac_predis_clk
+            - const: aud_3rd_dac_tml
+            - const: aud_3rd_dac_hires_clk
+            - const: aud_infra_clk
+            - const: aud_infra_26m_clk
+            - const: top_mux_audio
+            - const: top_mux_audio_int
+            - const: top_mainpll_d4_d4
+            - const: top_mux_aud_1
+            - const: top_apll1_ck
+            - const: top_mux_aud_2
+            - const: top_apll2_ck
+            - const: top_mux_aud_eng1
+            - const: top_apll1_d4
+            - const: top_mux_aud_eng2
+            - const: top_apll2_d4
+            - const: top_i2s0_m_sel
+            - const: top_i2s1_m_sel
+            - const: top_i2s2_m_sel
+            - const: top_i2s3_m_sel
+            - const: top_i2s4_m_sel
+            - const: top_i2s5_m_sel
+            - const: top_i2s6_m_sel
+            - const: top_i2s7_m_sel
+            - const: top_i2s8_m_sel
+            - const: top_i2s9_m_sel
+            - const: top_apll12_div0
+            - const: top_apll12_div1
+            - const: top_apll12_div2
+            - const: top_apll12_div3
+            - const: top_apll12_div4
+            - const: top_apll12_divb
+            - const: top_apll12_div5
+            - const: top_apll12_div6
+            - const: top_apll12_div7
+            - const: top_apll12_div8
+            - const: top_apll12_div9
+            - const: top_mux_audio_h
+            - const: top_clk26m_clk
+      required:
+        - resets
+        - reset-names
+        - mediatek,infracfg
+
 additionalProperties: false
 
 examples:

-- 
2.56.1

