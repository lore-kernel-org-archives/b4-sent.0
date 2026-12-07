From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Mon, 07 Dec 2026 17:22:09 +0100
Subject: [PATCH v2] ASoC: qcom: audioreach: Use the exact PCM media-format
 payload size
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-audioreach-shmem-payload-size-v2-1-41cf1f5f6fd8@gmail.com>
X-B4-Tracking: v=1; b=H4sIADDdFmsC/42OvQ7CMAwGXwVlxohEKFAm3gN1cFKXGJGmituKH
 /XdaWBhZPNZp9P3UkKZSdRx9VKZJhZO3QJmvVI+YHch4GZhZbbGarO1gGPDKRP6ABIiRejxcUv
 YgPCTgBp92B203VfYqqXRZ2r5/umf6y/L6K7khxIthkMhcBk7H8rrJz/2MixXhKIUNbAMKT8+W
 yddkv/OmjRoqNDqdmepcs6cLhH5tvEpqnqe5zdwngmaBwEAAA==
X-Change-ID: 20261206-audioreach-shmem-payload-size-ed18481679af
To: Srinivas Kandagatla <srini@kernel.org>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>, 
 Srinivas Kandagatla <srinivas.kandagatla@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796660544; l=2021;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=ndGIZGJ3dGrrfPnDdajR59e1Q2MYgQBd6/jG6SVKrlo=;
 b=P84R+gjH13HuNDngVTlHw7z7ONCB/cOE8+qN/YlRTUYdOo3uUf6UAV2F4HmI3GeDXuXqMZl8+
 uhmaz3Kyv64BGFxLsC3yFUj93a005HgtM5Cl/d16ElKaFZSpR+D0Ukt
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The shared-memory PCM media-format header derives its payload size
from the aligned outer parameter. This includes the parameter header
and alignment padding in the reported PCM payload length.

Use struct_size() to count the PCM structure and channel map.

Reviewed-by: Srinivas Kandagatla <srinivas.kandagatla@oss.qualcomm.com>
Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
Verified on Qualcomm SM8750 (OnePlus Pad 3) against C.28 ADSP AudioReach
PCM playback.

Tooling note: patch formatting, upstream linux-next verification, and
changelog drafting were assisted by Antigravity (Gemini 4 Neon).
---
Changes in v2:
- Drop the Fixes tag and add the Reviewed-by tag.
- Clarify how the PCM media-format payload length is calculated.
- Link to v1: https://patch.msgid.link/20261206-audioreach-shmem-payload-size-v1-1-9a61f46e9bb2@gmail.com
---
 sound/soc/qcom/qdsp6/audioreach.c | 8 ++++----
 1 file changed, 4 insertions(+), 4 deletions(-)

diff --git a/sound/soc/qcom/qdsp6/audioreach.c b/sound/soc/qcom/qdsp6/audioreach.c
index 5b5289bf6..d439e2ba3 100644
--- a/sound/soc/qcom/qdsp6/audioreach.c
+++ b/sound/soc/qcom/qdsp6/audioreach.c
@@ -1278,12 +1278,12 @@ static int audioreach_shmem_set_media_format(struct q6apm_graph *graph,
 
 	header = p;
 	if (mcfg->fmt == SND_AUDIOCODEC_PCM) {
-		header->data_format = DATA_FORMAT_FIXED_POINT;
-		header->fmt_id =  MEDIA_FMT_ID_PCM;
-		header->payload_size = payload_size - sizeof(*header);
-
 		p = p + sizeof(*header);
 		cfg = p;
+
+		header->data_format = DATA_FORMAT_FIXED_POINT;
+		header->fmt_id = MEDIA_FMT_ID_PCM;
+		header->payload_size = struct_size(cfg, channel_mapping, num_channels);
 		cfg->sample_rate = mcfg->sample_rate;
 		cfg->bit_width = mcfg->bit_width;
 		cfg->alignment = PCM_LSB_ALIGNED;

---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261206-audioreach-shmem-payload-size-ed18481679af

Best regards,
--  
Lorenzo Golluscio <gollusciolorenzo@gmail.com>

